variable "name_prefix" { 
    type = string 
}

variable "rule_name" { 
    type = string 
}

variable "schedule_expression" { 
    type = string 
}

variable "sfn_arn" { 
    type = string 
}

variable "role_arn" { 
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