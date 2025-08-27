#!/bin/bash

# Source configuration
source config.sh

print_step "Creating storage resources..."

# Create S3 Bucket
print_status "Creating S3 bucket: $BUCKET_NAME"
aws s3api create-bucket \
    --bucket "$BUCKET_NAME" \
    --region "$REGION"

# Enable static website hosting
aws s3 website "s3://$BUCKET_NAME/" --index-document index.html

# Set bucket policy
cat > templates/bucket-policy.json << EOF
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

aws s3api put-bucket-policy --bucket "$BUCKET_NAME" --policy file://templates/bucket-policy.json

# Create DynamoDB Table
print_status "Creating DynamoDB table: $DYNAMODB_TABLE"
aws dynamodb create-table \
    --table-name "$DYNAMODB_TABLE" \
    --attribute-definitions \
        AttributeName=fileId,AttributeType=S \
    --key-schema \
        AttributeName=fileId,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "$REGION"

# Wait for table to be active
aws dynamodb wait table-exists --table-name "$DYNAMODB_TABLE" --region "$REGION"

print_status "Storage resources created successfully!"