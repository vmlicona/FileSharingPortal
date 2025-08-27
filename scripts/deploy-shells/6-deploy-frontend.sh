#!/bin/bash

# Source configuration
source config.sh

print_step "Deploying frontend..."

# Create templates directory if it doesn't exist
mkdir -p templates

# Read deployed config
if [ -f deployed-config.txt ]; then
    source deployed-config.txt
else
    print_error "deployed-config.txt not found. Run previous scripts first."
    exit 1
fi

# Create HTML file with API endpoint
cat > templates/index.html << EOF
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
            width: 100%;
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
                    shareLinkDiv.innerHTML = \`<strong>Share this link:</strong><br><a href="\${shareUrl}" target="_blank">\${shareUrl}</a>\`;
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
                \`<strong>File ID:</strong> \${fileId}<br>Download functionality would be implemented separately.\`;
            currentFileId = fileId;
        }
    </script>
</body>
</html>
EOF

# Verify the HTML file was created
if [ ! -f "templates/index.html" ]; then
    print_error "Failed to create templates/index.html"
    exit 1
fi

# Upload HTML to S3
print_status "Uploading frontend to S3..."
aws s3 cp templates/index.html "s3://$BUCKET_NAME/index.html"

if [ $? -ne 0 ]; then
    print_error "Failed to upload index.html to S3"
    exit 1
fi

# Get website URL
WEBSITE_URL="https://$BUCKET_NAME.s3-website-$REGION.amazonaws.com"
echo "WEBSITE_URL=$WEBSITE_URL" >> deployed-config.txt

print_status "Frontend deployed successfully!"
print_status "Website URL: $WEBSITE_URL"