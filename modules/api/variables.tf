variable "name" {
  type = string
}

variable "allowed_origins" {
  description = "CORS origins. The ALB DNS name is not known until after the ALB exists, so the lab default is [\"*\"]. Tighten it later."
  type        = list(string)
  default     = ["*"]
}

variable "throttle_rate_limit" {
  description = "Steady-state requests per second."
  type        = number
  default     = 20
}

variable "throttle_burst_limit" {
  type    = number
  default = 40
}

variable "log_retention_days" {
  type    = number
  default = 14
}

variable "kms_key_arn" {
  description = "Optional CMK ARN to encrypt log groups."
  type        = string
  default     = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
