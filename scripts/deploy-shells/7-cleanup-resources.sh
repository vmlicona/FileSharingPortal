#!/bin/bash

# Source configuration
source config.sh

print_step "Cleaning up resources..."

# Read deployed resources from config
if [ -f deployed-config.txt ]; then
    source deployed-config.txt
fi

# Delete Lambda function
print_status "Deleting Lambda function..."
aws lambda delete-function --function-name "$LAMBDA_FUNCTION_NAME" --region "$REGION" 2>/dev/null || true

# Delete API Gateway
if [ -n "$API_ID" ]; then
    print_status "Deleting API Gateway..."
    aws apigateway delete-rest-api --rest-api-id "$API_ID" --region "$REGION" 2>/dev/null || true
fi

# Delete DynamoDB table
print_status "Deleting DynamoDB table..."
aws dynamodb delete-table --table-name "$DYNAMODB_TABLE" --region "$REGION" 2>/dev/null || true

# Delete S3 bucket
print_status "Deleting S3 bucket..."
aws s3 rm "s3://$BUCKET_NAME" --recursive 2>/dev/null || true
aws s3api delete-bucket --bucket "$BUCKET_NAME" --region "$REGION" 2>/dev/null || true

# Delete IAM role and policies
print_status "Deleting IAM role..."
aws iam detach-role-policy --role-name "$LAMBDA_ROLE_NAME" --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess 2>/dev/null || true
aws iam detach-role-policy --role-name "$LAMBDA_ROLE_NAME" --policy-arn arn:aws:iam::aws:policy/AmazonDynamoDBFullAccess 2>/dev/null || true
aws iam detach-role-policy --role-name "$LAMBDA_ROLE_NAME" --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole 2>/dev/null || true
aws iam delete-role --role-name "$LAMBDA_ROLE_NAME" 2>/dev/null || true

# Clean up local files
rm -f deployed-config.txt
rm -f templates/*.json

print_status "Cleanup completed successfully!"