# Manual AWS account security steps (do these BEFORE `terraform apply`)

Terraform in this repo assumes you are working in an account that is already
locked down. These steps have to be done by hand in the AWS console, because
they involve the root user, billing settings or MFA devices that Terraform
cannot (or should not) touch.

Work through them in order. Tick each box as you go.

---

## 1. Secure the root user

- [ ] Sign in as the **root user** (the email address you used to create the account).
- [ ] Top-right account menu > **Security credentials**.
- [ ] Under **Multi-factor authentication (MFA)** choose **Assign MFA device**.
  - Prefer a **passkey / security key** (FIDO2). An authenticator app (TOTP) is the minimum.
  - Register a second MFA device as a backup if you can (AWS allows up to 8).
- [ ] Under **Access keys**: if any root access keys exist, **Deactivate** them, then **Delete** them.
  Root should never have access keys. If something was using them, replace it with an IAM role.
- [ ] Make sure the root email inbox itself has strong 2FA, since it can reset the root password.
- [ ] Sign out of root. From now on you only use root for the handful of tasks that need it
  (e.g. closing the account, changing the support plan).

## 2. Create a day-to-day admin identity with MFA

Pick **one** of the options below.

### Option A (recommended): IAM Identity Center user

1. Console > **IAM Identity Center** > **Enable** (choose the region you will use, e.g. us-east-1).
2. **Users** > **Add user**: your name and email. Accept the invitation email and set a password.
3. **Permission sets** > **Create permission set** > predefined **AdministratorAccess**
   (session duration 1-4 hours is reasonable).
4. **AWS accounts** > select your account > **Assign users or groups** > your user + the permission set.
5. **Settings** > **Authentication** > MFA: set to *Every time they sign in* and require a registered device.
6. Sign in via the **AWS access portal URL** shown on the Identity Center dashboard and register MFA.
7. For the CLI: `aws configure sso` (profile name e.g. `lab-admin`), then `aws sso login --profile lab-admin`.

### Option B: IAM user (simpler, but uses long-lived credentials)

1. Console > **IAM** > **Users** > **Create user** (e.g. `lab-admin`), enable console access.
2. Attach the AWS managed policy **AdministratorAccess** (or put the user in an `Admins` group that has it).
3. Sign in as that user and assign an **MFA device** under *Security credentials*.
4. Only create an access key if you need the CLI, store it in `aws configure --profile lab-admin`,
   and rotate/delete it when the lab is finished.

## 3. Turn on billing visibility

- [ ] As root (once): Account menu > **Account** > **IAM user and role access to Billing information** >
  **Edit** > tick **Activate IAM Access**. Without this your admin user/role cannot see billing pages.
- [ ] **Billing and Cost Management** > **Billing preferences** > **Alert preferences** >
  tick **Receive CloudWatch billing alerts** and save.
  - This is what makes the `AWS/Billing` `EstimatedCharges` metric exist. Terraform's billing alarm
    (`enable_billing_alarm = true`) stays in `INSUFFICIENT_DATA` until this is on.
  - It can take a few hours for the first datapoint to appear, and the metric only exists in **us-east-1**.
  - This setting cannot be turned off again once enabled (that is fine).
- [ ] Optionally also tick **Receive Free Tier usage alerts** and enter your email.

## 4. Create a $5 budget before building anything

The Terraform `monitoring` module creates a $5 budget too, but set one manually first so you
are protected even if something goes wrong before your first apply.

- [ ] **Billing and Cost Management** > **Budgets** > **Create budget**.
- [ ] Use the template **Monthly cost budget** (or *Zero spend budget* if you want to be alerted on any charge).
- [ ] Budget amount: **$5.00**. Email recipients: your address.
- [ ] Create it. AWS will alert at 85% and 100% actual and 100% forecasted with the template.

After Terraform creates its own `cloudlab-dev-monthly-cost` budget you can delete the manual one,
or keep both (the first two budgets in an account are free).

## 5. Optional but recommended

- [ ] **IAM** > **Account settings**: make sure **STS regional endpoints** are active for the regions you use.
- [ ] Enable **IAM Access Analyzer** (account analyzer, free) to spot resources shared outside the account.
- [ ] Set **alternate contacts** (Account > Alternate contacts) for billing and security so AWS can reach you.
- [ ] If you created a GitHub OIDC role, review its trust policy in IAM after apply: the `sub` condition must
  name **only your repository** and branch.

## 6. Verify

- [ ] IAM dashboard shows *Root user has MFA* with a green check and no root access keys.
- [ ] You can sign in as your admin identity with MFA.
- [ ] `aws sts get-caller-identity --profile lab-admin` returns your admin identity, **not** `:root`.
- [ ] Budgets page shows your $5 budget.
