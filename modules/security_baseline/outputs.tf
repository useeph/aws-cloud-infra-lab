output "deployer_policy_arn" {
  description = "ARN of the least-privilege site deployer policy."
  value       = aws_iam_policy.deployer.arn
}

output "deployer_role_arn" {
  description = "ARN of the MFA-protected deployer role for humans."
  value       = aws_iam_role.deployer.arn
}

output "github_deployer_role_arn" {
  description = "ARN of the GitHub Actions OIDC role (null when disabled). Store it as the AWS_DEPLOY_ROLE_ARN repository secret."
  value       = local.create_github_role ? aws_iam_role.github_deployer[0].arn : null
}

output "cloudtrail_arn" {
  description = "ARN of the multi-region CloudTrail trail."
  value       = aws_cloudtrail.this.arn
}

output "cloudtrail_bucket_name" {
  description = "Name of the CloudTrail log bucket."
  value       = aws_s3_bucket.cloudtrail.bucket
}
