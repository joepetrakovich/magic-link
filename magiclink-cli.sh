#!/bin/bash

# MagicLink CLI - Complete Deployment Tool
# A comprehensive command-line interface for deploying MagicLink to Azure or AWS
# This script contains all deployment logic and does not depend on external scripts

set -e  # Exit on any error


# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}


# Function to run command with status messages
run_with_spinner() {
    local message="$1"
    local command="$2"
    
    # Show the starting message
    print_status "$message"
    
    # Run command and show all output
    eval "$command"
    local exit_code=$?
    
    # Show completion status
    if [[ $exit_code -eq 0 ]]; then
        print_success "✅ $message completed successfully"
    else
        print_error "❌ $message failed with exit code $exit_code"
    fi
    
    return $exit_code
}

print_banner() {
    # Clear screen if possible, otherwise just print newlines
    clear 2>/dev/null || echo -e "\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n"
    echo -e "${PURPLE}"
    echo "    ███╗   ███╗  █████╗   ██████╗  ██╗  ██████╗ ██╗     ██╗ ███╗ ██╗ ██╗ ██╗"
    echo "    ████╗ ████║ ██╔══██╗ ██╔════╝  ██║ ██╔═══██ ██║     ██║ ████╗██║ ██║██╔╝"
    echo "    ██╔████╔██║ ███████║ ██║  ███╗ ██║ ██║      ██║     ██║ ██╔████║ █████╝ "
    echo "    ██║╚██╔╝██║ ██╔══██╗ ██║   ██║ ██║ ██║      ██║     ██║ ██║╚███║ ██╔██╗ "
    echo "    ██║ ╚═╝ ██║ ██║  ██║ ╚██████╔╝ ██║ ╚██████╗ ██████╗ ██║ ██║ ╚██║ ██║ ╚██╗"
    echo "    ╚═╝     ╚═╝ ╚═╝  ╚═╝  ╚═════╝  ╚═╝  ╚═════╝ ╚═════╝ ══╝ ╚═╝  ╚═╝ ╚═╝  ╚═╝"
    echo -e "${NC}"
    echo -e "${CYAN}                    🔗 Passwordless Authentication Made Simple 🔗${NC}"
    echo -e "${WHITE}                              Deploy to Azure or AWS${NC}"
    echo ""
}

# Function removed - using Docker to ensure dependencies exist

# Function to generate random JWT secret
generate_jwt_secret() {
    # Generate 64 bytes of random data and encode as base64, then remove padding and special chars
    # This gives us a very strong 64-character secret
    openssl rand -base64 48 | tr -d "=+/" | cut -c1-64
}

# Function to get user input with validation
get_user_input() {
    local prompt="$1"
    local var_name="$2"
    local is_required="${3:-true}"
    
    while true; do
        read -p "$prompt: " input_value
        
        if [[ "$is_required" == "true" && -z "$input_value" ]]; then
            print_error "This field is required. Please enter a value."
            continue
        fi
        
        if [[ -n "$input_value" || "$is_required" == "false" ]]; then
            eval "$var_name='$input_value'"
            break
        fi
    done
}

# ============================================================================
# AWS DEPLOYMENT FUNCTIONS
# ============================================================================


# Function to validate AWS credentials
validate_aws_credentials() {
    print_status "Validating AWS credentials..."
    
    # Check if user is logged in
    if ! aws sts get-caller-identity >/dev/null 2>&1; then
        print_warning "You are not logged in to AWS. Please configure AWS credentials first:"
        echo ""
        print_status "Steps to configure AWS credentials:"
        print_status "1. Go to AWS Console: https://console.aws.amazon.com/"
        print_status "2. Click your account name (top right) → Security credentials"
        print_status "3. Create an access key (Access keys section)"
        print_status "Although its not recommended, using the root account access key is the easist option to avoid permission issues with this tool."
        print_status "4. Use keys in the next step"
        echo ""
        print_status "💡 Region suggestions:"
        print_status "   • Default: us-east-1 (US East - N. Virginia)"
        print_status "   • Popular: us-west-2 (US West - Oregon), eu-west-1 (Europe - Ireland)"
        print_status "   • Full list: https://docs.aws.amazon.com/global-infrastructure/latest/regions/aws-regions.html"
        echo ""
        print_status "Running: aws configure"
        echo ""
         
        # Run aws configure with helpful prompts
        print_status "When prompted:"
        print_status "• Access Key ID: Enter your AWS Access Key ID"
        print_status "• Secret Access Key: Enter your AWS Secret Access Key"
        print_status "• Default region: Enter us-east-1 or your preferred region"
        print_status "• Default output format: Enter json (recommended)"
        echo ""
        
        aws configure
    fi
    
    # Get account ID and region
    print_status "Getting AWS account information..."
    ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text)
    if [[ -z "$ACCOUNT_ID" ]]; then
        print_error "Failed to get AWS account ID"
        exit 1
    fi
    
    AWS_REGION=$(aws configure get region 2>/dev/null || echo "$AWS_DEFAULT_REGION")
    if [[ -z "$AWS_REGION" ]]; then
        print_warning "No AWS region configured. Using us-east-1 as default."
        AWS_REGION="us-east-1"
    fi
    
    print_success "Using AWS account: $ACCOUNT_ID in region: $AWS_REGION"
}

