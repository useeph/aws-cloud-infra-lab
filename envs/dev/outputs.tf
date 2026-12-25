output "site_url" {
  description = "Public URL of the static site."
  value       = module.static_site.site_url
}

output "site_bucket_name" {
  description = "Private S3 bucket holding the site files (used by scripts/deploy_site.sh)."
  value       = module.static_site.bucket_name
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (used by scripts/deploy_site.sh for invalidations)."
  value       = module.static_site.distribution_id
}

output "cloudfront_domain_name" {
  description = "The *.cloudfront.net hostname."
  value       = module.static_site.distribution_domain_name
}

output "deployer_role_arn" {
  description = "MFA-protected role for manual deploys."
  value       = module.security_baseline.deployer_role_arn
}

output "github_deployer_role_arn" {
  description = "OIDC role for GitHub Actions deploys (null unless enable_github_oidc = true)."
  value       = module.security_baseline.github_deployer_role_arn
}

output "cloudtrail_bucket_name" {
  description = "Bucket receiving CloudTrail logs."
  value       = module.security_baseline.cloudtrail_bucket_name
}

output "alerts_sns_topic_arn" {
  description = "SNS topic for alarms and budget notifications."
  value       = module.monitoring.sns_topic_arn
}

output "alarm_names" {
  description = "CloudWatch alarms created."
  value       = module.monitoring.alarm_names
}
