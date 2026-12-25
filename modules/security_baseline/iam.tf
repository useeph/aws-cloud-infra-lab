data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  deployer_principals = length(var.deployer_trusted_principal_arns) > 0 ? var.deployer_trusted_principal_arns : [
    "arn:${local.partition}:iam::${local.account_id}:root"
  ]
}

# ------------------------------------------------------------------ password policy

resource "aws_iam_account_password_policy" "this" {
  count = var.manage_password_policy ? 1 : 0

  minimum_password_length        = var.minimum_password_length
  require_lowercase_characters   = true
  require_uppercase_characters   = true
  require_numbers                = true
  require_symbols                = true
  allow_users_to_change_password = true
  password_reuse_prevention      = 24
  max_password_age               = 90
}

# ------------------------------------------------------------------ deployer policy
# Least privilege: list/read/write/delete objects in ONE bucket, and create /
# read invalidations on ONE distribution. Nothing else.

data "aws_iam_policy_document" "deployer" {
  statement {
    sid       = "ListSiteBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [var.site_bucket_arn]
  }

  statement {
    sid       = "WriteSiteObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${var.site_bucket_arn}/*"]
  }

  statement {
    sid       = "InvalidateDistribution"
    effect    = "Allow"
    actions   = ["cloudfront:CreateInvalidation", "cloudfront:GetInvalidation", "cloudfront:ListInvalidations"]
    resources = [var.distribution_arn]
  }
}

resource "aws_iam_policy" "deployer" {
  name        = "${var.name_prefix}-site-deployer"
  description = "Least-privilege policy to sync the static site and invalidate its CloudFront cache."
  policy      = data.aws_iam_policy_document.deployer.json
  tags        = var.tags
}

# ------------------------------------------------------------------ human deployer role

data "aws_iam_policy_document" "deployer_trust" {
  statement {
    sid     = "AllowAssumeWithMFA"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = local.deployer_principals
    }

    condition {
      test     = "Bool"
      variable = "aws:MultiFactorAuthPresent"
      values   = ["true"]
    }
  }
}

resource "aws_iam_role" "deployer" {
  name                 = "${var.name_prefix}-site-deployer"
  description          = "Assumed (with MFA) to deploy the static site."
  assume_role_policy   = data.aws_iam_policy_document.deployer_trust.json
  max_session_duration = 3600
  tags                 = var.tags
}

resource "aws_iam_role_policy_attachment" "deployer" {
  role       = aws_iam_role.deployer.name
  policy_arn = aws_iam_policy.deployer.arn
}

# ------------------------------------------------------------------ GitHub Actions OIDC

locals {
  github_oidc_url     = "https://token.actions.githubusercontent.com"
  create_github_role  = var.enable_github_oidc && var.github_repository != ""
  github_provider_arn = "arn:${local.partition}:iam::${local.account_id}:oidc-provider/token.actions.githubusercontent.com"
}

resource "aws_iam_openid_connect_provider" "github" {
  count = local.create_github_role && var.create_github_oidc_provider ? 1 : 0

  url            = local.github_oidc_url
  client_id_list = ["sts.amazonaws.com"]
  # AWS no longer uses the thumbprint for GitHub's IdP (it trusts the CA
  # chain), but the API still requires a value; this is GitHub's published one.
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
  tags            = var.tags
}

data "aws_iam_policy_document" "github_trust" {
  count = local.create_github_role ? 1 : 0

  statement {
    sid     = "GitHubActionsOIDC"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.create_github_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : local.github_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [for ref in var.github_allowed_refs : "repo:${var.github_repository}:${ref}"]
    }
  }
}

resource "aws_iam_role" "github_deployer" {
  count = local.create_github_role ? 1 : 0

  name                 = "${var.name_prefix}-github-deployer"
  description          = "Assumed by GitHub Actions (${var.github_repository}) via OIDC to deploy the static site."
  assume_role_policy   = data.aws_iam_policy_document.github_trust[0].json
  max_session_duration = 3600
  tags                 = var.tags
}

resource "aws_iam_role_policy_attachment" "github_deployer" {
  count = local.create_github_role ? 1 : 0

  role       = aws_iam_role.github_deployer[0].name
  policy_arn = aws_iam_policy.deployer.arn
}
