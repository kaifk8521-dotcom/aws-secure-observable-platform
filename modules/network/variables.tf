variable "name" {
  description = "Name prefix for all resources."
  type        = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability zones to use (2 recommended)."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "One CIDR per AZ, same order as azs."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "One CIDR per AZ, same order as azs."
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "true = one shared NAT (cheap, lab). false = one NAT per AZ (production-style HA)."
  type        = bool
  default     = true
}

variable "enable_flow_logs" {
  type    = bool
  default = true
}

variable "log_retention_days" {
  type    = number
  default = 14
}

variable "kms_key_arn" {
  description = "Optional CMK ARN to encrypt the flow log group."
  type        = string
  default     = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
