#!/usr/bin/env bash
# Sync ./site to the private S3 bucket and invalidate CloudFront.
#
# Bucket name and distribution ID are read from Terraform outputs in envs/dev
# (requires that you have already run `terraform apply` there), or can be
# supplied via SITE_BUCKET / CLOUDFRONT_DISTRIBUTION_ID (used by CI).
#
# Usage:
#   scripts/deploy_site.sh                 # uses current AWS credentials/profile
#   AWS_PROFILE=deployer scripts/deploy_site.sh
#   DRY_RUN=1 scripts/deploy_site.sh       # show what would change
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${TF_DIR:-$ROOT_DIR/envs/dev}"
SITE_DIR="${SITE_DIR:-$ROOT_DIR/site}"

command -v aws >/dev/null 2>&1 || { echo "error: aws CLI v2 is required" >&2; exit 1; }

tf_output() {
  command -v terraform >/dev/null 2>&1 || { echo "error: terraform not found and $1 not set" >&2; exit 1; }
  terraform -chdir="$TF_DIR" output -raw "$2"
}

BUCKET="${SITE_BUCKET:-$(tf_output SITE_BUCKET site_bucket_name)}"
DIST_ID="${CLOUDFRONT_DISTRIBUTION_ID:-$(tf_output CLOUDFRONT_DISTRIBUTION_ID cloudfront_distribution_id)}"

[[ -n "$BUCKET" && -n "$DIST_ID" ]] || { echo "error: could not resolve bucket or distribution id" >&2; exit 1; }

DRY=()
[[ "${DRY_RUN:-0}" == "1" ]] && DRY=(--dryrun)

echo "==> Deploying $SITE_DIR to s3://$BUCKET (distribution $DIST_ID)"

# 1) Long-cache static assets (everything except HTML).
aws s3 sync "$SITE_DIR" "s3://$BUCKET" ${DRY[@]+"${DRY[@]}"} \
  --delete \
  --exclude "*.html" \
  --cache-control "public, max-age=86400"

# 2) HTML always revalidates so new deploys show up immediately.
aws s3 sync "$SITE_DIR" "s3://$BUCKET" ${DRY[@]+"${DRY[@]}"} \
  --delete \
  --exclude "*" --include "*.html" \
  --cache-control "no-cache" \
  --content-type "text/html; charset=utf-8"

if [[ "${DRY_RUN:-0}" == "1" ]]; then
  echo "==> Dry run: skipping CloudFront invalidation"
  exit 0
fi

echo "==> Creating CloudFront invalidation"
INVALIDATION_ID="$(aws cloudfront create-invalidation \
  --distribution-id "$DIST_ID" \
  --paths "/*" \
  --query 'Invalidation.Id' --output text)"
echo "    invalidation id: $INVALIDATION_ID"

if [[ "${WAIT:-0}" == "1" ]]; then
  aws cloudfront wait invalidation-completed --distribution-id "$DIST_ID" --id "$INVALIDATION_ID"
  echo "    invalidation completed"
fi

echo "==> Done"