# Function to deploy Terraform infrastructure for AWS
deploy_aws_terraform() {
    print_warning "💰 BILLING NOTICE - AWS INFRASTRUCTURE 💰"
    echo ""
    print_warning "This will create AWS resources that may incur charges:"
    echo "  • Lambda functions (pay per request)"
    echo "  • API Gateway (pay per request)" 
    echo "  • DynamoDB tables (pay per read/write)"
    echo "  • SES email service (pay per email sent)"
    echo "  • CloudWatch logs (pay per GB stored)"
    echo ""
    print_warning "While many AWS services have free tiers, you may be charged for usage."
    print_warning "Monitor your AWS billing dashboard to track costs."
    echo ""
    read -p "Do you understand and accept potential charges? Type 'yes' to continue: " billing_consent
    if [[ "$billing_consent" != "yes" ]]; then
        print_error "Deployment cancelled. You must accept potential charges to continue."
        cd ../..
        exit 1
    fi
    echo ""
    
    print_status "Starting AWS Terraform deployment..."
    
    cd aws/terraform
    
    # Initialize Terraform
    print_status "Initializing Terraform..."
    if ! run_with_spinner "Initializing Terraform..." "terraform init -upgrade"; then
        print_error "Terraform initialization failed. This usually means:"
        print_error "1. Missing required providers (null, archive)"
        print_error "2. Network connectivity issues"
        print_error "3. Terraform registry problems"
        print_status "Please check your internet connection and try again"
        cd ../..
        exit 1
    fi
    
    # Use the region configured in aws configure
    TERRAFORM_AWS_REGION="$AWS_REGION"
    print_status "Using configured AWS region: $TERRAFORM_AWS_REGION"
    
    get_user_input "Project name (default: magiclink)" "PROJECT_NAME" "false"
    PROJECT_NAME=${PROJECT_NAME:-"magiclink"}
    
    # Get environment with explanation
    print_status "Environment Configuration:"
    print_status "This helps organize your deployments (e.g., 'dev', 'staging', 'prod')"
    print_status "It's used for naming and tagging your AWS resources"
    echo ""
    
    get_user_input "Environment name (default: dev)" "ENVIRONMENT" "false"
    ENVIRONMENT=${ENVIRONMENT:-"dev"}
    
    # Validate environment name (alphanumeric and hyphens only)
    if [[ ! "$ENVIRONMENT" =~ ^[a-zA-Z0-9-]+$ ]]; then
        print_error "Invalid environment name. Using 'dev' instead."
        print_error "Environment name can only contain letters, numbers, and hyphens."
        ENVIRONMENT="dev"
    fi
    
    print_success "Using environment: $ENVIRONMENT"
    
    # Generate JWT secret
    JWT_SECRET=$(generate_jwt_secret)
    print_success "Generated secure JWT secret (64 characters)"
    
    # Get noreply email (optional)
    print_status "Email configuration:"
    print_status "Provide an email address used for sending magic codes.  It must be an email you own."
    print_status "In a later step you will verify both a sender and test recipient email address in AWS SES."
    print_status "By default, you'll be setup in sandbox mode, so you can only send emails to AND from verified addresses."
    echo ""
    
    read -p "Noreply email address (required): " NOREPLY_EMAIL
    
    # Error if no email provided since it's required
    if [[ -z "$NOREPLY_EMAIL" ]]; then
        print_error "Noreply email address is required for AWS SES configuration"
        cd ../..
        exit 1
    fi
    
    print_success "Using email: $NOREPLY_EMAIL"
    
    # Clean up any existing plan files and state to ensure fresh run
    print_status "Cleaning up previous Terraform state and plans..."
    rm -f main.tfplan main.tfplan.* main.destroy.tfplan main.destroy.tfplan.*
    rm -f .terraform.lock.hcl
    rm -rf .terraform/
    
    # Initialize Terraform to ensure fresh state
    print_status "Initializing Terraform..."
    run_with_spinner "Initializing Terraform..." "terraform init"
    
    # Create Terraform plan
    print_status "Creating Terraform execution plan..."
    if ! run_with_spinner "Creating Terraform plan..." "terraform plan -out main.tfplan -var=\"aws_region=$TERRAFORM_AWS_REGION\" -var=\"project_name=$PROJECT_NAME\" -var=\"environment=$ENVIRONMENT\" -var=\"jwt_secret=$JWT_SECRET\" -var=\"noreply_email=$NOREPLY_EMAIL\""; then
        print_error "Terraform plan failed. Please check your configuration and try again."
        cd ../..
        exit 1
    fi
    
    # Apply the plan
    print_status "Applying Terraform plan (this may take several minutes)..."
    if ! run_with_spinner "Applying Terraform infrastructure..." "terraform apply main.tfplan"; then
        print_error "Terraform apply failed. Please check the error messages above and try again."
        cd ../..
        exit 1
    fi
    
    # Get outputs
    print_status "Retrieving deployment outputs..."
    if ! API_GATEWAY_URL=$(terraform output -raw api_gateway_url 2>/dev/null); then
        print_error "Failed to get API Gateway URL from Terraform outputs"
        cd ../..
        exit 1
    fi
    
    if ! HEARTBEAT_URL=$(terraform output -raw heartbeat_url 2>/dev/null); then
        print_error "Failed to get Heartbeat URL from Terraform outputs"
        cd ../..
        exit 1
    fi
    
    if ! LOGIN_URL=$(terraform output -raw login_url 2>/dev/null); then
        print_error "Failed to get Login URL from Terraform outputs"
        cd ../..
        exit 1
    fi
    
    if ! VERIFY_URL=$(terraform output -raw verify_url 2>/dev/null); then
        print_error "Failed to get Verify URL from Terraform outputs"
        cd ../..
        exit 1
    fi
    
    # DynamoDB tables are created dynamically by the Storage service
    MAGIC_CODE_TABLE_NAME="MagicCode"
    USER_TABLE_NAME="User"
    
    print_success "Terraform deployment completed successfully!"
    print_status "API Gateway URL: $API_GATEWAY_URL"
    print_status "Heartbeat URL: $HEARTBEAT_URL"
    print_status "Login URL: $LOGIN_URL"
    print_status "Verify URL: $VERIFY_URL"
    print_status "Magic Code Table: $MAGIC_CODE_TABLE_NAME"
    print_status "User Table: $USER_TABLE_NAME"
    
    cd ../..
}

# Function to configure SES
configure_aws_ses() {
    print_status "Configuring Amazon SES for email sending..."
    
    print_warning "You need to verify your email address in Amazon SES to send emails."
    print_status "Follow these steps:"
    echo ""
    print_status "1. Go to AWS Console: https://console.aws.amazon.com/ses/"
    print_status "2. Click on 'Verified identities' in the left menu"
    print_status "3. Click 'Create identity'"
    print_status "4. Select 'Email address' and enter: $NOREPLY_EMAIL"
    print_status "5. Click 'Create identity'"
    print_status "6. Check your email and click the verification link"
    print_status "7. Wait for the status to show 'Verified'"
    echo ""
    print_warning "Note: If you're in the SES sandbox, you can only send emails to verified addresses."
    print_status "To send to any email address, you need to request production access."
    echo ""
    
    # Wait for user confirmation
    while true; do
        read -p "Have you verified your email address in SES? Type 'done' when finished: " confirmation
        if [[ "$confirmation" == "done" || "$confirmation" == "yes" || "$confirmation" == "y" ]]; then
            print_success "SES configuration completed!"
            break
        elif [[ "$confirmation" == "skip" || "$confirmation" == "cancel" ]]; then
            print_warning "Skipping SES configuration. You may encounter errors when sending emails."
            break
        else
            print_error "Please type 'done' when you've verified your email, or 'skip' to continue without it."
        fi
    done
}

# Function to deploy Lambda functions
deploy_aws_lambda_functions() {
    print_warning "💰 BILLING NOTICE - AWS LAMBDA DEPLOYMENT 💰"
    echo ""
    print_warning "Lambda functions will be deployed and may incur charges when invoked:"
    echo "  • Each API call to your endpoints will be billed"
    echo "  • Email sending through SES will be charged per email"
    echo "  • DynamoDB operations will be charged per read/write"
    echo ""
    print_warning "Consider testing with minimal traffic initially to monitor costs."
    echo ""
    read -p "Continue with Lambda deployment? Type 'yes' to proceed: " lambda_consent
    if [[ "$lambda_consent" != "yes" ]]; then
        print_error "Lambda deployment cancelled."
        cd ../..
        exit 1
    fi
    echo ""
    
    print_status "Deploying Lambda functions..."
    
    cd aws/lambda
    
    # Install dependencies
    print_status "Installing npm dependencies..."
    run_with_spinner "Installing npm dependencies..." "npm install"
    
    # Build the project
    print_status "Building TypeScript project..."
    run_with_spinner "Building TypeScript project..." "npm run build"
    
    # The Lambda functions are already deployed by Terraform
    print_success "Lambda functions deployed successfully via Terraform!"
    print_status "Functions are available at:"
    print_status "  - Heartbeat: $HEARTBEAT_URL"
    print_status "  - Login: $LOGIN_URL"
    print_status "  - Verify: $VERIFY_URL"
    
    cd ../..
}

