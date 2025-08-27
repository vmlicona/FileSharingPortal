#!/bin/bash

# Source configuration
source config.sh

print_step "Starting complete deployment of File Portal..."

# Create templates directory
mkdir -p templates

# Execute all scripts in order
./1-setup-prerequisites.sh
./2-create-storage.sh
./3-create-iam-role.sh
./4-deploy-lambda.sh
./5-create-api-gateway.sh
./6-deploy-frontend.sh

# Display final information
source deployed-config.txt

print_status "🎉 Deployment completed successfully!"
print_status ""
print_status "📋 Deployment Summary:"
print_status "   S3 Bucket: $BUCKET_NAME"
print_status "   DynamoDB Table: $DYNAMODB_TABLE"
print_status "   Lambda Function: $LAMBDA_FUNCTION_NAME"
print_status "   API Gateway: $API_ENDPOINT"
print_status "   Website URL: $WEBSITE_URL"
print_status ""
print_status "🚀 Next steps:"
print_status "   1. Open your website: $WEBSITE_URL"
print_status "   2. Upload a file using the web interface"
print_status "   3. Test the API endpoint with curl:"
print_status "      curl -X POST $API_ENDPOINT \\"
print_status "        -H \"Content-Type: application/json\" \\"
print_status "        -d '{\"fileName\": \"test.txt\"}'"
print_status ""
print_warning "💡 Remember to run './7-cleanup-resources.sh' when done to avoid charges!"