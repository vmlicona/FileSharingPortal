#!/bin/bash

# Configuration Variables
REGION="us-east-2"
STACK_NAME="file-portal-stack"
BUCKET_NAME="file-portal-bucket-$(date +%s)" # Unique bucket name
DYNAMODB_TABLE="FileMetadata"
LAMBDA_ROLE_NAME="FilePortalLambdaRole"
LAMBDA_FUNCTION_NAME="GenerateUploadUrl"
API_GATEWAY_NAME="FilePortalAPI"
HTML_FILE="index.html"
JAR_FILE="target/file-portal-lambda-1.0-SNAPSHOT.jar"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Check if AWS CLI is installed
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
}

# Check if JAR file exists
check_jar_file() {
    if [ ! -f "$JAR_FILE" ]; then
        print_error "JAR file not found: $JAR_FILE"
        print_error "Please build the project first with: mvn clean package"
        exit 1
    fi
}

# Build the Java project
build_project() {
    print_status "Building Java project..."
    mvn clean package
    if [ $? -ne 0 ]; then
        print_error "Maven build failed"
        exit 1
    fi
}

# Create S3 Bucket
create_s3_bucket() {
    print_status "Creating S3 bucket: $BUCKET_NAME"
    aws s3api create-bucket \
        --bucket $BUCKET_NAME \
        --region $REGION

    # Enable static website hosting
    aws s3 website s3://$BUCKET_NAME/ --index-document index.html

    # Set bucket policy for public read access (for demo purposes)
    cat > bucket-policy.json << EOF
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Principal": "*",
            "Action": "s3:GetObject",
            "Resource": "arn:aws:s3:::$BUCKET_NAME/*"
        }
    ]
}
EOF

    aws s3api put-bucket-policy --bucket $BUCKET_NAME --policy file://bucket-policy.json
}

# Create DynamoDB Table
create_dynamodb_table() {
    print_status "Creating DynamoDB table: $DYNAMODB_TABLE"
    aws dynamodb create-table \
        --table-name $DYNAMODB_TABLE \
        --attribute-definitions \
            AttributeName=fileId,AttributeType=S \
        --key-schema \
            AttributeName=fileId,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST \
        --region $REGION

    # Wait for table to be active
    aws dynamodb wait table-exists --table-name $DYNAMODB_TABLE --region $REGION
}

# Create IAM Role for Lambda
create_iam_role() {
    print_status "Creating IAM Role: $LAMBDA_ROLE_NAME"

    # Create trust policy
    cat > trust-policy.json << EOF
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Principal": {
                "Service": "lambda.amazonaws.com"
            },
            "Action": "sts:AssumeRole"
        }
    ]
}
EOF

    # Create role
    aws iam create-role \
        --role-name $LAMBDA_ROLE_NAME \
        --assume-role-policy-document file://trust-policy.json

    # Attach policies
    aws iam attach-role-policy \
        --role-name $LAMBDA_ROLE_NAME \
        --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess

    aws iam attach-role-policy \
        --role-name $LAMBDA_ROLE_NAME \
        --policy-arn arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess

    aws iam attach-role-policy \
        --role-name $LAMBDA_ROLE_NAME \
        --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole

    # Get role ARN
    ROLE_ARN=$(aws iam get-role --role-name $LAMBDA_ROLE_NAME --query 'Role.Arn' --output text)
}

# Create Lambda Function
create_lambda_function() {
    print_status "Creating Lambda function: $LAMBDA_FUNCTION_NAME"

    # Get role ARN
    ROLE_ARN=$(aws iam get-role --role-name $LAMBDA_ROLE_NAME --query 'Role.Arn' --output text)

    # Create Lambda function
    aws lambda create-function \
        --function-name $LAMBDA_FUNCTION_NAME \
        --runtime java11 \
        --handler com.example.fileportal.handler.GenerateUploadUrlHandler::handleRequest \
        --role $ROLE_ARN \
        --zip-file fileb://$JAR_FILE \
        --region $REGION \
        --timeout 30 \
        --memory-size 512

    # Wait for function to be active
    aws lambda wait function-active --function-name $LAMBDA_FUNCTION_NAME --region $REGION
}

