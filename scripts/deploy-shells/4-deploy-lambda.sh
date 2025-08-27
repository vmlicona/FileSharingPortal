#!/bin/bash

# Source configuration
source config.sh

print_step "Deploying Lambda function..."

# Read role ARN from config
if [ ! -f deployed-config.txt ]; then
    print_error "deployed-config.txt not found. Run IAM role script first."
    exit 1
fi
source deployed-config.txt

# Create Lambda function
print_status "Creating Lambda function: $LAMBDA_FUNCTION_NAME"
aws lambda create-function \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --runtime java11 \
    --handler com.example.fileportal.handler.GenerateUploadUrlHandler::handleRequest \
    --role "$LAMBDA_ROLE_ARN" \
    --zip-file "fileb://$JAR_FILE" \
    --region "$REGION" \
    --timeout 30 \
    --memory-size 512

# Wait for function to be active
aws lambda wait function-active --function-name "$LAMBDA_FUNCTION_NAME" --region "$REGION"

# Get function ARN
LAMBDA_ARN=$(aws lambda get-function \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --region "$REGION" \
    --query 'Configuration.FunctionArn' \
    --output text)
echo "LAMBDA_ARN=$LAMBDA_ARN" >> deployed-config.txt

print_status "Lambda function deployed successfully: $LAMBDA_ARN"