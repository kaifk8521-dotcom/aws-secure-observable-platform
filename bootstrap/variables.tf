variable "region" {
  description = "AWS region for the state bucket and roles."
  type        = string
  default     = "ca-central-1"
}

variable "state_bucket_name" {
  description = "Globally unique S3 bucket name for Terraform state, e.g. kaif-tfstate-123456789012."
  type        = string
}

variable "github_repo" {
  description = "GitHub repository in owner/name form, e.g. kaifk8521-dotcom/aws-secure-observable-platform."
  type        = string
}

variable "create_github_oidc_provider" {
  description = "Set to false if your AWS account already has the GitHub OIDC provider."
  type        = bool
  default     = true
}

variable "budget_email" {
  description = "Email for the monthly budget alert. Leave empty to skip creating a budget."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly cost limit in USD. You get an email at 80% of this."
  type        = number
  default     = 25
}

variable "github_sub_prefix" {
  description = "Prefix of the GitHub OIDC subject claim. Leave empty for the classic repo:owner/name format."
  type        = string
  default     = ""
}
