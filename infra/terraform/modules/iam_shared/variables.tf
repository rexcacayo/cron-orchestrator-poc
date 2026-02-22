variable "name_prefix" { 
    type = string 
}

variable "dynamodb_table_arn" { 
    type = string 
}

variable "sfn_arn" { 
    type = string 
}

variable "sns_topic_arn" { 
    type = string 
}