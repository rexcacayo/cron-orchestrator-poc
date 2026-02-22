variable "name_prefix" { 
    type = string 
}

variable "role_arn"    { 
    type = string 
}

variable "get_task_lambda_arn" { 
    type = string 
}

variable "run_task_lambda_arn" { 
    type = string 
}

variable "notify_failure_lambda_arn" { 
    type = string 
}

variable "tags" { 
    type = map(string) 
    default = {} 
}