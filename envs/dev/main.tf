data "aws_caller_identity" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  account_id  = data.aws_caller_identity.current.account_id

  # Account ID suffix keeps the S3 names globally unique without random IDs.
  site_bucket_name       = "${local.name_prefix}-site-${local.account_id}"
  cloudtrail_bucket_name = "${local.name_prefix}-cloudtrail-${local.account_id}"
}

module "static_site" {
  source = "../../modules/static_site"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name_prefix      = local.name_prefix
  bucket_name      = local.site_bucket_name
  domain_name      = var.domain_name
  hosted_zone_name = var.hosted_zone_name
  price_class      = var.price_class
}

module "security_baseline" {
  source = "../../modules/security_baseline"

  name_prefix      = local.name_prefix
  site_bucket_arn  = module.static_site.bucket_arn
  distribution_arn = module.static_site.distribution_arn

  manage_password_policy          = var.manage_password_policy
  deployer_trusted_principal_arns = var.deployer_trusted_principal_arns

  enable_github_oidc          = var.enable_github_oidc
  create_github_oidc_provider = var.create_github_oidc_provider
  github_repository           = var.github_repository

  cloudtrail_bucket_name        = local.cloudtrail_bucket_name
  cloudtrail_log_retention_days = var.cloudtrail_log_retention_days
}

module "monitoring" {
  source = "../../modules/monitoring"

  # Billing + CloudFront metrics only exist in us-east-1.
  providers = {
    aws = aws.us_east_1
  }

  name_prefix                 = local.name_prefix
  alert_email                 = var.alert_email
  distribution_id             = module.static_site.distribution_id
  enable_billing_alarm        = var.enable_billing_alarm
  billing_alarm_threshold_usd = var.billing_alarm_threshold_usd
  monthly_budget_usd          = var.monthly_budget_usd
}
