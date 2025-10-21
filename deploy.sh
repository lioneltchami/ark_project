#!/bin/bash

################################################################################
# Apoti Marketplace Database Security Framework - Deployment Script
#
# This script automates the deployment of the secure database infrastructure
#
# Usage:
#   ./deploy.sh [environment] [action]
#
# Examples:
#   ./deploy.sh prod plan       # Plan production deployment
#   ./deploy.sh prod apply      # Apply production deployment
#   ./deploy.sh stage destroy   # Destroy staging environment
#
# Requirements:
#   - Terragrunt >= 0.55.0
#   - Terraform >= 1.6.0
#   - AWS CLI >= 2.0
#   - jq (for JSON parsing)
################################################################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
print_header() {
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}  $1${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Validate prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"

    local all_ok=true

    # Check Terragrunt
    if command_exists terragrunt; then
        local tg_version=$(terragrunt -v | head -n1 | awk '{print $3}' | tr -d 'v')
        print_success "Terragrunt installed: v$tg_version"
    else
        print_error "Terragrunt not found. Install from: https://terragrunt.gruntwork.io"
        all_ok=false
    fi

    # Check Terraform
    if command_exists terraform; then
        local tf_version=$(terraform version | head -n1 | awk '{print $2}' | tr -d 'v')
        print_success "Terraform installed: v$tf_version"
    else
        print_error "Terraform not found. Install from: https://www.terraform.io/downloads"
        all_ok=false
    fi

    # Check AWS CLI
    if command_exists aws; then
        local aws_version=$(aws --version | awk '{print $1}' | cut -d'/' -f2)
        print_success "AWS CLI installed: v$aws_version"
    else
        print_error "AWS CLI not found. Install from: https://aws.amazon.com/cli/"
        all_ok=false
    fi

    # Check jq
    if command_exists jq; then
        print_success "jq installed"
    else
        print_warning "jq not found. Some features may not work. Install with: brew install jq"
    fi

    if [ "$all_ok" = false ]; then
        print_error "Prerequisites not met. Please install missing tools."
        exit 1
    fi

    echo ""
}

# Check AWS credentials
check_aws_credentials() {
    print_header "Checking AWS Credentials"

    if aws sts get-caller-identity >/dev/null 2>&1; then
        local account_id=$(aws sts get-caller-identity --query Account --output text)
        local user_arn=$(aws sts get-caller-identity --query Arn --output text)
        print_success "AWS credentials valid"
        print_info "Account ID: $account_id"
        print_info "User/Role: $user_arn"
    else
        print_error "AWS credentials not configured or invalid"
        print_info "Run: aws configure"
        exit 1
    fi

    echo ""
}

# Setup S3 backend
setup_backend() {
    local env=$1
    local region=${2:-us-east-1}
    local bucket="apoti-marketplace-terraform-state-${env}"
    local table="apoti-marketplace-terraform-locks-${env}"

    print_header "Setting Up Terraform Backend"

    # Check if S3 bucket exists
    if aws s3 ls "s3://${bucket}" 2>/dev/null; then
        print_success "S3 bucket exists: ${bucket}"
    else
        print_info "Creating S3 bucket: ${bucket}"
        aws s3 mb "s3://${bucket}" --region "${region}"

        # Enable versioning
        aws s3api put-bucket-versioning \
            --bucket "${bucket}" \
            --versioning-configuration Status=Enabled

        # Enable encryption
        aws s3api put-bucket-encryption \
            --bucket "${bucket}" \
            --server-side-encryption-configuration '{
                "Rules": [{
                    "ApplyServerSideEncryptionByDefault": {
                        "SSEAlgorithm": "AES256"
                    }
                }]
            }'

        print_success "S3 bucket created and configured"
    fi

    # Check if DynamoDB table exists
    if aws dynamodb describe-table --table-name "${table}" --region "${region}" >/dev/null 2>&1; then
        print_success "DynamoDB table exists: ${table}"
    else
        print_info "Creating DynamoDB table: ${table}"
        aws dynamodb create-table \
            --table-name "${table}" \
            --attribute-definitions AttributeName=LockID,AttributeType=S \
            --key-schema AttributeName=LockID,KeyType=HASH \
            --billing-mode PAY_PER_REQUEST \
            --region "${region}"

        print_success "DynamoDB table created"
    fi

    echo ""
}

# Validate configuration
validate_config() {
    local env=$1

    print_header "Validating Configuration"

    # Check if account.hcl exists
    if [ -f "${env}/account.hcl" ]; then
        print_success "Found ${env}/account.hcl"

        # Check if account_id is set
        if grep -q "account_id.*YOUR_ACTUAL_AWS_ACCOUNT_ID" "${env}/account.hcl"; then
            print_error "Please update account_id in ${env}/account.hcl"
            exit 1
        fi
    else
        print_error "Configuration file not found: ${env}/account.hcl"
        exit 1
    fi

    # Check if region.hcl exists
    if [ -f "${env}/us-east-1/region.hcl" ]; then
        print_success "Found ${env}/us-east-1/region.hcl"
    else
        print_error "Configuration file not found: ${env}/us-east-1/region.hcl"
        exit 1
    fi

    echo ""
}

