variable "project_name" {
  description = "Short project name used in resource names (lowercase letters, numbers, hyphens)."
  type        = string
  default     = "cloudlab"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "The project_name must be 3-20 characters of lowercase letters, numbers and hyphens."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "Primary AWS region for buckets and CloudTrail."
  type        = string
  default     = "us-east-1"
}

# ---------------------------------------------------------------- site

variable "domain_name" {
  description = "Optional custom domain for the site (e.g. www.example.com). Leave empty to use the CloudFront default domain and certificate."
  type        = string
  default     = ""
}

variable "hosted_zone_name" {
  description = "Route53 public hosted zone for domain_name (e.g. example.com). Only used when domain_name is set."
  type        = string
  default     = ""
}

variable "price_class" {
  description = "CloudFront price class."
  type        = string
  default     = "PriceClass_100"
}

# ---------------------------------------------------------------- alerts / cost

variable "alert_email" {
  description = "Email that receives CloudWatch alarm and AWS Budgets notifications."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly AWS Budgets cost limit in USD."
  type        = number
  default     = 5
}

variable "billing_alarm_threshold_usd" {
  description = "EstimatedCharges alarm threshold in USD."
  type        = number
  default     = 5
}

variable "enable_billing_alarm" {
  description = "Create the billing alarm (requires billing alerts to be enabled in the console first)."
  type        = bool
  default     = true
}

# ---------------------------------------------------------------- IAM / CI

variable "manage_password_policy" {
  description = "Manage the account IAM password policy."
  type        = bool
  default     = true
}

variable "deployer_trusted_principal_arns" {
  description = "IAM principals allowed to assume the MFA-protected deployer role. Empty = this account's root (delegates to IAM policies)."
  type        = list(string)
  default     = []
}

variable "enable_github_oidc" {
  description = "Create a GitHub Actions OIDC deploy role."
  type        = bool
  default     = false
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub OIDC identity provider (set false if it already exists in this account)."
  type        = bool
  default     = true
}

variable "github_repository" {
  description = "GitHub repository (owner/name) allowed to assume the OIDC deploy role."
  type        = string
  default     = ""
}

variable "cloudtrail_log_retention_days" {
  description = "Days to keep CloudTrail logs."
  type        = number
  default     = 365
}
