variable "name_prefix" { 
    type = string 
}

variable "lambda_arn"  { 
    type = string 
}

variable "lambda_name" { 
    type = string 
}

variable "tags" { 
    type = map(string) 
    default = {} 
}

variable "region" {
  type = string
}