#!/bin/bash

# Source configuration
source config.sh

print_step "Setting up prerequisites..."

# Check AWS CLI
check_aws_cli
check_aws_auth

# Build Java project
print_status "Building Java project..."
cd "$BUILD_DIR" || exit 1
mvn clean package
if [ $? -ne 0 ]; then
    print_error "Maven build failed"
    exit 1
fi
cd - > /dev/null || exit 1

# Check if JAR file exists
if [ ! -f "$JAR_FILE" ]; then
    print_error "JAR file not found: $JAR_FILE"
    exit 1
fi

print_status "Prerequisites setup completed successfully!"