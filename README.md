# aws-landing-zone

Multi-account AWS landing zone in Terraform. Project 1 of the DevOps learning plan.

## Week 1: secure the account

Done when: Terraform runs from GitHub Actions with no AWS access keys stored anywhere.

### 1. In the AWS console (by hand, once)

1. Sign in as root. Turn on MFA for root (IAM › Security credentials).
2. Delete any root access keys. Root is now only for emergencies.
3. Create an IAM user for yourself (for example `bernard-admin`) with `AdministratorAccess`, console access and MFA.
4. Create one access key for that user, for your laptop only. You'll delete it in Week 2 once SSO works.
5. Billing › Billing preferences: turn on "Receive AWS Free Tier alerts" and "Receive CloudWatch billing alerts".
6. Account settings: turn on "IAM user and role access to Billing information".

### 2. On your laptop

```bash
aws configure --profile lz-admin          # the key from step 4, region eu-west-2
export AWS_PROFILE=lz-admin
aws sts get-caller-identity                # should show your IAM user, not root

cd bootstrap
cp terraform.tfvars.example terraform.tfvars   # fill in your email
terraform init
terraform plan
terraform apply
```

This is the only `terraform apply` you ever run by hand.

### 3. Move the state into S3

```bash
terraform output state_bucket
cp backend.tf.example backend.tf          # put the bucket name in it
terraform init -migrate-state             # answer "yes"
rm terraform.tfstate terraform.tfstate.backup
```

### 4. Connect GitHub

1. Push this repo to GitHub as `aws-landing-zone`.
2. Settings › Secrets and variables › Actions › Variables, add:
   - `AWS_ROLE_ARN`: from `terraform output github_actions_role_arn`
   - `OWNER`: your name
   - `BUDGET_EMAIL`: your email
3. Actions › check-oidc › Run workflow.

The run should print your account ID from `aws sts get-caller-identity` and finish with "No changes" in the plan.

### 5. Confirm the budget email

AWS Budgets sends nothing until you confirm the subscription email. Check your inbox (and spam).

## What gets created

| Resource | Why |
| --- | --- |
| S3 bucket `tfstate-<account>-eu-west-2` | Remote state for every stack, versioned, encrypted, HTTPS only, locked with `use_lockfile` |
| GitHub OIDC provider | Lets GitHub Actions sign in with short-lived tokens |
| IAM role `github-actions-landing-zone` | Only this repo's main branch, pull requests and environments can use it |
| Budget `monthly-cost-budget` | Emails at 80% of $25 and when the forecast goes over |

## Week 2: multi-account landing zone

Done when: you sign in through SSO and can only do what your role allows in each account.

Three stacks, applied in this order by `.github/workflows/terraform.yml`:

| Stack | Creates |
| --- | --- |
| `organization/` | AWS Organizations, OUs, the security, shared, dev and prod accounts, SCPs, IAM Identity Center permission sets, groups and your user |
| `security/` | Organisation CloudTrail into a bucket in the security account; GuardDuty for every account, run from the security account |
| `workloads/` | ECR repositories in the shared account; GitHub roles for every later project (CI in shared, deploy in dev and prod) |

### Before the first run
1. IAM Identity Center > Enable (London region), once, in the console.
2. Four unused emails for the new accounts. Gmail plus addressing works: `you+dev@gmail.com`.
3. Put the bucket name from `terraform output state_bucket` into each `backend.tf`.
4. GitHub repository variables:
   - `STATE_BUCKET`: the state bucket name
   - `ORGANIZATION_TFVARS`: the contents of your filled-in `organization/terraform.tfvars.example`
5. Settings > Environments > New environment `prod` > Required reviewers: you.

### Run it
Open a pull request with these folders, read the three plans posted as comments, merge,
then approve the `prod` deployment. When it's done:

```bash
aws configure sso          # start URL from IAM Identity Center > Settings
aws sts get-caller-identity --profile dev-admin
```

Then delete the Week 1 IAM user's access key and use SSO profiles from now on.

## Week 9: central networking

Done when: the dev app reaches the internet through the central egress VPC, and a flow log shows it.

The `network/` stack creates, in a new **network** account:

| Piece | What it does |
| --- | --- |
| Transit Gateway (shared to the organisation with RAM) | The hub every VPC attaches to |
| Two route tables | `spokes` (dev, prod: route to egress only) and `egress` (learns spoke routes), so spokes can't reach each other |
| Egress VPC with NAT | The one way out to the internet for every account |
| Private hosted zone | Shared internal DNS |
| Flow logs bucket in the security account | Every VPC's flow logs in one place |

Steps:
1. Add the `network` email to `ORGANIZATION_TFVARS` and merge: the organization stack creates the account.
2. The `network` stack applies next. Note the `transit_gateway_id` output.
3. In `link-shortener`, set `transit_gateway_id` in `infra/envs/dev/dev.tfvars` and apply. The VPC attaches, its own NAT gateway goes away, and it routes `0.0.0.0/0` to the Transit Gateway.
4. Put the new attachment ID into the `SPOKE_ATTACHMENTS` repository variable as JSON (`{"link-shortener-dev":"tgw-attach-..."}`) and re-run the workflow, so the hub associates it.
5. Test: `curl -s ifconfig.me` from the app (ECS Exec) shows the egress NAT's IP. Find the flow in the flow logs bucket with Athena.
6. Optional: AWS Network Firewall in the egress VPC. Around $290 a month per endpoint: build, test, destroy the same day.

Shared DNS for a spoke VPC in another account: authorise it here
(`aws route53 create-vpc-association-authorization`), then associate it from the spoke's account
(`aws route53 associate-vpc-with-hosted-zone`).

## Week 10: compliance, and Control Tower compared

Done when: Security Hub shows a score for every account, and you can explain how this landing zone
maps to Cyber Essentials and how it compares with Control Tower.

Before the first apply (once, from the management account):
```bash
aws cloudformation activate-organizations-access
```

The `compliance/` stack:

| File | Does |
| --- | --- |
| `config.tf` | Config recorder in every account (StackSet for members), one delivery bucket and an organisation aggregator in the security account |
| `security-hub.tf` | Security Hub run from the security account, auto-enabled for every account, CIS and AWS best practice standards |
| `baseline.tf` | EBS encryption by default, S3 public access block and a password policy in every account |

Then:
1. Open Security Hub in the security account, fix the top failed controls, and record your score in `docs/compliance.md`.
2. Try Control Tower in a **separate** test organisation (a new account with a new email), then fill in `docs/control-tower-comparison.md` and close that account.

Cost: Config and Security Hub bill per recorded item and per check. For a lab this is a few
pounds a month; set the budget alert from week 1 and check Cost Explorer after the first week.