# Function to verify Lambda function deployment
verify_aws_lambda_deployment() {
    print_status "Verifying Lambda function deployment..."
    
    # Check if the Lambda functions exist
    local functions_output=$(aws lambda list-functions --query "Functions[?contains(FunctionName, 'magiclink')].{Name:FunctionName, Runtime:Runtime, State:State}" --output table 2>/dev/null)
    
    if [[ $? -eq 0 ]]; then
        print_success "✅ Lambda functions verified:"
        echo "$functions_output"
    else
        print_warning "⚠️  Could not verify Lambda functions automatically"
        print_status "You can check manually in AWS Console:"
        print_status "Lambda > Functions"
    fi
}

# Function to check health endpoint for AWS
check_aws_health_endpoint() {
    print_status "Checking health endpoint..."
    
    local max_attempts=10
    local attempt=1
    local wait_time=10
    
    print_status "Waiting for API Gateway to be ready (this may take a few minutes)..."
    
    while [[ $attempt -le $max_attempts ]]; do
        print_status "Attempt $attempt/$max_attempts: Checking $HEARTBEAT_URL"
        
        # Use curl to check the endpoint
        if curl -s -f "$HEARTBEAT_URL" >/dev/null 2>&1; then
            local response=$(curl -s "$HEARTBEAT_URL")
            
            # Check if response contains "ok" (works for both "ok" and {"message":"ok"})
            if echo "$response" | grep -q "ok"; then
                print_success "✅ Health check passed! API Gateway is responding correctly."
                print_status "Response: $response"
                return 0
            else
                print_warning "Unexpected response: $response"
                print_status "Expected response to contain 'ok'"
            fi
        else
            print_warning "Health check failed (attempt $attempt/$max_attempts)"
        fi
        
        if [[ $attempt -lt $max_attempts ]]; then
            print_status "Waiting $wait_time seconds before retry..."
            sleep $wait_time
        fi
        
        ((attempt++))
    done
    
    print_error "❌ Health check failed after $max_attempts attempts"
    print_warning "The API Gateway may still be starting up. You can check manually:"
    print_warning "curl $HEARTBEAT_URL"
    print_warning "Expected response: 'ok'"
    
    return 1
}

# Function to generate test configuration for AWS
generate_aws_test_config() {
    print_status "Generating AWS test configuration..."
    
    # Check if AWS-specific templates exist
    if [[ ! -f "templates/app-aws.js" ]]; then
        print_error "AWS app file not found: templates/app-aws.js"
        return 1
    fi
    
    if [[ ! -f "templates/index-aws.html.template" ]]; then
        print_error "AWS HTML template file not found: templates/index-aws.html.template"
        return 1
    fi
    
    # Create the app.js file by replacing placeholders in the AWS app
    sed "s|API_BASE_PLACEHOLDER|$API_GATEWAY_URL|g" templates/app-aws.js > output/app.js
    
    # Create the index.html file by copying the AWS template
    cp templates/index-aws.html.template output/index.html
    
    print_success "AWS test configuration generated: output/app.js and output/index.html"
}

# Function to teardown AWS resources
teardown_aws_resources() {
    print_warning "⚠️  AWS TEARDOWN WARNING ⚠️"
    echo ""
    print_warning "This will DESTROY ALL AWS resources created by this deployment:"
    echo "  - Lambda functions"
    echo "  - API Gateway"
    echo "  - DynamoDB tables"
    echo "  - IAM roles and policies"
    echo "  - All associated data and configurations"
    echo ""
    print_error "THIS ACTION CANNOT BE UNDONE!"
    echo ""
    
    # Show what will be destroyed
    print_status "Checking what resources will be destroyed..."
    cd aws/terraform
    if terraform show -json >/dev/null 2>&1; then
        print_status "Resources that will be destroyed:"
        terraform show -json | jq -r '.values.root_module.resources[]? | select(.type != "data") | "  - \(.type).\(.name): \(.values.name // "unnamed")"' 2>/dev/null || print_warning "Could not list resources (jq not available)"
    fi
    echo ""
    
    # Single confirmation with all disclaimers
    while true; do
        echo ""
        read -p "Proceed with AWS destruction? Type 'yes' to continue or 'no' to cancel: " confirmation
        if [[ "$confirmation" == "yes" ]]; then
            break
        elif [[ "$confirmation" == "no" || "$confirmation" == "cancel" || "$confirmation" == "exit" || "$confirmation" == "quit" ]]; then
            print_status "AWS teardown cancelled by user"
            cd ../..
            return 0
        else
            print_error "Please type 'yes' to continue or 'no' to cancel"
        fi
    done
    
    print_status "Starting AWS teardown process..."
    
    # Check if terraform state exists
    if [[ ! -f "terraform.tfstate" ]]; then
        print_warning "No Terraform state found. Nothing to destroy."
        cd ../..
        return 0
    fi
    
    # Create destroy plan
    print_status "Creating Terraform destroy plan..."
    if ! run_with_spinner "Creating destroy plan..." "terraform plan -destroy -out main.destroy.tfplan"; then
        print_error "Failed to create destroy plan"
        print_status "Trying with dummy variables for destroy operation..."
        if ! run_with_spinner "Creating destroy plan with dummy variables..." "terraform plan -destroy -out main.destroy.tfplan -var=\"jwt_secret=dummy-secret-for-destroy\" -var=\"noreply_email=dummy@example.com\""; then
            print_error "Failed to create destroy plan even with dummy variables"
            cd ../..
            exit 1
        fi
    fi
    
    # Apply destroy plan
    print_status "Applying destroy plan (this may take several minutes)..."
    print_warning "This will permanently delete all AWS resources!"
    
    run_with_spinner "Destroying AWS resources..." "terraform apply main.destroy.tfplan"
    
    if [[ $? -eq 0 ]]; then
        print_success "✅ All AWS resources have been destroyed successfully!"
        
        # Clean up local files
        print_status "Cleaning up local files..."
        rm -f main.tfplan main.tfplan.* main.destroy.tfplan main.destroy.tfplan.*
        rm -f .terraform.lock.hcl
        rm -rf .terraform/
        
        print_success "AWS teardown completed successfully!"
    else
        print_error "❌ AWS teardown failed. Some resources may still exist."
        print_status "Check the AWS Console for remaining resources"
        cd ../..
        exit 1
    fi
    
    cd ../..
}

# ============================================================================
# AZURE DEPLOYMENT FUNCTIONS
# ============================================================================

