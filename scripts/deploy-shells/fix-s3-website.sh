#!/bin/bash

source config.sh

print_step "Fixing S3 website configuration..."

# 1. Disable block public access (required even with ACLs disabled)
print_status "Disabling block public access..."
aws s3api put-public-access-block \
    --bucket "$BUCKET_NAME" \
    --public-access-block-configuration \
    "BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=false,RestrictPublicBuckets=false"

# 2. Enable website hosting
print_status "Enabling website hosting..."
aws s3 website "s3://$BUCKET_NAME/" \
    --index-document index.html \
    --error-document index.html

# 3. Apply proper bucket policy for public read access
print_status "Applying bucket policy for public access..."
cat > templates/bucket-policy-fixed.json << EOF
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "PublicReadGetObject",
            "Effect": "Allow",
            "Principal": "*",
            "Action": [
                "s3:GetObject",
                "s3:GetObjectVersion"
            ],
            "Resource": "arn:aws:s3:::$BUCKET_NAME/*"
        }
    ]
}
EOF

aws s3api put-bucket-policy \
    --bucket "$BUCKET_NAME" \
    --policy file://templates/bucket-policy-fixed.json

# 4. Upload index.html WITHOUT ACL (since ACLs are disabled)
print_status "Uploading index.html (without ACL)..."
if [ -f "templates/index.html" ]; then
    aws s3 cp templates/index.html "s3://$BUCKET_NAME/index.html" \
        --content-type "text/html"
else
    print_error "templates/index.html not found. Please run frontend deployment first."
    exit 1
fi

print_status "✅ Configuration applied. It may take 2-3 minutes to propagate."

WEBSITE_URL="http://$BUCKET_NAME.s3-website-$REGION.amazonaws.com"
print_status "Website URL: $WEBSITE_URL"
print_status "Note: ACLs are disabled (AWS default), using bucket policy for access control"