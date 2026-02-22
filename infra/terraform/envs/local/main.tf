locals {
  dist_dir    = coalesce(var.dist_dir, abspath("${path.module}/../../../../dist"))
  name_prefix = "${var.app}-${var.env}"
  tags = {
    app = var.app
    env = var.env
  }
}

module "dynamodb" {
  source     = "../../modules/dynamodb"
  table_name = "${local.name_prefix}-scheduled_tasks"
  tags       = local.tags
}

module "sns" {
  source     = "../../modules/sns"
  topic_name = "${local.name_prefix}-alerts"
  tags       = local.tags
}

module "iam" {
  source      = "../../modules/iam_shared"
  name_prefix = local.name_prefix

  dynamodb_table_arn = module.dynamodb.table_arn
  sfn_arn            = module.stepfunctions.state_machine_arn
  sns_topic_arn      = module.sns.topic_arn
}

# --- Lambdas (Go custom runtime) ---
module "lambda_get_task" {
  source          = "../../modules/lambda_go"
  name            = "${local.name_prefix}-get-task"
  dist_dir        = local.dist_dir
  dist_subdir     = "get_task"
  role_arn        = module.iam.lambda_role_arn
  use_placeholder = false
  env_vars = {
    TABLE_NAME       = module.dynamodb.table_name
    AWS_ENDPOINT_URL = var.endpoint_docker
    AWS_REGION       = var.region
    TABLE_PK         = "tenantId"
    TABLE_SK         = "taskId"
  }

  tags = local.tags
}

module "lambda_run_task" {
  source          = "../../modules/lambda_go"
  name            = "${local.name_prefix}-run-task"
  dist_dir        = local.dist_dir
  dist_subdir     = "run_task"
  role_arn        = module.iam.lambda_role_arn
  use_placeholder = false
  env_vars = {
    TABLE_NAME       = module.dynamodb.table_name
    ALERT_TOPIC_ARN  = module.sns.topic_arn
    AWS_ENDPOINT_URL = var.endpoint_docker
    AWS_REGION       = var.region
  }

  tags = local.tags
}

module "lambda_notify_failure" {
  source          = "../../modules/lambda_go"
  name            = "${local.name_prefix}-notify-failure"
  dist_dir        = local.dist_dir
  dist_subdir     = "notify_failure"
  role_arn        = module.iam.lambda_role_arn
  use_placeholder = false
  env_vars = {
    ALERT_TOPIC_ARN  = module.sns.topic_arn
    AWS_ENDPOINT_URL = var.endpoint_docker
    AWS_REGION       = var.region
  }

  tags = local.tags
}

module "lambda_api" {
  source          = "../../modules/lambda_go"
  name            = "${local.name_prefix}-api"
  dist_dir        = local.dist_dir
  dist_subdir     = "api"
  role_arn        = module.iam.lambda_role_arn
  use_placeholder = false
  env_vars = {
    TABLE_NAME            = module.dynamodb.table_name
    SFN_ARN               = module.stepfunctions.state_machine_arn
    ALERT_TOPIC_ARN       = module.sns.topic_arn
    EVENT_BUS_NAME        = "default"
    APP_PREFIX            = local.name_prefix
    AWS_ENDPOINT_URL      = var.endpoint_docker
    AWS_REGION            = var.region
    DEFAULT_TARGET_LAMBDA = "${local.name_prefix}-run-task"
    TABLE_PK              = "tenantId"
    TABLE_SK              = "taskId"
  }

  tags = local.tags
}

# --- Step Functions ---
module "stepfunctions" {
  source = "../../modules/stepfunctions"

  name_prefix = local.name_prefix
  role_arn    = module.iam.sfn_role_arn

  get_task_lambda_arn       = module.lambda_get_task.lambda_arn
  run_task_lambda_arn       = module.lambda_run_task.lambda_arn
  notify_failure_lambda_arn = module.lambda_notify_failure.lambda_arn

  tags = local.tags
}

# --- Regla demo: dispara SFN cada 1 minuto ---
module "event_rule_demo" {
  source = "../../modules/eventbridge_rule_lambda"

  rule_name           = "${local.name_prefix}-demo-every-minute"
  schedule_expression = var.demo_schedule_expression

  lambda_arn  = module.lambda_start_execution.lambda_arn
  lambda_name = module.lambda_start_execution.lambda_name

  target_input = jsonencode({
    tenantId = "tenant1"
    taskId   = "demo-task"
  })

  tags = local.tags
}

module "apigw" {
  source      = "../../modules/apigw_lambda"
  name_prefix = local.name_prefix
  region      = var.region
  lambda_arn  = module.lambda_api.lambda_arn
  lambda_name = module.lambda_api.lambda_name

  tags = local.tags
}

module "lambda_start_execution" {
  source      = "../../modules/lambda_go"
  name        = "${local.name_prefix}-start-execution"
  dist_dir    = local.dist_dir
  dist_subdir = "start_execution"
  role_arn    = module.iam.lambda_role_arn

  use_placeholder = false

  env_vars = {
    SFN_ARN          = module.stepfunctions.state_machine_arn
    AWS_ENDPOINT_URL = var.endpoint_docker
  }

  tags = local.tags
}

module "lambda_worker_echo" {
  source          = "../../modules/lambda_go"
  name            = "${local.name_prefix}-worker-echo"
  dist_dir        = local.dist_dir
  dist_subdir     = "worker_echo"
  role_arn        = module.iam.lambda_role_arn
  use_placeholder = false

  env_vars = {
    AWS_ENDPOINT_URL = var.endpoint
    AWS_REGION       = var.region
  }

  tags = local.tags
}