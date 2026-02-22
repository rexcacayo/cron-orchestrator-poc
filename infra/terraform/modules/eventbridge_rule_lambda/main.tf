

resource "aws_cloudwatch_event_rule" "this" {
  name                = var.rule_name
  schedule_expression = var.schedule_expression
  tags                = var.tags
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule = aws_cloudwatch_event_rule.this.name
  arn  = var.lambda_arn
  input = var.target_input
}

resource "aws_lambda_permission" "allow_events" {
  statement_id  = "AllowExecutionFromEvents-${replace(var.rule_name, "/[^A-Za-z0-9-_]/", "-")}"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.this.arn
}