# Function to validate Azure subscription
validate_azure_subscription() {
    print_status "Validating Azure subscription..."
    
    # Check if user is logged in
    if ! az account show >/dev/null 2>&1; then
        print_warning "You are not logged in to Azure. Please log in first:"
        print_status "Running: az login"
        az login
        az config set extension.use_dynamic_install=yes_without_prompt
    fi
    
    # Get subscription ID
    SUBSCRIPTION_ID=$(az account show --query "id" --output tsv)
    if [[ -z "$SUBSCRIPTION_ID" ]]; then
        print_error "Failed to get Azure subscription ID"
        exit 1
    fi
    
    print_success "Using Azure subscription: $SUBSCRIPTION_ID"
    export ARM_SUBSCRIPTION_ID="$SUBSCRIPTION_ID"
}

# Function to deploy Terraform infrastructure for Azure
deploy_azure_terraform() {
    print_warning "💰 BILLING NOTICE - AZURE INFRASTRUCTURE 💰"
    echo ""
    print_warning "This will create Azure resources that may incur charges:"
    echo "  • Function App (pay per execution)"
    echo "  • Storage Account (pay per GB stored and operations)"
    echo "  • Communication Services (pay per email sent)"
    echo "  • Application Insights (pay per GB ingested)"
    echo "  • Email Communication Service (pay per email sent)"
    echo ""
    print_warning "While Azure offers free tiers for many services, you may be charged for usage."
    print_warning "Monitor your Azure billing dashboard to track costs."
    echo ""
    read -p "Do you understand and accept potential charges? Type 'yes' to continue: " billing_consent
    if [[ "$billing_consent" != "yes" ]]; then
        print_error "Deployment cancelled. You must accept potential charges to continue."
        cd ../..
        exit 1
    fi
    echo ""
    
    print_status "Starting Azure Terraform deployment..."
    
    cd azure/terraform
    
    # Check if already logged in to Azure
    print_status "Checking Azure CLI login status..."
    if ! az account show >/dev/null 2>&1; then
        print_status "Not logged in to Azure. Logging in..."
        az login --use-device-code
        
        if [[ $? -ne 0 ]]; then
            print_error "Failed to login to Azure"
            exit 1
        fi
    else
        print_status "Already logged in to Azure"
    fi
    
    # Get current subscription ID and set it for Terraform
    print_status "Getting current Azure subscription..."
    SUBSCRIPTION_ID=$(az account show --query id -o tsv)
    if [[ -z "$SUBSCRIPTION_ID" ]]; then
        print_error "Could not get Azure subscription ID"
        exit 1
    fi
    print_success "Using Azure subscription: $SUBSCRIPTION_ID"
    export ARM_SUBSCRIPTION_ID="$SUBSCRIPTION_ID"
    
    # Initialize Terraform
    print_status "Initializing Terraform..."
    run_with_spinner "Initializing Terraform..." "terraform init -upgrade"
    
    # Get user preferences for deployment
    print_status "Please provide deployment preferences:"
    echo ""
    print_status "Azure Region Examples:"
    print_status "  - eastus (East US)"
    print_status "  - westus2 (West US 2)"
    print_status "  - westeurope (West Europe)"
    print_status "  - eastasia (East Asia)"
    print_status "  - australiaeast (Australia East)"
    print_status "  - canadacentral (Canada Central)"
    print_status ""
    print_status "📖 Full list of regions: https://learn.microsoft.com/en-us/azure/virtual-machines/regions"
    echo ""
    get_user_input "Resource group location (default: eastus)" "RESOURCE_GROUP_LOCATION" "false"
    RESOURCE_GROUP_LOCATION=${RESOURCE_GROUP_LOCATION:-"eastus"}
    
    echo ""
    print_status "Communications Data Location Examples:"
    print_status "  - United States"
    print_status "  - Europe"
    print_status "  - Asia Pacific"
    print_status "  - Australia"
    print_status "  - United Kingdom"
    echo ""
    get_user_input "Data location for email service (default: United States)" "DATA_LOCATION" "false"
    DATA_LOCATION=${DATA_LOCATION:-"United States"}
    
    # Clean up any existing plan files and state to ensure fresh run
    print_status "Cleaning up previous Terraform state and plans..."
    rm -f main.tfplan main.tfplan.* main.destroy.tfplan main.destroy.tfplan.*
    rm -f .terraform.lock.hcl
    rm -rf .terraform/
    
    # Initialize Terraform to ensure fresh state
    print_status "Initializing Terraform..."
    run_with_spinner "Initializing Terraform..." "terraform init"
    
    # Create Terraform plan
    print_status "Creating Terraform execution plan..."
    run_with_spinner "Creating Terraform plan..." "terraform plan -out main.tfplan -var=\"runtime_name=node\" -var=\"runtime_version=20\" -var=\"resource_group_location=$RESOURCE_GROUP_LOCATION\" -var=\"data_location=$DATA_LOCATION\""
    
    # Apply the plan
    print_status "Applying Terraform plan (this may take several minutes)..."
    run_with_spinner "Applying Terraform infrastructure..." "terraform apply main.tfplan"
    
    # Get outputs
    print_status "Retrieving deployment outputs..."
    RESOURCE_GROUP_NAME=$(terraform output -raw resource_group_name)
    FUNCTION_APP_NAME=$(terraform output -raw fa_name)
    STORAGE_ACCOUNT_NAME=$(terraform output -raw sa_name)
    COMMUNICATION_SERVICE_NAME=$(terraform output -raw acs_name)
    EMAIL_SERVICE_NAME=$(terraform output -raw aecs_name)
    FUNCTION_APP_URL=$(terraform output -raw fa_url)
    
    print_success "Terraform deployment completed successfully!"
    print_status "Resource Group: $RESOURCE_GROUP_NAME"
    print_status "Function App: $FUNCTION_APP_NAME"
    print_status "Storage Account: $STORAGE_ACCOUNT_NAME"
    print_status "Communication Service: $COMMUNICATION_SERVICE_NAME"
    print_status "Email Service: $EMAIL_SERVICE_NAME"
    print_status "Function App URL: $FUNCTION_APP_URL"
    
    cd ../..
}

# Function to get connection strings automatically for Azure
get_azure_connection_strings() {
    print_status "Retrieving Azure Communication Service connection string automatically..."
    
    # Get connection string automatically using Azure CLI
    if run_with_spinner "Getting Communication Service connection string..." "az communication list-key --resource-group '$RESOURCE_GROUP_NAME' --name '$COMMUNICATION_SERVICE_NAME' --query 'primaryConnectionString' --output tsv"; then
        COMMUNICATION_CONNECTION_STRING=$(az communication list-key --resource-group "$RESOURCE_GROUP_NAME" --name "$COMMUNICATION_SERVICE_NAME" --query "primaryConnectionString" --output tsv 2>/dev/null)
        
        if [[ -n "$COMMUNICATION_CONNECTION_STRING" && "$COMMUNICATION_CONNECTION_STRING" != "null" ]]; then
            print_success "✅ Automatically retrieved Communication Service connection string!"
        else
            print_warning "Failed to retrieve connection string automatically. Falling back to manual entry..."
            get_azure_connection_strings_manual
            return
        fi
    else
        print_warning "Failed to retrieve connection string automatically. Falling back to manual entry..."
        get_azure_connection_strings_manual
        return
    fi
    
    # Generate JWT secret
    JWT_SECRET=$(generate_jwt_secret)
    print_success "Generated secure JWT secret (64 characters)"
}

