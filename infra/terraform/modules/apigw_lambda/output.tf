output "invoke_url" {
  value = "http://127.0.0.1:4566/restapis/${aws_api_gateway_rest_api.this.id}/${aws_api_gateway_stage.local.stage_name}/_user_request_"
}