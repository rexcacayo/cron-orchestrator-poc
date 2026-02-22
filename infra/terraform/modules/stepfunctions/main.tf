locals {
  definition = templatefile("${path.module}/orchestrator.asl.json.tftpl", {
    get_task_lambda_arn       = var.get_task_lambda_arn
    run_task_lambda_arn       = var.run_task_lambda_arn
    notify_failure_lambda_arn = var.notify_failure_lambda_arn
  })
}

resource "aws_sfn_state_machine" "this" {
  name       = "${var.name_prefix}-orchestrator"
  role_arn   = var.role_arn
  definition = local.definition

  tags = var.tags
}