# Function to get connection strings manually for Azure (fallback)
get_azure_connection_strings_manual() {
    print_status "Manual connection string retrieval required..."
    print_warning "Please open the Azure portal and navigate to your Communication Service resource."
    
    echo ""
    print_status "For Azure Communication Service connection string:"
    print_status "   - Go to Azure Portal > Resource Groups > $RESOURCE_GROUP_NAME"
    print_status "   - Click on '$COMMUNICATION_SERVICE_NAME'"
    print_status "   - Go to 'Keys' section"
    print_status "   - Copy the 'Primary Connection String'"
    echo ""
    print_status "Note: Storage Account connection string is automatically configured by Azure Function App"
    echo ""
    
    # Get connection string from user
    get_user_input "Enter Azure Communication Service connection string" "COMMUNICATION_CONNECTION_STRING"
}

# Function to update local.settings.json for Azure
update_azure_local_settings() {
    print_status "Updating local.settings.json with connection strings..."
    
    # Create backup of original file if it exists
    if [ -f "azure/functions/local.settings.json" ]; then
        cp azure/functions/local.settings.json azure/functions/local.settings.json.backup
    fi
    
    # Copy from default template if local.settings.json doesn't exist
    if [ ! -f "azure/functions/local.settings.json" ]; then
        cp azure/functions/local.settings.json.default azure/functions/local.settings.json
    fi
    
    # Read existing JWT_EXPIRY if it exists
    JWT_EXPIRY="7d"  # default value
    if [ -f "azure/functions/local.settings.json" ]; then
        EXISTING_EXPIRY=$(grep -o '"JWT_EXPIRY": "[^"]*"' azure/functions/local.settings.json | cut -d'"' -f4)
        if [ ! -z "$EXISTING_EXPIRY" ]; then
            JWT_EXPIRY="$EXISTING_EXPIRY"
        fi
    fi
    
    # Update the settings
    cat > azure/functions/local.settings.json << EOF
{
  "IsEncrypted": false,
  "Values": {
    "FUNCTIONS_WORKER_RUNTIME": "node",
    "AZURE_COMMUNICATION_CONNECTION_STRING": "$COMMUNICATION_CONNECTION_STRING",
    "JWT_SECRET": "$JWT_SECRET",
    "JWT_EXPIRY": "$JWT_EXPIRY"
  }
}
EOF
    
    print_success "Updated local.settings.json with connection strings and JWT secret"
}

