# NOTE: instantiate this module with a us-east-1 provider. The AWS/Billing
# EstimatedCharges metric and all CloudFront metrics are only published in
# us-east-1, and an alarm can only notify an SNS topic in its own region.

variable "name_prefix" {
  description = "Prefix used for resource names, e.g. cloudlab-dev."
  type        = string
}

variable "alert_email" {
  description = "Email address for SNS alarm notifications and budget alerts. Empty disables the email subscription and budget notifications."
  type        = string
  default     = ""
}

variable "distribution_id" {
  description = "CloudFront distribution ID to alarm on."
  type        = string
}

variable "enable_billing_alarm" {
  description = "Create the EstimatedCharges alarm. Requires 'Receive CloudWatch billing alerts' to be enabled in Billing preferences (see docs/manual-security-steps.md)."
  type        = bool
  default     = true
}

variable "billing_alarm_threshold_usd" {
  description = "Alarm when month-to-date estimated charges exceed this many USD."
  type        = number
  default     = 5
}

variable "cloudfront_4xx_threshold_percent" {
  description = "Alarm when the CloudFront 4xx error rate (percent of requests) exceeds this value."
  type        = number
  default     = 10
}

variable "cloudfront_5xx_threshold_percent" {
  description = "Alarm when the CloudFront 5xx error rate (percent of requests) exceeds this value."
  type        = number
  default     = 1
}

variable "enable_budget" {
  description = "Create the monthly AWS Budgets cost budget."
  type        = bool
  default     = true
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget limit in USD."
  type        = number
  default     = 5
}

variable "tags" {
  description = "Tags applied to taggable resources."
  type        = map(string)
  default     = {}
}
