# Landing zone runbook

## Add a person
1. Add an `aws_identitystore_user` and group membership in `organization/sso.tf`.
2. Open a pull request, check the plan, merge, approve the `prod` deployment.
3. They get an email from IAM Identity Center to set a password and MFA.

## Add an account
1. Add it to `local.accounts` in `organization/accounts.tf` with a new email.
2. Add SSO assignments for it in `organization/sso.tf`.
3. Merge and approve. Account creation takes a few minutes.

## Give a new repository AWS access
Add it to the `roles` map of the right module in `workloads/main.tf`
(`shared_ci` to push images, `dev_deploy` / `prod_deploy` to deploy).

## Rotate access
There are no long-lived keys for CI. For people: Identity Center sessions expire
after 4–8 hours. Delete your Week 1 IAM user's access key once SSO works.

## GuardDuty finding
1. Sign in to the security account (Admin) > GuardDuty > Findings.
2. Note the account, resource and finding type.
3. High severity: isolate the resource (stop the instance, revoke the key), then investigate CloudTrail in the `org-cloudtrail-*` bucket or CloudTrail Lake.
4. Archive the finding with a note once handled.

## Locked out of the organisation
Sign in to the management account as root (MFA). The deny-root SCP does not
apply to the management account.