# Function to get noreply email address from Azure Email Communication Service
get_azure_noreply_email() {
    print_status "Getting noreply email address from Azure Email Communication Service..."
    print_warning "You need to retrieve the email address from the Azure Portal."
    echo ""
    print_status "📧 Steps to get your MailFrom email address:"
    print_status "1. Go to Azure Portal: https://portal.azure.com"
    print_status "2. Navigate to: Resource Groups > $RESOURCE_GROUP_NAME"
    print_status "3. Click on the Email Communication Service: $EMAIL_SERVICE_NAME"
    print_status "4. In the left menu, click on 'Domains'"
    print_status "5. Click on the domain (usually 'AzureManagedDomain')"
    print_status "6. Copy the 'MailFrom address' (e.g., donotreply@xxx.azurecomm.net)"
    echo ""
    print_status "💡 Domain Options:"
    print_status "• Use the Azure Managed Domain for testing (easiest option)"
    print_status "• Or add your own custom domain for production use:"
    print_status "  - Click 'Add domain' on the Domains page"
    print_status "  - Follow verification steps for your custom domain"
    print_status "  - Use your custom domain email (e.g., noreply@yourdomain.com)"
    echo ""
    print_warning "This email address will be used to send magic login codes to users."
    echo ""
    
    get_user_input "Enter the MailFrom email address from Azure Email Communication Service" "NOREPLY_EMAIL"
    
    # Validate email format
    if [[ ! "$NOREPLY_EMAIL" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        print_error "Invalid email format. Please enter a valid email address."
        get_user_input "Enter the MailFrom email address from Azure Email Communication Service" "NOREPLY_EMAIL"
    fi
    
    print_success "Noreply email address received: $NOREPLY_EMAIL"
}

# Function to update local.settings.json with email for Azure
update_azure_local_settings_with_email() {
    print_status "Updating local.settings.json with noreply email address..."
    
    # Create backup of current file
    cp azure/functions/local.settings.json azure/functions/local.settings.json.backup
    
    # Read existing JWT_EXPIRY if it exists
    JWT_EXPIRY="7d"  # default value
    if [ -f "azure/functions/local.settings.json" ]; then
        EXISTING_EXPIRY=$(grep -o '"JWT_EXPIRY": "[^"]*"' azure/functions/local.settings.json | cut -d'"' -f4)
        if [ ! -z "$EXISTING_EXPIRY" ]; then
            JWT_EXPIRY="$EXISTING_EXPIRY"
        fi
    fi
    
    # Update the settings with email
    cat > azure/functions/local.settings.json << EOF
{
  "IsEncrypted": false,
  "Values": {
    "FUNCTIONS_WORKER_RUNTIME": "node",
    "AZURE_COMMUNICATION_CONNECTION_STRING": "$COMMUNICATION_CONNECTION_STRING",
    "JWT_SECRET": "$JWT_SECRET",
    "JWT_EXPIRY": "$JWT_EXPIRY",
    "NOREPLY_EMAIL": "$NOREPLY_EMAIL"
  }
}
EOF
    
    print_success "Updated local.settings.json with noreply email address"
}

# Function to deploy Azure Functions
deploy_azure_functions() {
    print_warning "💰 BILLING NOTICE - AZURE FUNCTIONS DEPLOYMENT 💰"
    echo ""
    print_warning "Azure Functions will be deployed and may incur charges when invoked:"
    echo "  • Each API call to your endpoints will be billed"
    echo "  • Email sending through Communication Services will be charged per email"
    echo "  • Storage operations will be charged per transaction"
    echo ""
    print_warning "Consider testing with minimal traffic initially to monitor costs."
    echo ""
    read -p "Continue with Azure Functions deployment? Type 'yes' to proceed: " functions_consent
    if [[ "$functions_consent" != "yes" ]]; then
        print_error "Azure Functions deployment cancelled."
        cd ../..
        exit 1
    fi
    echo ""
    
    print_status "Deploying Azure Functions..."
    
    cd azure/functions
    
    # Install dependencies
    print_status "Installing npm dependencies..."
    run_with_spinner "Installing npm dependencies..." "npm install"
    
    # Build the project
    print_status "Building TypeScript project..."
    run_with_spinner "Building TypeScript project..." "npm run build"
    
    # Deploy to Azure with settings
    print_status "Deploying to Azure Function App '$FUNCTION_APP_NAME' with settings..."
    run_with_spinner "Deploying to Azure Functions..." "func azure functionapp publish \"$FUNCTION_APP_NAME\" --typescript --publish-local-settings"
    
    print_success "Azure Functions deployed successfully!"
    print_status "Function App URL: $FUNCTION_APP_URL"
    print_status "Application settings have been deployed to Azure"
    
    cd ../..
}

# Function to verify app settings deployment for Azure
verify_azure_app_settings() {
    print_status "Verifying application settings deployment..."
    
    # Check if the required settings are present in Azure
    local settings_output=$(az functionapp config appsettings list --name "$FUNCTION_APP_NAME" --resource-group "$RESOURCE_GROUP_NAME" --query "[?name=='AZURE_COMMUNICATION_CONNECTION_STRING' || name=='JWT_SECRET' || name=='AzureWebJobsStorage' || name=='NOREPLY_EMAIL'].{name:name, value:value}" --output table 2>/dev/null)
    
    if [[ $? -eq 0 ]]; then
        print_success "✅ Application settings verified in Azure:"
        # Mask sensitive values in output
        echo "$settings_output" | sed 's/JWT_SECRET.*/JWT_SECRET  [HIDDEN]/' | sed 's/AZURE_COMMUNICATION_CONNECTION_STRING.*/AZURE_COMMUNICATION_CONNECTION_STRING  [HIDDEN]/' | sed 's/AzureWebJobsStorage.*/AzureWebJobsStorage  [HIDDEN]/' | sed 's/NOREPLY_EMAIL.*/NOREPLY_EMAIL  [HIDDEN]/'
    else
        print_warning "⚠️  Could not verify application settings automatically"
        print_status "You can check manually in Azure Portal:"
        print_status "Function App > Configuration > Application settings"
    fi
}

# Function to check health endpoint for Azure
check_azure_health_endpoint() {
    print_status "Checking health endpoint..."
    
    local heartbeat_url="$FUNCTION_APP_URL/api/heartbeat"
    local max_attempts=10
    local attempt=1
    local wait_time=10
    
    print_status "Waiting for Function App to be ready (this may take a few minutes)..."
    
    while [[ $attempt -le $max_attempts ]]; do
        print_status "Attempt $attempt/$max_attempts: Checking $heartbeat_url"
        
        # Use curl to check the endpoint
        if curl -s -f "$heartbeat_url" >/dev/null 2>&1; then
            local response=$(curl -s "$heartbeat_url")
            if [[ "$response" == "ok" ]]; then
                print_success "✅ Health check passed! Function App is responding correctly."
                print_status "Response: $response"
                return 0
            else
                print_warning "Unexpected response: $response"
            fi
        else
            print_warning "Health check failed (attempt $attempt/$max_attempts)"
        fi
        
        if [[ $attempt -lt $max_attempts ]]; then
            print_status "Waiting $wait_time seconds before retry..."
            sleep $wait_time
        fi
        
        ((attempt++))
    done
    
    print_error "❌ Health check failed after $max_attempts attempts"
    print_warning "The Function App may still be starting up. You can check manually:"
    print_warning "curl $heartbeat_url"
    print_warning "Expected response: 'ok'"
    
    return 1
}


# Function to configure CORS settings automatically for Azure
configure_azure_cors() {
    print_status "Configuring CORS settings automatically for Azure Functions..."
    
    # Configure CORS automatically using Azure CLI
    if run_with_spinner "Setting CORS to allow all origins..." "az functionapp cors add --resource-group '$RESOURCE_GROUP_NAME' --name '$FUNCTION_APP_NAME' --allowed-origins '*'"; then
        print_success "✅ CORS configured successfully! All origins are now allowed."
        print_status "Your test page will be able to make requests to the Azure Functions."
    else
        print_warning "Automatic CORS configuration failed. Falling back to manual setup..."
        configure_azure_cors_manual
    fi
}

# Function to configure CORS settings manually for Azure (fallback)
configure_azure_cors_manual() {
    print_status "Manual CORS configuration required..."
    echo ""
    print_warning "You need to configure CORS settings in Azure Portal to allow requests from your test page."
    echo ""
    print_status "Follow these steps:"
    echo ""
    echo "1. Open Azure Portal: https://portal.azure.com"
    echo "2. Navigate to: Function Apps > $FUNCTION_APP_NAME"
    echo "3. In the left menu, click on 'CORS' under 'API'"
    echo "4. Under 'Allowed Origins', add: *"
    echo "5. Click 'Save'"
    echo ""
    print_warning "Important: Add '*' (asterisk) as the allowed origin to allow requests from any domain."
    echo ""
    print_status "This will allow your test page to make requests to the Azure Functions."
    echo ""
    
    # Wait for user confirmation
    while true; do
        read -p "Have you configured CORS settings? Type 'done' when finished: " confirmation
        if [[ "$confirmation" == "done" || "$confirmation" == "yes" || "$confirmation" == "y" ]]; then
            print_success "CORS configuration completed!"
            break
        elif [[ "$confirmation" == "skip" || "$confirmation" == "cancel" ]]; then
            print_warning "Skipping CORS configuration. You may encounter CORS errors when testing."
            break
        else
            print_error "Please type 'done' when you've configured CORS, or 'skip' to continue without it."
        fi
    done
}

# Function to generate test configuration for Azure
generate_azure_test_config() {
    print_status "Generating Azure test configuration..."
    
    # Check if Azure-specific templates exist
    if [[ ! -f "templates/app-azure.js" ]]; then
        print_error "Azure app file not found: templates/app-azure.js"
        return 1
    fi
    
    if [[ ! -f "templates/index-azure.html.template" ]]; then
        print_error "Azure HTML template file not found: templates/index-azure.html.template"
        return 1
    fi
    
    # Create the app.js file by replacing placeholders in the Azure app
    sed "s|API_BASE_PLACEHOLDER|$FUNCTION_APP_URL/api|g" templates/app-azure.js > output/app.js
    
    # Create the index.html file by copying the Azure template
    cp templates/index-azure.html.template output/index.html
    
    print_success "Azure test configuration generated: output/app.js and output/index.html"
}

# Function to teardown Azure resources
teardown_azure_resources() {
    print_warning "⚠️  AZURE TEARDOWN WARNING ⚠️"
    echo ""
    print_warning "This will DESTROY ALL Azure resources created by this deployment:"
    echo "  - Resource Group and all resources within it"
    echo "  - Function App"
    echo "  - Storage Account"
    echo "  - Communication Services"
    echo "  - Application Insights"
    echo "  - All associated data and configurations"
    echo ""
    print_error "THIS ACTION CANNOT BE UNDONE!"
    echo ""
    
    # Show what will be destroyed
    print_status "Checking what resources will be destroyed..."
    cd azure/terraform
    if terraform show -json >/dev/null 2>&1; then
        print_status "Resources that will be destroyed:"
        terraform show -json | jq -r '.values.root_module.resources[]? | select(.type != "data") | "  - \(.type).\(.name): \(.values.name // "unnamed")"' 2>/dev/null || print_warning "Could not list resources (jq not available)"
    fi
    echo ""
    
    # Single confirmation with all disclaimers
    while true; do
        echo ""
        read -p "Proceed with Azure destruction? Type 'yes' to continue or 'no' to cancel: " confirmation
        if [[ "$confirmation" == "yes" ]]; then
            break
        elif [[ "$confirmation" == "no" || "$confirmation" == "cancel" || "$confirmation" == "exit" || "$confirmation" == "quit" ]]; then
            print_status "Azure teardown cancelled by user"
            cd ../..
            return 0
        else
            print_error "Please type 'yes' to continue or 'no' to cancel"
        fi
    done
    
    print_status "Starting Azure teardown process..."
    
    # Check if already logged in to Azure
    print_status "Checking Azure CLI login status..."
    if ! az account show >/dev/null 2>&1; then
        print_status "Not logged in to Azure. Logging in..."
        az login --use-device-code
        
        if [[ $? -ne 0 ]]; then
            print_error "Failed to login to Azure"
            exit 1
        fi
    else
        print_status "Already logged in to Azure"
    fi
    
    # Get current subscription ID and set it for Terraform
    print_status "Getting current Azure subscription..."
    SUBSCRIPTION_ID=$(az account show --query id -o tsv)
    if [[ -z "$SUBSCRIPTION_ID" ]]; then
        print_error "Could not get Azure subscription ID"
        exit 1
    fi
    print_success "Using Azure subscription: $SUBSCRIPTION_ID"
    export ARM_SUBSCRIPTION_ID="$SUBSCRIPTION_ID"
    
    # Check if terraform state exists
    if [[ ! -f "terraform.tfstate" ]]; then
        print_warning "No Terraform state found. Nothing to destroy."
        cd ../..
        return 0
    fi
    
    # Create destroy plan
    print_status "Creating Terraform destroy plan..."
    if ! run_with_spinner "Creating destroy plan..." "terraform plan -destroy -out main.destroy.tfplan"; then
        print_error "Failed to create destroy plan"
        cd ../..
        exit 1
    fi
    
    # Apply destroy plan
    print_status "Applying destroy plan (this may take several minutes)..."
    print_warning "This will permanently delete all Azure resources!"
    
    run_with_spinner "Destroying Azure resources..." "terraform apply main.destroy.tfplan"
    
    if [[ $? -eq 0 ]]; then
        print_success "✅ All Azure resources have been destroyed successfully!"
        
        # Clean up local files
        print_status "Cleaning up local files..."
        rm -f main.tfplan main.tfplan.* main.destroy.tfplan main.destroy.tfplan.*
        rm -f azure/functions/local.settings.json.backup
        rm -f .terraform.lock.hcl
        rm -rf .terraform/
        
        print_success "Azure teardown completed successfully!"
    else
        print_error "❌ Azure teardown failed. Some resources may still exist."
        print_status "Check the Azure Portal for remaining resources"
        cd ../..
        exit 1
    fi
    
    cd ../..
}

# ============================================================================
# SHARED FUNCTIONS
# ============================================================================

# Function to start HTTP server for testing
start_test_server() {
    print_status "Starting HTTP server for testing..."
    
    # First, ensure app.js and index.html exist by generating platform-specific files
    if [[ ! -f "output/app.js" ]]; then
        print_status "App file not found. Generating test configuration first..."
        if [[ -n "$API_GATEWAY_URL" ]]; then
            generate_aws_test_config
        elif [[ -n "$FUNCTION_APP_URL" ]]; then
            generate_azure_test_config
        else
            print_error "No deployment detected. Please run a deployment first."
            return 1
        fi
    else
        # Regenerate app.js and index.html
        print_status "Updating platform-specific files..."
        if [[ -n "$API_GATEWAY_URL" ]]; then
            generate_aws_test_config
        elif [[ -n "$FUNCTION_APP_URL" ]]; then
            generate_azure_test_config
        fi
    fi
    
    # Find an available port starting from 8080
    local port=8080
    local initial_port=8080
    while lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; do
        port=$((port + 1))
    done
    
    if [[ $port -ne $initial_port ]]; then
        print_status "Port $initial_port is in use, using port $port instead"
    fi
    
    # Check if http-server is available
    if command -v http-server >/dev/null 2>&1; then
        print_status "Starting http-server on port $port..."
        print_status "Test page will be available at: http://localhost:$port/index.html"
        print_warning "Press Ctrl+C to stop the server"
        echo ""
        
        # Start the server in the background
        cd output
        http-server -p $port --silent &
        local server_pid=$!
        cd ..
        
        print_success "HTTP server started (PID: $server_pid)"
        print_status "Please open http://localhost:$port/index.html in your browser"
        
        # Give the server a moment to start
        sleep 2
        
        # Wait for user to press Ctrl+C
        print_status "Server is running. Press Ctrl+C to stop..."
        wait $server_pid
        
    elif command -v npx >/dev/null 2>&1; then
        print_status "Installing and starting http-server via npx..."
        print_status "Test page will be available at: http://localhost:$port/index.html"
        print_warning "Press Ctrl+C to stop the server"
        echo ""
        
        # Start the server using npx
        cd output
        npx http-server -p $port --silent &
        local server_pid=$!
        cd ..
        
        print_success "HTTP server started via npx (PID: $server_pid)"
        print_status "Please open http://localhost:$port/index.html in your browser"
        
        # Give the server a moment to start
        sleep 3
        
        # Wait for user to press Ctrl+C
        print_status "Server is running. Press Ctrl+C to stop..."
        wait $server_pid
        
    else
        print_error "Node.js HTTP server not available!"
        print_status "Manually start a server:"
        print_status "  cd output && npx http-server -p $port"
        exit 1
    fi
}

# Function to show help
show_help() {
    echo -e "${WHITE}MagicLink CLI - Available Commands:${NC}"
    echo ""
    echo -e "${GREEN}  start${NC}     - Begin deployment process (choose Azure or AWS)"
    echo -e "${RED}  teardown${NC} - Destroy all deployed resources (DESTRUCTIVE)"
    echo -e "${BLUE}  help${NC}     - Show this help message"
    echo -e "${YELLOW}  exit${NC}    - Exit the CLI"
    echo ""
    echo -e "${CYAN}Usage:${NC}"
    echo "  Type 'start' to begin deployment"
    echo "  Type 'teardown' to destroy resources"
    echo "  Type 'help' to see this message"
    echo "  Type 'exit' to quit"
    echo ""
    echo -e "${WHITE}Platform-specific options:${NC}"
    echo ""
    echo -e "${BLUE}AWS Deployment Steps:${NC}"
    echo "  1. Validate AWS credentials (with guided setup if needed)"
    echo "  2. Deploy infrastructure with Terraform"
    echo "  3. Configure SES for email"
    echo "  4. Deploy Lambda functions"
    echo "  5. Verify deployment"
    echo "  6. Health check"
    echo "  7. Generate test configuration"
    echo "  8. Start test server"
    echo ""
    echo -e "${PURPLE}Azure Deployment Steps:${NC}"
    echo "  1. Validate Azure subscription"
    echo "  2. Deploy infrastructure with Terraform"
    echo "  3. Get connection strings"
    echo "  4. Update local settings"
    echo "  5. Get noreply email"
    echo "  6. Deploy Azure Functions"
    echo "  7. Verify app settings"
    echo "  8. Health check"
    echo "  9. Get function key"
    echo "  10. Configure CORS"
    echo "  11. Generate test configuration"
    echo "  12. Start test server"
    echo ""
}

# Function to deploy to Azure
deploy_azure() {
    print_status "Starting Azure deployment..."
    
    # Execute all Azure deployment steps
    validate_azure_subscription
    deploy_azure_terraform
    get_azure_connection_strings
    update_azure_local_settings
    get_azure_noreply_email
    update_azure_local_settings_with_email
    deploy_azure_functions
    verify_azure_app_settings
    check_azure_health_endpoint
    configure_azure_cors
    generate_azure_test_config
    
    # Track this deployment
    echo "azure" > .last_deployment
    
    print_success "🎉 Azure deployment completed successfully!"
    echo ""
    print_status "Your MagicLink service is deployed at: $FUNCTION_APP_URL"
    echo ""
    
    print_status "Starting test server automatically..."
    start_test_server
}

# Function to deploy to AWS
deploy_aws() {
    print_status "Starting AWS deployment..."
    
    # Execute all AWS deployment steps
    validate_aws_credentials
    deploy_aws_terraform
    configure_aws_ses
    deploy_aws_lambda_functions
    verify_aws_lambda_deployment
    check_aws_health_endpoint
    generate_aws_test_config
    
    # Track this deployment
    echo "aws" > .last_deployment
    
    print_success "🎉 AWS deployment completed successfully!"
    echo ""
    print_status "Your MagicLink service is deployed at: $API_GATEWAY_URL"
    echo ""
    
    print_status "Starting test server automatically..."
    start_test_server
}

# Function to teardown resources
teardown_resources() {
    print_warning "⚠️  TEARDOWN WARNING ⚠️"
    echo ""
    print_warning "This will DESTROY ALL deployed resources!"
    echo ""
    
    # Check if we can auto-detect the last deployment
    if [[ -f ".last_deployment" ]]; then
        local last_platform=$(cat .last_deployment 2>/dev/null | tr -d '\n')
        
        case "$last_platform" in
            "azure")
                print_status "Detected last deployment: Azure"
                print_status "Will teardown Azure resources..."
                teardown_azure_resources
                # Clean up tracking file after successful teardown
                if [[ $? -eq 0 ]]; then
                    rm -f .last_deployment
                fi
                return 0
                ;;
            "aws")
                print_status "Detected last deployment: AWS"
                print_status "Will teardown AWS resources..."
                teardown_aws_resources
                # Clean up tracking file after successful teardown
                if [[ $? -eq 0 ]]; then
                    rm -f .last_deployment
                fi
                return 0
                ;;
            *)
                print_warning "Unknown deployment platform detected: $last_platform"
                print_status "Falling back to manual selection..."
                ;;
        esac
    else
        print_warning "No recent deployment detected."
        print_status "Please select which platform to teardown..."
    fi
    
    # Fallback to manual selection
    echo -e "${YELLOW}Which platform would you like to teardown?${NC}"
    echo "1) Azure"
    echo "2) AWS"
    echo "3) Cancel"
    echo ""
    
    while true; do
        read -p "Enter your choice (1-3): " choice
        case $choice in
            1)
                print_status "Teardown Azure resources..."
                teardown_azure_resources
                break
                ;;
            2)
                print_status "Teardown AWS resources..."
                teardown_aws_resources
                break
                ;;
            3)
                print_status "Teardown cancelled"
                return 0
                ;;
            *)
                print_error "Invalid choice. Please enter 1, 2, or 3."
                ;;
        esac
    done
}

