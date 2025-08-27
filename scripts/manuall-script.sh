
aws s3api create-bucket --bucket file-portal-bucket-thorito --region us-east-2


aws dynamodb create-table --table-name FileMetadata \
  --attribute-definitions AttributeName=fileId,AttributeType=S \
  --key-schema AttributeName=fileId,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST


aws iam create-role \
        --role-name FilePortalLambdaRole \
        --assume-role-policy-document file://trust-policy.json \
        --region us-east-2

# Attach policies
aws iam attach-role-policy \
        --role-name FilePortalLambdaRole \
        --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess \
        --region us-east-2

aws iam attach-role-policy \
        --role-name FilePortalLambdaRole \
        --policy-arn arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess \
        --region us-east-2

aws iam attach-role-policy \
        --role-name FilePortalLambdaRole \
        --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole \
        --region us-east-2

aws lambda create-function --function-name GenerateUploadUrl \
      --runtime java11 \
      --handler com.example.fileportal.handler.GenerateUploadUrlHandler::handleRequest \
      --role arn:aws:iam::492149691622:role/FilePortalLambdaRole \
      --zip-file fileb://target/file-portal-lambda-1.0-SNAPSHOT.jar \
      --region us-east-2 \
      --memory-size 512 \
      --timeout 30


# Delete Lambda function
aws lambda delete-function --function-name GenerateUploadUrl

# Delete API Gateway
aws apigateway delete-rest-api --rest-api-id your-api-id

# Delete DynamoDB table
aws dynamodb delete-table --table-name FileMetadata

# Delete S3 bucket (must be empty first)
aws s3 rm s3://your-bucket-name --recursive
aws s3api delete-bucket --bucket your-bucket-name

# Delete IAM role
aws iam detach-role-policy --role-name FilePortalLambdaRole --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess
aws iam detach-role-policy --role-name FilePortalLambdaRole --policy-arn arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess
aws iam delete-role --role-name FilePortalLambdaRole