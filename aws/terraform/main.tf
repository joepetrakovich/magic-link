# This Terraform configuration creates AWS Lambda functions with DynamoDB and SES
# for the MagicLink authentication service

# Create a random pet to generate a unique resource group name
resource "random_pet" "rg_name" {
  prefix = var.resource_group_name_prefix
}

# Random String for unique naming of resources
resource "random_string" "name" {
  length  = 8
  special = false
  upper   = false
  lower   = true
  numeric = false
}

# Common tags for all resources
locals {
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
    Service     = "magiclink"
    DeploymentId = random_string.name.result
  }
}

# Add tags to random resources
resource "null_resource" "tag_random_pet" {
  triggers = {
    pet_name = random_pet.rg_name.id
  }
  
  provisioner "local-exec" {
    command = "echo 'Random pet tagged: ${random_pet.rg_name.id}'"
  }
}

resource "null_resource" "tag_random_string" {
  triggers = {
    string_value = random_string.name.result
  }
  
  provisioner "local-exec" {
    command = "echo 'Random string tagged: ${random_string.name.result}'"
  }
}

# Create DynamoDB tables
resource "aws_dynamodb_table" "magic_code_table" {
  name           = "${var.project_name}-${var.environment}-${random_string.name.result}-MagicCode"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "email"
  range_key      = "code"

  attribute {
    name = "email"
    type = "S"
  }

  attribute {
    name = "code"
    type = "S"
  }

  tags = merge(local.common_tags, {
    Name = "MagicCodeTable"
    Type = "DynamoDB"
  })
}

resource "aws_dynamodb_table" "user_table" {
  name           = "${var.project_name}-${var.environment}-${random_string.name.result}-User"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "email"
  range_key      = "id"

  attribute {
    name = "email"
    type = "S"
  }

  attribute {
    name = "id"
    type = "S"
  }

  tags = merge(local.common_tags, {
    Name = "UserTable"
    Type = "DynamoDB"
  })
}

# Data source for AWS caller identity
data "aws_caller_identity" "current" {}

# Create IAM role for Lambda functions
resource "aws_iam_role" "lambda_role" {
  name = "${var.project_name}-lambda-role-${random_string.name.result}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "LambdaExecutionRole"
    Type = "IAM"
  })
}

# Attach basic execution policy to Lambda role
resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Create IAM policy for DynamoDB access
resource "aws_iam_policy" "lambda_dynamodb_policy" {
  name        = "${var.project_name}-lambda-dynamodb-policy-${random_string.name.result}"
  description = "Policy for Lambda to access DynamoDB tables"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:CreateTable",
          "dynamodb:DescribeTable",
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:UpdateItem",
          "dynamodb:DeleteItem",
          "dynamodb:Query",
          "dynamodb:Scan"
        ]
        Resource = [
          "arn:aws:dynamodb:${var.aws_region}:${data.aws_caller_identity.current.account_id}:table/${var.project_name}-${var.environment}-${random_string.name.result}-MagicCode",
          "arn:aws:dynamodb:${var.aws_region}:${data.aws_caller_identity.current.account_id}:table/${var.project_name}-${var.environment}-${random_string.name.result}-User"
        ]
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "LambdaDynamoDBPolicy"
    Type = "IAM"
  })
}

# Create IAM policy for SES access
resource "aws_iam_policy" "lambda_ses_policy" {
  name        = "${var.project_name}-lambda-ses-policy-${random_string.name.result}"
  description = "Policy for Lambda to send emails via SES"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ses:SendEmail",
          "ses:SendRawEmail"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "LambdaSESPolicy"
    Type = "IAM"
  })
}

# Attach DynamoDB policy to Lambda role
resource "aws_iam_role_policy_attachment" "lambda_dynamodb" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.lambda_dynamodb_policy.arn
}

# Attach SES policy to Lambda role
resource "aws_iam_role_policy_attachment" "lambda_ses" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.lambda_ses_policy.arn
}

# Create Lambda function for Heartbeat
resource "aws_lambda_function" "heartbeat" {
  filename         = "heartbeat.zip"
  function_name    = "${var.project_name}-heartbeat-${random_string.name.result}"
  role            = aws_iam_role.lambda_role.arn
  handler         = "dist/functions/Heartbeat.handler"
  source_code_hash = data.archive_file.heartbeat_zip.output_base64sha256
  runtime         = "nodejs22.x"
  timeout         = 30

  tags = merge(local.common_tags, {
    Name = "Heartbeat"
    Type = "Lambda"
  })
}

# Create Lambda function for Login
resource "aws_lambda_function" "login" {
  filename         = "login.zip"
  function_name    = "${var.project_name}-login-${random_string.name.result}"
  role            = aws_iam_role.lambda_role.arn
  handler         = "dist/functions/Login.handler"
  source_code_hash = data.archive_file.login_zip.output_base64sha256
  runtime         = "nodejs22.x"
  timeout         = 30

  environment {
    variables = {
      NOREPLY_EMAIL = var.noreply_email
      MAGIC_CODE_TABLE_NAME = aws_dynamodb_table.magic_code_table.name
      USER_TABLE_NAME = aws_dynamodb_table.user_table.name
    }
  }

  tags = merge(local.common_tags, {
    Name = "Login"
    Type = "Lambda"
  })
}

