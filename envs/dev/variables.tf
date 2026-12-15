variable "region" {
  type    = string
  default = "ca-central-1"
}

variable "project" {
  type    = string
  default = "secure-obs"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "alert_email" {
  description = "Email for CloudWatch alarm notifications (confirm the SNS subscription email)."
  type        = string
  default     = ""
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "single_nat_gateway" {
  description = "true = cheap single NAT for the lab, false = one NAT per AZ."
  type        = bool
  default     = true
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "asg_min_size" {
  type    = number
  default = 2
}

variable "asg_desired_capacity" {
  type    = number
  default = 2
}

variable "asg_max_size" {
  type    = number
  default = 4
}

variable "allowed_origins" {
  type    = list(string)
  default = ["*"]
}

variable "enable_guardduty" {
  description = "Set false if GuardDuty is already enabled in this region."
  type        = bool
  default     = true
}

variable "enable_securityhub" {
  description = "Set false if Security Hub is already enabled in this region."
  type        = bool
  default     = true
}
