# AWS Cloud Infrastructure Lab

[![terraform-ci](https://github.com/useeph/aws-cloud-infra-lab/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/useeph/aws-cloud-infra-lab/actions/workflows/terraform-ci.yml)

A small, production-style AWS foundation written in Terraform: a static website
served from a **private** S3 bucket through **CloudFront** (Origin Access
Control), plus the security and cost guardrails you should have in any
personal AWS account: least-privilege IAM, a multi-region **CloudTrail**,
**CloudWatch** alarms and an **AWS Budgets** $5 budget.

> **Status:** the code passes `terraform fmt`, `terraform validate`, `tflint`
> and `checkov` (see [Validation](#validation)). It has **not** been applied
> by the author of this repo. You apply it in your own account, following the
> steps below.

**Stack:** AWS S3, CloudFront, ACM, Route 53 (optional), IAM, CloudTrail, CloudWatch, SNS, AWS Budgets, Terraform, GitHub Actions.

---

## What it builds

| Module | Resources | Why |
| --- | --- | --- |
| [`modules/static_site`](modules/static_site) | S3 bucket (Block Public Access, BucketOwnerEnforced, SSE-S3, versioning, lifecycle), bucket policy that only allows **this** CloudFront distribution via `AWS:SourceArn` and denies non-TLS, CloudFront distribution with **OAC**, `index.html` default root object, custom 404 page, HTTP->HTTPS redirect, HTTP/2+3, response headers policy (HSTS, CSP, X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy). Optional ACM certificate in **us-east-1** + Route 53 DNS validation + alias records. | Secure static hosting where the bucket is never public. |
| [`modules/security_baseline`](modules/security_baseline) | Least-privilege **deployer policy** (`s3:ListBucket/GetObject/PutObject/DeleteObject` on one bucket, `cloudfront:CreateInvalidation/GetInvalidation/ListInvalidations` on one distribution), **MFA-required deployer role**, optional **GitHub Actions OIDC** provider + role restricted to one repo/branch, **account password policy**, **multi-region CloudTrail** (global events, log file validation) to a dedicated private, encrypted, versioned bucket with lifecycle (Glacier after 90 days, expire after 365). | Identity hygiene and an audit trail. |
| [`modules/monitoring`](modules/monitoring) (us-east-1) | SNS topic + email subscription, CloudWatch alarms on **`AWS/Billing EstimatedCharges`**, CloudFront **`4xxErrorRate`** and **`5xxErrorRate`**, **AWS Budgets** monthly cost budget ($5) with email + SNS notifications at **80% and 100% actual** and **100% forecasted**. | Find out about spend and errors before they hurt. |
| [`envs/dev`](envs/dev) | Root module wiring the three modules together, two AWS providers (primary region + `us_east_1` alias), default tags. | One `terraform apply`. |
| [`site/`](site) | `index.html`, `404.html`, `css/styles.css`. | Something to serve. |
| [`scripts/deploy_site.sh`](scripts/deploy_site.sh) | `aws s3 sync` (long cache for assets, `no-cache` for HTML) + CloudFront invalidation, reading bucket and distribution ID from Terraform outputs. | Repeatable deploys. |
| [`.github/workflows`](.github/workflows) | `terraform-ci.yml`: fmt check, validate, tflint, shellcheck, checkov on PRs and `main`. `deploy-site.yml`: manual deploy through OIDC. | CI without AWS credentials; CD without long-lived keys. |

## Architecture

```mermaid
flowchart LR
    user([Visitor]) -->|HTTPS| cf[CloudFront distribution<br/>OAC + security headers]
    r53[(Route 53<br/>optional)] -. alias .-> cf
    acm[ACM cert us-east-1<br/>optional] -. TLS .-> cf
    cf -->|SigV4 GetObject<br/>only this distribution| s3[(S3 site bucket<br/>private, SSE, versioned)]

    dev[Developer<br/>deploy_site.sh] -->|assume role + MFA| role[IAM deployer role]
    gha[GitHub Actions] -->|OIDC| ghrole[IAM GitHub deployer role]
    role --> pol{{Least-privilege policy<br/>s3 sync + invalidation}}
    ghrole --> pol
    pol --> s3
    pol --> cf

    subgraph audit[Audit]
      trail[CloudTrail<br/>multi-region] --> tb[(S3 trail bucket<br/>encrypted, lifecycle)]
    end

    subgraph mon[Monitoring - us-east-1]
      bill[Alarm: EstimatedCharges > $5] --> sns[SNS topic]
      e4[Alarm: 4xxErrorRate] --> sns
      e5[Alarm: 5xxErrorRate] --> sns
      bud[Budget $5/month<br/>80% / 100%] --> sns
      sns --> mail([Email])
    end
    cf -. metrics .-> e4
    cf -. metrics .-> e5
```

A hand-drawn SVG version is in [`docs/architecture.svg`](docs/architecture.svg):

![Architecture](docs/architecture.svg)

### Design notes

- **OAC, not OAI and not a public website endpoint.** The bucket has all four Block Public Access settings on and ACLs disabled. The bucket policy allows `s3:GetObject` only to `cloudfront.amazonaws.com` **with** `AWS:SourceArn` equal to this distribution's ARN.
- **403 -> 404.** CloudFront has no `s3:ListBucket`, so S3 returns 403 for missing keys. Both 403 and 404 are mapped to `/404.html` with a 404 status.
- **us-east-1 where it must be.** ACM certificates for CloudFront, the billing metric and CloudFront metrics only exist in us-east-1, so the root module passes an `aws.us_east_1` provider alias to `static_site` (for ACM) and to `monitoring` (for alarms, SNS, budget).
- **Works without a domain.** `domain_name = ""` (default) uses the `*.cloudfront.net` certificate. Set `domain_name` + `hosted_zone_name` to switch to ACM + Route 53.
- **Unique names without randomness.** Bucket names are `<project>-<env>-site-<account-id>` and `<project>-<env>-cloudtrail-<account-id>`.
- **Accepted checkov findings** (WAF, KMS CMKs, access logging, replication, ...) are listed with reasons in [`.checkov.yaml`](.checkov.yaml). They are cost trade-offs for a lab, not oversights.

## Repository layout

```
.
├── envs/dev/                 # root module: providers, wiring, variables, outputs
│   ├── terraform.tfvars.example
│   └── backend.tf.example    # optional S3 remote state
├── modules/
│   ├── static_site/          # S3 + CloudFront + OAC + headers + optional ACM/Route 53
│   ├── security_baseline/    # IAM deployer/OIDC roles, password policy, CloudTrail
│   └── monitoring/           # SNS, CloudWatch alarms, AWS Budgets
├── site/                     # static website
├── scripts/deploy_site.sh    # s3 sync + invalidation
├── docs/
│   ├── manual-security-steps.md
│   └── architecture.svg
└── .github/workflows/        # terraform-ci.yml, deploy-site.yml
```

## Prerequisites

- An AWS account you control, with the **manual security steps done first**: [`docs/manual-security-steps.md`](docs/manual-security-steps.md) (root MFA, no root access keys, admin user with MFA, billing alerts enabled, a $5 budget).
- [Terraform](https://developer.hashicorp.com/terraform/install) **>= 1.6** (validated with 1.17.3) and AWS provider **~> 6.0** (lock file pins 6.75.0).
- [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), configured with your **admin profile** (not root), e.g. `aws configure sso --profile lab-admin`.
- Bash (Linux/macOS, WSL or Git Bash on Windows) for `scripts/deploy_site.sh`.
- Optional: a Route 53 public hosted zone if you want a custom domain.
- Optional: [tflint](https://github.com/terraform-linters/tflint) and [checkov](https://www.checkov.io/) to run the same checks as CI.

## Deploy, step by step

### 0. Manual console steps (once per account)

Do everything in [`docs/manual-security-steps.md`](docs/manual-security-steps.md). In short:

1. Enable MFA on the root user and delete any root access keys.
2. Create an IAM Identity Center user (or IAM user) with AdministratorAccess **and MFA**; use it from now on.
3. Activate IAM access to billing, then tick **Receive CloudWatch billing alerts** in Billing preferences.
4. Create a $5 monthly cost budget by hand before you build anything.

### 1. Clone and configure

```bash
git clone https://github.com/useeph/aws-cloud-infra-lab.git
cd aws-cloud-infra-lab/envs/dev
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars: at minimum set alert_email
export AWS_PROFILE=lab-admin          # your admin profile, never root
aws sts get-caller-identity           # confirm you are NOT arn:aws:iam::<id>:root
```

If you have not enabled billing alerts yet, set `enable_billing_alarm = false` for now.

### 2. Init, plan, apply

```bash
terraform init
terraform fmt -check -recursive ../..
terraform validate
terraform plan -out tfplan
# read the plan carefully before applying; names are prefixed cloudlab-dev-
terraform apply tfplan
```

CloudFront distributions take several minutes to deploy. Note the outputs:

```bash
terraform output
```

### 3. Confirm the SNS email subscription

AWS sends a "Subscription Confirmation" email to `alert_email`. Click the link,
otherwise alarm emails are silently dropped. (AWS Budgets emails go directly to
the address and do not need this.)

### 4. Deploy the website

```bash
cd ../..
./scripts/deploy_site.sh            # DRY_RUN=1 to preview, WAIT=1 to wait for invalidation
```

Open the `site_url` output. Check:

```bash
SITE=$(terraform -chdir=envs/dev output -raw site_url)
curl -sI "$SITE" | grep -iE 'HTTP/|strict-transport|content-security|x-frame|x-content-type'
curl -s -o /dev/null -w '%{http_code}\n' "$SITE/does-not-exist"            # expect 404
BUCKET=$(terraform -chdir=envs/dev output -raw site_bucket_name)
curl -s -o /dev/null -w '%{http_code}\n' "https://$BUCKET.s3.amazonaws.com/index.html"   # expect 403 (private)
```

### 5. (Optional) Deploy as the least-privilege role instead of admin

The `deployer_role_arn` output is a role that can only sync this bucket and
invalidate this distribution, and requires MFA. Add a profile to `~/.aws/config`:

```ini
[profile lab-deployer]
role_arn       = <deployer_role_arn output>
source_profile = lab-admin          # for an IAM user source; MFA is required
mfa_serial     = arn:aws:iam::<account-id>:mfa/<your-mfa-device>
region         = us-east-1
```

Then `AWS_PROFILE=lab-deployer ./scripts/deploy_site.sh`. The role trusts the
account root, so the calling identity also needs `sts:AssumeRole` on it (an admin
has that). To restrict it to specific users, set `deployer_trusted_principal_arns`.
Note: IAM Identity Center sessions do not carry `aws:MultiFactorAuthPresent`; with
SSO, either keep deploying as the SSO admin or use the GitHub OIDC path.

### 6. (Optional) Custom domain

In `terraform.tfvars`:

```hcl
domain_name      = "www.example.com"
hosted_zone_name = "example.com"     # must already exist in Route 53 in this account
```

`terraform apply` requests an ACM certificate in us-east-1, creates the DNS
validation records, waits for issuance, attaches the cert (TLSv1.2_2021 minimum)
and creates A/AAAA alias records.

### 7. (Optional) CI deploys with GitHub OIDC

1. In `terraform.tfvars`:
   ```hcl
   enable_github_oidc          = true
   create_github_oidc_provider = true        # false if token.actions.githubusercontent.com already exists in IAM
   github_repository           = "<your-user>/aws-cloud-infra-lab"
   ```
2. `terraform apply`, then copy the `github_deployer_role_arn` output.
3. GitHub repo > Settings > Secrets and variables > Actions:
   - Secret `AWS_DEPLOY_ROLE_ARN` = `github_deployer_role_arn`
   - Variable `SITE_BUCKET` = `site_bucket_name`
   - Variable `CLOUDFRONT_DISTRIBUTION_ID` = `cloudfront_distribution_id`
   - (optional) Variable `AWS_REGION` if you changed `aws_region`
4. Actions > **deploy-site** > Run workflow (on `main`). The role's trust policy only accepts tokens whose `sub` is `repo:<your-user>/aws-cloud-infra-lab:ref:refs/heads/main`.

## Inputs (envs/dev)

| Variable | Default | Description |
| --- | --- | --- |
| `project_name` | `cloudlab` | Name prefix (3-20 chars, lowercase). |
| `environment` | `dev` | Environment suffix. |
| `aws_region` | `us-east-1` | Region for buckets and CloudTrail. |
| `domain_name` / `hosted_zone_name` | `""` | Optional custom domain. |
| `price_class` | `PriceClass_100` | Cheapest CloudFront edge set. |
| `alert_email` | `""` | Alarm + budget email. Empty disables email/budget notifications. |
| `monthly_budget_usd` | `5` | AWS Budgets limit. |
| `billing_alarm_threshold_usd` | `5` | EstimatedCharges alarm threshold. |
| `enable_billing_alarm` | `true` | Needs billing alerts enabled in the console. |
| `manage_password_policy` | `true` | Manage the account password policy. |
| `deployer_trusted_principal_arns` | `[]` | Who may assume the deployer role (default: account root). |
| `enable_github_oidc` / `create_github_oidc_provider` / `github_repository` | `false` / `true` / `""` | GitHub OIDC deploy role. |
| `cloudtrail_log_retention_days` | `365` | CloudTrail log expiry. |

## Cost and free-tier notes

This repo does not claim any measured cost; check the
[AWS Pricing Calculator](https://calculator.aws/) and your own Cost Explorer.
What the design does to stay cheap:

- **No always-on compute**, no NAT gateways, no load balancers, no KMS customer keys, no WAF.
- **CloudFront** has an always-free monthly allowance (data transfer out and requests) that a personal site is very unlikely to exceed; `PriceClass_100` limits edges to the cheapest regions.
- **S3** stores a few KB of site files plus CloudTrail logs; lifecycle rules expire old versions and move/expire logs.
- **CloudTrail**: the first trail's copy of management events is free; you pay only S3 storage for the logs. No data events, no CloudTrail Lake, no CloudWatch Logs integration.
- **CloudWatch**: three standard alarms, within the free alarm allowance for most accounts.
- **SNS email** and **AWS Budgets** (cost budget with notifications, no budget actions) are free or near-free at this volume.
- **Route 53** (only if you use a custom domain) charges per hosted zone per month and per million queries. Domain registration is extra.
- AWS free-tier terms changed for accounts created after July 2025 (credit-based free plan). Check what applies to your account in the Billing console.

The $5 budget and the billing alarm are there so you find out quickly if any of these assumptions are wrong.

## Teardown

```bash
cd envs/dev
terraform destroy
```

- Both buckets have `force_destroy = true`, so Terraform empties them (including old versions) first. For real audit logs set `force_destroy = false` in `security_baseline`.
- The SNS subscription, budget, alarms, roles and password policy are removed. Destroying `aws_iam_account_password_policy` resets the account to AWS's default policy.
- Delete the manual budget from step 0 yourself if you no longer want it. Root MFA and your admin user should stay.
- If you used remote state, delete the state bucket last.
- Check **Billing > Bills** the next day to confirm nothing is still accruing.

## Validation

Run locally (no AWS credentials needed):

```bash
terraform fmt -check -recursive
terraform -chdir=envs/dev init -backend=false
terraform -chdir=envs/dev validate
tflint --init && tflint --recursive --config "$PWD/.tflint.hcl"
checkov -d . --config-file .checkov.yaml
shellcheck scripts/deploy_site.sh
```

Results when this repo was built (Terraform 1.17.3, AWS provider 6.75.0, tflint 0.66.0 with the aws ruleset 0.50.0, checkov 3.4.17):

- `terraform fmt -check -recursive`: no changes
- `terraform validate`: `Success! The configuration is valid.`
- `tflint --recursive`: no issues
- `checkov`: 129 passed, 0 failed (13 checks skipped with reasons in `.checkov.yaml`, 1 inline skip on the SNS topic)
- `shellcheck`: no issues

`terraform plan` / `apply` were **not** run: they require AWS credentials and create real resources.

## Screenshots checklist

None of these are included yet; capture them after you apply, and redact your account ID.

- [ ] `terraform apply` summary (`Apply complete! Resources: N added`) and `terraform output`
- [ ] The site loading at the CloudFront URL (or your custom domain) with the padlock
- [ ] The custom 404 page at `/does-not-exist`
- [ ] Direct S3 object URL returning **AccessDenied** (proves the bucket is private)
- [ ] Browser dev tools / `curl -I` showing HSTS, CSP, X-Frame-Options headers
- [ ] S3 console: site bucket **Permissions** tab (Block Public Access all on, bucket policy with `AWS:SourceArn`)
- [ ] CloudFront console: distribution **Origins** tab showing the OAC
- [ ] IAM: deployer policy JSON and the role trust policy (MFA condition / OIDC `sub` condition)
- [ ] IAM: account password policy
- [ ] IAM dashboard: root MFA enabled, no root access keys
- [ ] CloudTrail: trail details (multi-region, log file validation) and some events in Event history
- [ ] CloudWatch: the three alarms (OK / INSUFFICIENT_DATA is normal at first)
- [ ] SNS: confirmed email subscription
- [ ] AWS Budgets: the $5 budget with its alert thresholds
- [ ] GitHub Actions: green `terraform-ci` run (and `deploy-site` if you set up OIDC)

## What I learned

_To be filled in honestly after working through the lab. Suggested topics:_

- [ ] Why OAC replaced OAI, and how `AWS:SourceArn` scopes the bucket policy
- [ ] Why ACM certs for CloudFront and the billing metric must be in us-east-1 (provider aliases)
- [ ] S3 403 vs 404 behaviour without `s3:ListBucket`
- [ ] Designing a least-privilege IAM policy and testing it (e.g. IAM Policy Simulator)
- [ ] How GitHub OIDC federation works (`aud`, `sub` claims) vs long-lived access keys
- [ ] CloudTrail bucket policy requirements and log file validation
- [ ] CloudWatch alarm periods, `treat_missing_data`, and why billing data is 6-hourly
- [ ] AWS Budgets vs billing alarms: forecasted vs actual
- [ ] Terraform module design: inputs/outputs, `configuration_aliases`, count/for_each gating
- [ ] What checkov flagged, and which findings I accepted and why
- [ ] Anything that broke during apply and how I fixed it

## License

MIT, see [LICENSE](LICENSE).
