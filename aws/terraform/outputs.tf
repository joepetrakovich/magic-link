output "api_gateway_url" {
  description = "API Gateway URL"
  value       = "https://${aws_api_gateway_rest_api.magiclink_api.id}.execute-api.${var.aws_region}.amazonaws.com/${var.environment}"
}

output "heartbeat_url" {
  description = "Heartbeat endpoint URL"
  value       = "https://${aws_api_gateway_rest_api.magiclink_api.id}.execute-api.${var.aws_region}.amazonaws.com/${var.environment}/heartbeat"
}

output "login_url" {
  description = "Login endpoint URL"
  value       = "https://${aws_api_gateway_rest_api.magiclink_api.id}.execute-api.${var.aws_region}.amazonaws.com/${var.environment}/login"
}

output "verify_url" {
  description = "Verify endpoint URL"
  value       = "https://${aws_api_gateway_rest_api.magiclink_api.id}.execute-api.${var.aws_region}.amazonaws.com/${var.environment}/verify"
}


output "lambda_function_names" {
  description = "Lambda function names"
  value = {
    heartbeat = aws_lambda_function.heartbeat.function_name
    login     = aws_lambda_function.login.function_name
    verify    = aws_lambda_function.verify.function_name
  }
}

output "api_gateway_id" {
  description = "API Gateway ID"
  value       = aws_api_gateway_rest_api.magiclink_api.id
}

output "dynamodb_table_names" {
  description = "DynamoDB table names"
  value = {
    magic_code_table = aws_dynamodb_table.magic_code_table.name
    user_table       = aws_dynamodb_table.user_table.name
  }
}