# Function to start deployment process
start_deployment() {
    print_status "Starting MagicLink deployment process..."
    echo ""
    
    # Ask which platform to deploy to
    echo -e "${YELLOW}Which platform would you like to deploy to?${NC}"
    echo "1) Azure (Azure Functions + Communication Services)"
    echo "2) AWS (Lambda + API Gateway + SES)"
    echo "3) Cancel"
    echo ""
    
    while true; do
        read -p "Enter your choice (1-3): " choice
        case $choice in
            1)
                print_status "Selected: Azure"
                deploy_azure
                break
                ;;
            2)
                print_status "Selected: AWS"
                deploy_aws
                break
                ;;
            3)
                print_status "Deployment cancelled"
                return 0
                ;;
            *)
                print_error "Invalid choice. Please enter 1, 2, or 3."
                ;;
        esac
    done
}

# Function to show main menu
show_menu() {
    echo -e "${WHITE}What would you like to do?${NC}"
    echo ""
    echo -e "${GREEN}  start${NC}     - Deploy MagicLink to Azure or AWS"
    echo -e "${RED}  teardown${NC} - Destroy deployed resources"
    echo -e "${CYAN}  test${NC}     - Start test server (if deployment exists)"
    echo -e "${BLUE}  help${NC}     - Show help information"
    echo -e "${YELLOW}  exit${NC}    - Exit the CLI"
    echo ""
}

