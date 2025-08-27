#!/bin/bash

# Global Configuration
REGION="us-east-2"
STACK_NAME="file-portal-stack"
TIMESTAMP=$(date +%s)

# Resource Names
BUCKET_NAME="file-portal-bucket-thorito"
DYNAMODB_TABLE="FileMetadata"
LAMBDA_ROLE_NAME="FilePortalLambdaRole"
LAMBDA_FUNCTION_NAME="GenerateUploadUrl"
API_GATEWAY_NAME="FilePortalAPI"

# File Paths
JAR_FILE="../target/file-portal-lambda-1.0-SNAPSHOT.jar"
HTML_FILE="templates/index.html"
BUILD_DIR="../"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Exported variables
export REGION BUCKET_NAME DYNAMODB_TABLE LAMBDA_ROLE_NAME LAMBDA_FUNCTION_NAME
export API_GATEWAY_NAME JAR_FILE HTML_FILE RED GREEN YELLOW BLUE NC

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

print_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Check if AWS CLI is installed
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
}

# Check if user is authenticated with AWS
check_aws_auth() {
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS CLI is not configured. Please run 'aws configure' first."
        exit 1
    fi
}