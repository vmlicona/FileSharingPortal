#!/bin/bash

source config.sh

print_step "Checking S3 website configuration..."

# Check if bucket exists
if ! aws s3api head-bucket --bucket "$BUCKET_NAME" 2>/dev/null; then
    print_error "Bucket $BUCKET_NAME does not exist"
    exit 1
fi

# Check website configuration
print_status "Website configuration:"
aws s3api get-bucket-website --bucket "$BUCKET_NAME" 2>/dev/null || \
    print_error "Website hosting not enabled"

# Check public access block
print_status "Public access block settings:"
aws s3api get-public-access-block --bucket "$BUCKET_NAME"

# Check bucket policy
print_status "Bucket policy:"
aws s3api get-bucket-policy --bucket "$BUCKET_NAME" --query Policy --output text 2>/dev/null | \
    python -m json.tool || print_error "No bucket policy or invalid policy"

# Check if file exists
print_status "Checking if index.html exists:"
aws s3 ls "s3://$BUCKET_NAME/index.html" 2>/dev/null && \
    print_status "✓ index.html found" || \
    print_error "index.html not found in bucket"

# Get website URL
WEBSITE_URL="http://$BUCKET_NAME.s3-website-$REGION.amazonaws.com"
print_status "Website URL: $WEBSITE_URL"

# Test connectivity
print_status "Testing connectivity..."
if curl -s -I "$WEBSITE_URL" | head -1 | grep -q "200\|403"; then
    print_status "✓ Website is accessible"
else
    print_error "✗ Website is not accessible"
fi