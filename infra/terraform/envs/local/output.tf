output "table_name" { value = module.dynamodb.table_name }
output "sfn_arn" { value = module.stepfunctions.state_machine_arn }
output "sns_topic" { value = module.sns.topic_arn }

output "lambda_api_name" { value = module.lambda_api.lambda_name }
output "demo_rule_name" { value = module.event_rule_demo.rule_name }

output "api_invoke_url" { value = module.apigw.invoke_url }