variable "rule_name" { 
    type = string 
}

variable "schedule_expression" { 
    type = string 
}

variable "lambda_arn" { 
    type = string 
}

variable "lambda_name" { 
    type = string 
}

variable "target_input" { 
    type = string 
    default = null 
}

variable "tags" { 
    type = map(string) 
    default = {} 
}