# Create API Gateway
create_api_gateway() {
    print_status "Creating API Gateway: $API_GATEWAY_NAME"

    # Create REST API
    API_ID=$(aws apigateway create-rest-api \
        --name $API_GATEWAY_NAME \
        --region $REGION \
        --query 'id' \
        --output text)

    # Get root resource ID
    ROOT_RESOURCE_ID=$(aws apigateway get-resources \
        --rest-api-id $API_ID \
        --region $REGION \
        --query 'items[0].id' \
        --output text)

    # Create resource
    RESOURCE_ID=$(aws apigateway create-resource \
        --rest-api-id $API_ID \
        --parent-id $ROOT_RESOURCE_ID \
        --path-part "files" \
        --region $REGION \
        --query 'id' \
        --output text)

    # Create POST method
    aws apigateway put-method \
        --rest-api-id $API_ID \
        --resource-id $RESOURCE_ID \
        --http-method POST \
        --authorization-type "NONE" \
        --region $REGION

    # Get Lambda function ARN
    LAMBDA_ARN=$(aws lambda get-function \
        --function-name $LAMBDA_FUNCTION_NAME \
        --region $REGION \
        --query 'Configuration.FunctionArn' \
        --output text)

    # Integrate with Lambda
    aws apigateway put-integration \
        --rest-api-id $API_ID \
        --resource-id $RESOURCE_ID \
        --http-method POST \
        --type AWS \
        --integration-http-method POST \
        --uri "arn:aws:apigateway:$REGION:lambda:path/2015-03-31/functions/$LAMBDA_ARN/invocations" \
        --region $REGION

    # Create method response
    aws apigateway put-method-response \
        --rest-api-id $API_ID \
        --resource-id $RESOURCE_ID \
        --http-method POST \
        --status-code 200 \
        --response-models '{"application/json": "Empty"}' \
        --region $REGION

    # Create integration response
    aws apigateway put-integration-response \
        --rest-api-id $API_ID \
        --resource-id $RESOURCE_ID \
        --http-method POST \
        --status-code 200 \
        --region $REGION

    # Add permission for API Gateway to invoke Lambda
    aws lambda add-permission \
        --function-name $LAMBDA_FUNCTION_NAME \
        --statement-id apigateway-test \
        --action lambda:InvokeFunction \
        --principal apigateway.amazonaws.com \
        --source-arn "arn:aws:execute-api:$REGION:*:$API_ID/*/POST/files" \
        --region $REGION

    # Deploy API
    aws apigateway create-deployment \
        --rest-api-id $API_ID \
        --stage-name prod \
        --region $REGION

    # Get API endpoint URL
    API_ENDPOINT="https://$API_ID.execute-api.$REGION.amazonaws.com/prod/files"

    print_status "API Gateway Endpoint: $API_ENDPOINT"
}

