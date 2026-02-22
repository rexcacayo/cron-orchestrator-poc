variable "region" {
  type = string
}

variable "env" {
  type = string
}

variable "endpoint" {
  type = string
}

variable "endpoint_host" {
  type = string
}

variable "endpoint_docker" {
  type = string
}

variable "app" {
  type = string
}

variable "dist_dir" {
  type        = string
  description = "Ruta al directorio dist/ (si se omite, se calcula automáticamente)"
  default     = null
}


# demo: regla cada 1 minuto
variable "demo_schedule_expression" {
  type    = string
  default = "rate(1 minute)"
}

variable "AWS_ENDPOINT_URL" {
  type = string
}