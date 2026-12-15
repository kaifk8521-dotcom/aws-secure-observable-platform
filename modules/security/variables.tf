variable "name" {
  type = string
}

variable "enable_guardduty" {
  type    = bool
  default = true
}

variable "enable_securityhub" {
  type    = bool
  default = true
}

variable "tags" {
  type    = map(string)
  default = {}
}