# Main CLI loop
main() {
    print_banner
    
    # Check if we're in the right directory by looking for key project files
    if [[ ! -d "./aws" && ! -d "./azure" ]]; then
        print_error "MagicLink project directories not found!"
        print_error "Please run this script from the MagicLink project directory."
        print_error "Expected to find 'aws' and 'azure' directories."
        exit 1
    fi
    
    print_success "Welcome to MagicLink CLI! 🚀"
    print_status "This script contains all deployment logic and doesn't depend on external scripts."
    echo ""
    
    while true; do
        show_menu
        read -p "magiclink> " command
        
        case $command in
            start)
                start_deployment
                echo ""
                ;;
            teardown)
                teardown_resources
                echo ""
                ;;
            test)
                start_test_server
                echo ""
                ;;
            help)
                show_help
                ;;
            exit|quit|q)
                print_success "Goodbye! 👋"
                exit 0
                ;;
            "")
                # Empty input, just continue
                ;;
            *)
                print_error "Unknown command: $command"
                print_status "Type 'help' for available commands"
                echo ""
                ;;
        esac
    done
}

# Handle command line arguments
if [[ $# -gt 0 ]]; then
    case "$1" in
        start)
            print_banner
            start_deployment
            ;;
        teardown)
            print_banner
            teardown_resources
            ;;
        test)
            print_banner
            start_test_server
            ;;
        help|--help|-h)
            print_banner
            show_help
            ;;
        *)
            print_error "Unknown argument: $1"
            print_status "Usage: $0 [start|teardown|test|help]"
            exit 1
            ;;
    esac
else
    # Run interactive CLI
    main
fi
