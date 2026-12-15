output "api_url" {
  description = "Base URL of the API (no trailing slash)."
  value       = aws_apigatewayv2_api.this.api_endpoint
}

output "api_id" {
  value = aws_apigatewayv2_api.this.id
}

output "lambda_function_name" {
  value = aws_lambda_function.users.function_name
}

output "table_name" {
  value = aws_dynamodb_table.users.name
}
