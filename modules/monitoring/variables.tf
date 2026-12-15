variable "name" {
  type = string
}

variable "alb_arn_suffix" {
  type = string
}

variable "target_group_arn_suffix" {
  type = string
}

variable "asg_name" {
  type = string
}

variable "lambda_function_name" {
  type = string
}

variable "app_log_group_name" {
  description = "Log group that receives the Apache logs from the instances."
  type        = string
}

variable "alert_email" {
  description = "Email subscribed to the SNS alerts topic. Empty = no subscription."
  type        = string
  default     = ""
}

variable "kms_key_arn" {
  description = "Optional CMK ARN used to encrypt the SNS topic (key policy must allow cloudwatch.amazonaws.com)."
  type        = string
  default     = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
