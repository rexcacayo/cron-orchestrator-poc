variable "name" { 
    type = string 
}

variable "role_arn" { 
    type = string 
}

variable "dist_dir" { 
    type = string 
}

variable "dist_subdir" { 
    type = string 
}

variable "timeout" { 
    type = number 
    default = 120
}

variable "memory" { 
    type = number 
    default = 256 
}

variable "env_vars" { 
    type = map(string) 
    default = {} 
}

variable "tags" { 
    type = map(string) 
    default = {} 
}

variable "use_placeholder" {
  type    = bool
  default = true
}

