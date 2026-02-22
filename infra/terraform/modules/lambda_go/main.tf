locals {
  lambda_dir       = "${var.dist_dir}/${var.dist_subdir}"

  build_dir        = "${path.module}/.build"
  placeholder_dir  = "${local.build_dir}/${var.dist_subdir}_placeholder"
  zip_path         = "${local.build_dir}/${var.dist_subdir}.zip"

  source_dir = var.use_placeholder ? local.placeholder_dir : local.lambda_dir
}

resource "null_resource" "prepare_dirs" {
  provisioner "local-exec" {
    command = "mkdir -p ${local.build_dir} ${local.placeholder_dir}"
  }
}

# bootstrap placeholder (script) para que la lambda exista
resource "local_file" "bootstrap" {
  depends_on = [null_resource.prepare_dirs]
  filename   = "${local.placeholder_dir}/bootstrap"
  content    = <<-EOT
  #!/bin/sh
  echo "PLACEHOLDER bootstrap for ${var.name}"
  echo "Input: $1"
  # Mantén el proceso vivo un instante para ver logs si invocas
  exit 0
  EOT
}

resource "null_resource" "chmod_bootstrap" {
  depends_on = [local_file.bootstrap]
  provisioner "local-exec" {
    command = "chmod +x ${local.placeholder_dir}/bootstrap"
  }
}

data "archive_file" "zip" {
  depends_on = [null_resource.chmod_bootstrap]

  type        = "zip"
  source_dir  = local.source_dir
  output_path = local.zip_path
}

resource "aws_lambda_function" "this" {
  function_name = var.name
  role          = var.role_arn

  runtime = "go1.x"
  handler = "main"

  filename         = data.archive_file.zip.output_path
  source_code_hash = data.archive_file.zip.output_base64sha256

  timeout      = var.timeout
  memory_size  = var.memory

  environment {
    variables = var.env_vars
  }

  tags = var.tags
}