# Create and upload HTML file
create_html_frontend() {
    print_status "Creating HTML frontend..."

    cat > $HTML_FILE << EOF
<!DOCTYPE html>
<html>
<head>
    <title>File Portal - Upload Files</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            max-width: 600px;
            margin: 50px auto;
            padding: 20px;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            min-height: 100vh;
        }
        .container {
            background: rgba(255, 255, 255, 0.1);
            padding: 30px;
            border-radius: 15px;
            backdrop-filter: blur(10px);
            box-shadow: 0 8px 32px rgba(0, 0, 0, 0.3);
        }
        h1 {
            text-align: center;
            margin-bottom: 30px;
            text-shadow: 2px 2px 4px rgba(0, 0, 0, 0.3);
        }
        .upload-section {
            margin-bottom: 30px;
        }
        input[type="file"] {
            margin: 10px 0;
            padding: 10px;
            background: rgba(255, 255, 255, 0.2);
            border: none;
            border-radius: 5px;
            color: white;
        }
        button {
            background: #4CAF50;
            color: white;
            padding: 12px 24px;
            border: none;
            border-radius: 5px;
            cursor: pointer;
            font-size: 16px;
            transition: background 0.3s;
            margin: 10px 5px;
        }
        button:hover {
            background: #45a049;
            transform: translateY(-2px);
        }
        button:disabled {
            background: #cccccc;
            cursor: not-allowed;
        }
        .result {
            margin-top: 20px;
            padding: 15px;
            border-radius: 5px;
            background: rgba(255, 255, 255, 0.2);
        }
        .success {
            color: #4CAF50;
            font-weight: bold;
        }
        .error {
            color: #f44336;
            font-weight: bold;
        }
        .info {
            color: #2196F3;
            font-weight: bold;
        }
        .share-link {
            word-break: break-all;
            margin: 10px 0;
            padding: 10px;
            background: rgba(255, 255, 255, 0.1);
            border-radius: 5px;
        }
        .progress-bar {
            width: 100%;
            background: rgba(255, 255, 255, 0.2);
            border-radius: 5px;
            margin: 10px 0;
            height: 20px;
        }
        .progress {
            height: 100%;
            background: #4CAF50;
            border-radius: 5px;
            width: 0%;
            transition: width 0.3s;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>📁 File Portal</h1>

        <div class="upload-section">
            <h2>Upload a File</h2>
            <input type="file" id="fileInput">
            <div class="progress-bar">
                <div class="progress" id="progressBar"></div>
            </div>
            <button onclick="uploadFile()" id="uploadBtn">Upload File</button>
        </div>

        <div class="result" id="result" style="display: none;">
            <h3>Upload Result</h3>
            <div id="message"></div>
            <div class="share-link" id="shareLink"></div>
            <button onclick="copyShareLink()" id="copyBtn">Copy Share Link</button>
            <button onclick="downloadFile()" id="downloadBtn">Download File</button>
        </div>
    </div>

    <script>
        const API_ENDPOINT = "$API_ENDPOINT";
        let currentFileId = null;

        async function uploadFile() {
            const fileInput = document.getElementById('fileInput');
            const uploadBtn = document.getElementById('uploadBtn');
            const resultDiv = document.getElementById('result');
            const messageDiv = document.getElementById('message');
            const shareLinkDiv = document.getElementById('shareLink');
            const progressBar = document.getElementById('progressBar');

            const file = fileInput.files[0];
            if (!file) {
                showMessage('Please select a file first!', 'error');
                return;
            }

            uploadBtn.disabled = true;
            uploadBtn.textContent = 'Uploading...';
            progressBar.style.width = '0%';
            resultDiv.style.display = 'none';

            try {
                // 1. Get pre-signed URL from our Java Lambda via API Gateway
                showMessage('Getting upload URL...', 'info');

                const response = await fetch(API_ENDPOINT, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ fileName: file.name })
                });

                const data = await response.json();

                if (!response.ok) {
                    throw new Error(data.message || 'Failed to get upload URL');
                }

                currentFileId = data.fileId;
                showMessage('Uploading file to S3...', 'info');
                progressBar.style.width = '50%';

                // 2. Upload the file directly to S3 using the pre-signed URL
                const uploadResponse = await fetch(data.url, {
                    method: 'PUT',
                    body: file,
                    headers: { 'Content-Type': 'application/octet-stream' }
                });

                progressBar.style.width = '100%';

                if (uploadResponse.ok) {
                    const shareUrl = window.location.href.split('?')[0] + '?fileId=' + currentFileId;
                    showMessage('Upload successful!', 'success');
                    shareLinkDiv.innerHTML = `<strong>Share this link:</strong><br><a href="${shareUrl}" target="_blank">${shareUrl}</a>`;
                    resultDiv.style.display = 'block';
                } else {
                    throw new Error('S3 upload failed with status: ' + uploadResponse.status);
                }

            } catch (error) {
                showMessage('Upload failed: ' + error.message, 'error');
                resultDiv.style.display = 'block';
            } finally {
                uploadBtn.disabled = false;
                uploadBtn.textContent = 'Upload File';
            }
        }

        function showMessage(message, type) {
            const messageDiv = document.getElementById('message');
            messageDiv.innerHTML = message;
            messageDiv.className = type;
        }

        function copyShareLink() {
            const shareUrl = window.location.href.split('?')[0] + '?fileId=' + currentFileId;
            navigator.clipboard.writeText(shareUrl).then(() => {
                alert('Share link copied to clipboard!');
            });
        }

        function downloadFile() {
            if (currentFileId) {
                // This would require another Lambda function for download URL generation
                alert('Download functionality would be implemented with another Lambda function');
            }
        }

        // Check if there's a fileId in the URL for sharing
        const urlParams = new URLSearchParams(window.location.search);
        const fileId = urlParams.get('fileId');
        if (fileId) {
            document.getElementById('result').style.display = 'block';
            showMessage('You have been shared a file!', 'info');
            document.getElementById('shareLink').innerHTML =
                `<strong>File ID:</strong> ${fileId}<br>Download functionality would be implemented separately.`;
            currentFileId = fileId;
        }
    </script>
</body>
</html>
EOF

    # Upload HTML to S3
    print_status "Uploading HTML to S3 bucket..."
    aws s3 cp $HTML_FILE s3://$BUCKET_NAME/index.html

    # Get website URL
    WEBSITE_URL="http://$BUCKET_NAME.s3-website-$REGION.amazonaws.com"
    print_status "Website URL: $WEBSITE_URL"
}

# Main execution
main() {
    print_status "Starting File Portal deployment..."

    check_aws_cli
    build_project
    check_jar_file
    create_s3_bucket
    create_dynamodb_table
    create_iam_role
    create_lambda_function
    create_api_gateway
    create_html_frontend

    print_status "Deployment completed successfully!"
    print_status "API Gateway Endpoint: $API_ENDPOINT"
    print_status "Website URL: $WEBSITE_URL"
    print_status ""
    print_status "Next steps:"
    print_status "1. Open your website: $WEBSITE_URL"
    print_status "2. Upload a file using the web interface"
    print_status "3. Share the generated link with others"
    print_status ""
    print_warning "Note: This setup is for demo purposes. For production:"
    print_warning "- Add proper error handling"
    print_warning "- Implement authentication"
    print_warning "- Add download functionality"
    print_warning "- Set up proper CORS configuration"
}

# Run main function
main "$@"