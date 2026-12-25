variable "name_prefix" {
  description = "Prefix used for resource names, e.g. cloudlab-dev."
  type        = string
}

variable "site_bucket_arn" {
  description = "ARN of the static site bucket the deployer may write to."
  type        = string
}

variable "distribution_arn" {
  description = "ARN of the CloudFront distribution the deployer may invalidate."
  type        = string
}

# ---------------------------------------------------------------- password policy

variable "manage_password_policy" {
  description = "Manage the account-wide IAM password policy. Disable if your organisation already manages it."
  type        = bool
  default     = true
}

variable "minimum_password_length" {
  description = "Minimum IAM user password length."
  type        = number
  default     = 14
}

# ---------------------------------------------------------------- deployer role

variable "deployer_trusted_principal_arns" {
  description = "IAM principals allowed to assume the deployer role (MFA required). Empty means the account root, i.e. any IAM identity in this account that is itself allowed sts:AssumeRole on the role."
  type        = list(string)
  default     = []
}

# ---------------------------------------------------------------- GitHub OIDC

variable "enable_github_oidc" {
  description = "Create an IAM role that GitHub Actions can assume through OIDC to deploy the site."
  type        = bool
  default     = false
}

variable "create_github_oidc_provider" {
  description = "Create the token.actions.githubusercontent.com OIDC provider. Set false if it already exists in the account (only one is allowed per account)."
  type        = bool
  default     = true
}

variable "github_repository" {
  description = "GitHub repository allowed to assume the CI role, in owner/name form."
  type        = string
  default     = ""

  validation {
    condition     = var.github_repository == "" || can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "The github_repository must look like owner/name."
  }
}

variable "github_allowed_refs" {
  description = "Git refs (subject suffixes) allowed to assume the CI role."
  type        = list(string)
  default     = ["ref:refs/heads/main"]
}

# ---------------------------------------------------------------- CloudTrail

variable "cloudtrail_bucket_name" {
  description = "Globally unique name for the dedicated CloudTrail log bucket."
  type        = string
}

variable "cloudtrail_log_retention_days" {
  description = "Days to keep CloudTrail log files before they expire."
  type        = number
  default     = 365
}

variable "cloudtrail_glacier_transition_days" {
  description = "Days after which CloudTrail logs move to Glacier Flexible Retrieval. Must be less than the retention."
  type        = number
  default     = 90
}

variable "force_destroy" {
  description = "Allow terraform destroy to empty and delete the CloudTrail bucket (lab convenience; disable for real audit logs)."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to taggable resources."
  type        = map(string)
  default     = {}
}
