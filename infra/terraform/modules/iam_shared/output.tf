output "lambda_role_arn" { value = aws_iam_role.lambda.arn }
output "sfn_role_arn" { value = aws_iam_role.sfn.arn }
output "eventbridge_invoke_sfn_role_arn" { value = aws_iam_role.eventbridge_invoke_sfn.arn }