# Create Lambda function for Verify
resource "aws_lambda_function" "verify" {
  filename         = "verify.zip"
  function_name    = "${var.project_name}-verify-${random_string.name.result}"
  role            = aws_iam_role.lambda_role.arn
  handler         = "dist/functions/Verify.handler"
  source_code_hash = data.archive_file.verify_zip.output_base64sha256
  runtime         = "nodejs22.x"
  timeout         = 30

  environment {
    variables = {
      JWT_SECRET = var.jwt_secret
      JWT_EXPIRY = var.jwt_expiry
      MAGIC_CODE_TABLE_NAME = aws_dynamodb_table.magic_code_table.name
      USER_TABLE_NAME = aws_dynamodb_table.user_table.name
    }
  }

  tags = merge(local.common_tags, {
    Name = "Verify"
    Type = "Lambda"
  })
}

# Create API Gateway
resource "aws_api_gateway_rest_api" "magiclink_api" {
  name        = "${var.project_name}-api-${random_string.name.result}"
  description = "MagicLink API Gateway"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = merge(local.common_tags, {
    Name = "MagicLinkAPI"
    Type = "APIGateway"
  })
}

# Enable CORS for all methods
resource "aws_api_gateway_method" "options" {
  rest_api_id   = aws_api_gateway_rest_api.magiclink_api.id
  resource_id   = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  resource_id = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  http_method = aws_api_gateway_method.options.http_method
  type        = "MOCK"
  
  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "options" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  resource_id = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  http_method = aws_api_gateway_method.options.http_method
  status_code = "200"
  
  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  resource_id = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  http_method = aws_api_gateway_method.options.http_method
  status_code = aws_api_gateway_method_response.options.status_code
  
  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,POST,PUT,DELETE,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }
}

# Create API Gateway resources and methods
resource "aws_api_gateway_resource" "heartbeat" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  parent_id   = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  path_part   = "heartbeat"
}

resource "aws_api_gateway_method" "heartbeat_get" {
  rest_api_id   = aws_api_gateway_rest_api.magiclink_api.id
  resource_id   = aws_api_gateway_resource.heartbeat.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "heartbeat_integration" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  resource_id = aws_api_gateway_resource.heartbeat.id
  http_method = aws_api_gateway_method.heartbeat_get.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.heartbeat.invoke_arn
}

resource "aws_api_gateway_resource" "login" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  parent_id   = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  path_part   = "login"
}

resource "aws_api_gateway_method" "login_post" {
  rest_api_id   = aws_api_gateway_rest_api.magiclink_api.id
  resource_id   = aws_api_gateway_resource.login.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "login_integration" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  resource_id = aws_api_gateway_resource.login.id
  http_method = aws_api_gateway_method.login_post.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.login.invoke_arn
}

resource "aws_api_gateway_resource" "verify" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  parent_id   = aws_api_gateway_rest_api.magiclink_api.root_resource_id
  path_part   = "verify"
}

resource "aws_api_gateway_method" "verify_post" {
  rest_api_id   = aws_api_gateway_rest_api.magiclink_api.id
  resource_id   = aws_api_gateway_resource.verify.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "verify_integration" {
  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id
  resource_id = aws_api_gateway_resource.verify.id
  http_method = aws_api_gateway_method.verify_post.http_method

  integration_http_method = "POST"
  type                   = "AWS_PROXY"
  uri                    = aws_lambda_function.verify.invoke_arn
}

# Deploy API Gateway
resource "aws_api_gateway_deployment" "magiclink_deployment" {
  depends_on = [
    aws_api_gateway_integration.heartbeat_integration,
    aws_api_gateway_integration.login_integration,
    aws_api_gateway_integration.verify_integration,
  ]

  rest_api_id = aws_api_gateway_rest_api.magiclink_api.id

  lifecycle {
    create_before_destroy = true
  }
}

# Create API Gateway Stage
resource "aws_api_gateway_stage" "magiclink_stage" {
  deployment_id = aws_api_gateway_deployment.magiclink_deployment.id
  rest_api_id   = aws_api_gateway_rest_api.magiclink_api.id
  stage_name    = var.environment

  tags = {
    Name        = "${var.project_name}-${var.environment}-stage"
    Environment = var.environment
    Project     = var.project_name
  }
}

# Grant API Gateway permission to invoke Lambda functions
resource "aws_lambda_permission" "heartbeat_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.heartbeat.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.magiclink_api.execution_arn}/*/*"
}

resource "aws_lambda_permission" "login_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.login.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.magiclink_api.execution_arn}/*/*"
}

resource "aws_lambda_permission" "verify_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.verify.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.magiclink_api.execution_arn}/*/*"
}

# Data sources for Lambda function packages
data "archive_file" "heartbeat_zip" {
  type        = "zip"
  source_dir  = "../lambda"
  output_path = "heartbeat.zip"
  depends_on  = [null_resource.build_lambda]
  
  excludes = [
    "src/**",
    "*.json",
    "*.md",
    "tsconfig.json",
    ".git/**"
  ]
}

data "archive_file" "login_zip" {
  type        = "zip"
  source_dir  = "../lambda"
  output_path = "login.zip"
  depends_on  = [null_resource.build_lambda]
  
  excludes = [
    "src/**",
    "*.json",
    "*.md",
    "tsconfig.json",
    ".git/**"
  ]
}

data "archive_file" "verify_zip" {
  type        = "zip"
  source_dir  = "../lambda"
  output_path = "verify.zip"
  depends_on  = [null_resource.build_lambda]
  
  excludes = [
    "src/**",
    "*.json",
    "*.md",
    "tsconfig.json",
    ".git/**"
  ]
}

# Build Lambda functions
resource "null_resource" "build_lambda" {
  provisioner "local-exec" {
    command = "cd ../lambda && npm install && npm run build"
  }
}
