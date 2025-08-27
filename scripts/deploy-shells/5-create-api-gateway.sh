#!/bin/bash

# Source configuration
source config.sh

print_step "Creating API Gateway..."

# Read Lambda ARN from config
#source deployed-config.txt

# Create REST API
print_status "Creating REST API: $API_GATEWAY_NAME"
API_ID=$(aws apigateway create-rest-api \
    --name "$API_GATEWAY_NAME" \
    --region "$REGION" \
    --query 'id' \
    --output text)
echo "API_ID=$API_ID" >> deployed-config.txt

# Get root resource ID
ROOT_RESOURCE_ID=$(aws apigateway get-resources \
    --rest-api-id "$API_ID" \
    --region "$REGION" \
    --query 'items[0].id' \
    --output text)

# Create resource
RESOURCE_ID=$(aws apigateway create-resource \
    --rest-api-id "$API_ID" \
    --parent-id "$ROOT_RESOURCE_ID" \
    --path-part "files" \
    --region "$REGION" \
    --query 'id' \
    --output text)

# Create POST method
aws apigateway put-method \
    --rest-api-id "$API_ID" \
    --resource-id "$RESOURCE_ID" \
    --http-method POST \
    --authorization-type "NONE" \
    --region "$REGION"

# Integrate with Lambda
aws apigateway put-integration \
    --rest-api-id "$API_ID" \
    --resource-id "$RESOURCE_ID" \
    --http-method POST \
    --type AWS \
    --integration-http-method POST \
    --uri "arn:aws:apigateway:$REGION:lambda:path/2015-03-31/functions/arn:aws:lambda:us-east-2:492149691622:function:GenerateUploadUrl/invocations" \
    --region "$REGION"

# Create method response
aws apigateway put-method-response \
    --rest-api-id "$API_ID" \
    --resource-id "$RESOURCE_ID" \
    --http-method POST \
    --status-code 200 \
    --response-models '{"application/json": "Empty"}' \
    --region "$REGION"

# Create integration response
aws apigateway put-integration-response \
    --rest-api-id "$API_ID" \
    --resource-id "$RESOURCE_ID" \
    --http-method POST \
    --status-code 200 \
    --region "$REGION"

# Add permission for API Gateway to invoke Lambda
aws lambda add-permission \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --statement-id apigateway-test \
    --action lambda:InvokeFunction \
    --principal apigateway.amazonaws.com \
    --source-arn "arn:aws:execute-api:$REGION:$(aws sts get-caller-identity --query Account --output text):$API_ID/*/POST/files" \
    --region "$REGION"

# Deploy API
aws apigateway create-deployment \
    --rest-api-id "$API_ID" \
    --stage-name dev \
    --region "$REGION"

# Get API endpoint URL
API_ENDPOINT="https://$API_ID.execute-api.$REGION.amazonaws.com/dev/files"
echo "API_ENDPOINT=$API_ENDPOINT" >> deployed-config.txt

print_status "API Gateway created successfully!"
print_status "API Endpoint: $API_ENDPOINT"