# Deploy module
deploy_module() {
    local env=$1
    local region=$2
    local module=$3
    local action=$4

    local module_path="${env}/${region}/${module}"

    if [ ! -d "$module_path" ]; then
        print_error "Module not found: $module_path"
        return 1
    fi

    print_info "Processing: $module"

    cd "$module_path"

    # Initialize if needed
    if [ ! -d ".terragrunt-cache" ]; then
        terragrunt init
    fi

    # Execute action
    case $action in
        plan)
            terragrunt plan
            ;;
        apply)
            terragrunt apply -auto-approve
            ;;
        destroy)
            terragrunt destroy -auto-approve
            ;;
        *)
            print_error "Unknown action: $action"
            cd - >/dev/null
            return 1
            ;;
    esac

    cd - >/dev/null
    print_success "Completed: $module"
}

# Main deployment
main_deploy() {
    local env=$1
    local action=$2
    local region=${3:-us-east-1}

    print_header "Apoti Marketplace Database Security Framework"
    print_info "Environment: $env"
    print_info "Region: $region"
    print_info "Action: $action"
    echo ""

    # Check prerequisites
    check_prerequisites

    # Check AWS credentials
    check_aws_credentials

    # Setup backend
    setup_backend "$env" "$region"

    # Validate configuration
    validate_config "$env"

    # Get DB password from Secrets Manager if applying
    if [ "$action" = "apply" ]; then
        print_header "Retrieving Database Password"

        # Try to get password from Secrets Manager
        if command_exists jq; then
            if aws secretsmanager get-secret-value \
                --secret-id "${env}/apotimarketplace/master" \
                --query SecretString --output text 2>/dev/null | jq -r '.password' >/dev/null 2>&1; then

                export TF_VAR_db_password=$(aws secretsmanager get-secret-value \
                    --secret-id "${env}/apotimarketplace/master" \
                    --query SecretString --output text | jq -r '.password')
                print_success "Retrieved DB password from Secrets Manager"
            else
                print_warning "Could not retrieve password from Secrets Manager"
                print_info "It will be created during secrets-manager deployment"
            fi
        fi
        echo ""
    fi

    # Module deployment order
    local modules=(
        "kms"
        "vpc"
        "security-groups"
        "iam"
        "rds-parameter-group"
        "secrets-manager"
        "rds"
    )

    if [ "$action" = "destroy" ]; then
        # Reverse order for destruction
        modules=($(echo "${modules[@]}" | tr ' ' '\n' | tac | tr '\n' ' '))

        # Disable deletion protection first
        print_warning "Disabling deletion protection..."
        cd "${env}/${region}/rds"
        terragrunt apply -auto-approve -var="deletion_protection=false" || true
        cd - >/dev/null
    fi

    # Deploy/destroy each module
    local total=${#modules[@]}
    local current=0

    for module in "${modules[@]}"; do
        ((current++))
        print_header "[$current/$total] ${action^}: $module"

        if ! deploy_module "$env" "$region" "$module" "$action"; then
            print_error "Failed to $action $module"
            exit 1
        fi

        echo ""
    done

    print_header "Deployment Summary"
    print_success "All modules processed successfully!"

    if [ "$action" = "apply" ]; then
        print_info ""
        print_info "Next Steps:"
        print_info "1. Verify RDS instance: aws rds describe-db-instances --db-instance-identifier ${env}-apotimarketplace"
        print_info "2. Get connection details: cd ${env}/${region}/rds && terragrunt output"
        print_info "3. Review DEPLOYMENT_GUIDE.md for post-deployment tasks"
        print_info "4. Complete SECURITY_CHECKLIST.md action items"
    fi
}

# Show help
show_help() {
    cat << EOF
Apoti Marketplace Database Security Framework - Deployment Script

Usage:
    ./deploy.sh [environment] [action] [region]

Arguments:
    environment     Environment name (prod, stage, dev)
    action          Action to perform (plan, apply, destroy)
    region          AWS region (default: us-east-1)

Examples:
    ./deploy.sh prod plan          # Plan production deployment
    ./deploy.sh prod apply         # Deploy production infrastructure
    ./deploy.sh stage apply        # Deploy staging infrastructure
    ./deploy.sh dev destroy        # Destroy development infrastructure

Prerequisites:
    - Terragrunt >= 0.55.0
    - Terraform >= 1.6.0
    - AWS CLI >= 2.0
    - jq (optional, for JSON parsing)
    - Valid AWS credentials configured

Before Running:
    1. Update [environment]/account.hcl with your AWS account ID
    2. Review [environment]/us-east-1/region.hcl settings
    3. Ensure AWS credentials are configured: aws configure

Documentation:
    - README.md               - Project overview
    - QUICK_START.md          - 15-minute setup guide
    - DEPLOYMENT_GUIDE.md     - Comprehensive deployment instructions
    - SECURITY_CHECKLIST.md   - PCI DSS compliance checklist

EOF
}

# Main script
if [ $# -lt 2 ]; then
    show_help
    exit 1
fi

ENV=$1
ACTION=$2
REGION=${3:-us-east-1}

# Validate environment
if [ ! -d "$ENV" ]; then
    print_error "Environment not found: $ENV"
    print_info "Available environments: prod, stage, dev"
    exit 1
fi

# Validate action
case $ACTION in
    plan|apply|destroy)
        ;;
    *)
        print_error "Invalid action: $ACTION"
        print_info "Valid actions: plan, apply, destroy"
        exit 1
        ;;
esac

# Run deployment
main_deploy "$ENV" "$ACTION" "$REGION"
