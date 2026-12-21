# Compliance mapping

How this landing zone's controls line up with **Cyber Essentials** (the UK government-backed
baseline most small UK clients are asked for) and the **CIS AWS Foundations Benchmark**.
Fill in the evidence column from your own Security Hub and Config results.

> Cyber Essentials certifies an organisation, not a cloud account. This shows how the AWS
> side supports a client's certification; their laptops, phones and offices are out of scope here.

## Cyber Essentials

| Control area | What it asks | What this landing zone does | Where | Evidence |
| --- | --- | --- | --- | --- |
| Firewalls | Only needed services reachable from the internet | Security groups default-deny; apps behind a load balancer in private subnets; central egress VPC; SSH not exposed | `link-shortener/infra/modules`, `network/` | Security Hub EC2.19, EC2.2 |
| Secure configuration | Remove defaults, harden settings | EBS encryption by default, S3 public access block, password policy, IMDSv2 on instances, Config recording every change | `compliance/baseline.tf`, `compliance/config.tf` | Security Hub score; Config compliance |
| User access control | Least privilege, MFA, remove unused accounts | IAM Identity Center with groups and permission sets; root denied in member accounts (SCP); no long-lived CI keys (GitHub OIDC) | `organization/sso.tf`, `policies/deny-root-user.json`, `workloads/` | IAM.6, IAM.9; IAM credential report |
| Malware protection | Detect and stop malicious software | GuardDuty across the organisation (including malware protection for EC2); Trivy scans of every image | `security/main.tf`, CI workflows | GuardDuty findings, CI scan logs |
| Security update management | Patch within 14 days | Images rebuilt on every merge from patched base images; Trivy blocks high and critical; managed services (RDS, Fargate) patched by AWS | CI workflows | Trivy results; RDS maintenance window |

## CIS AWS Foundations Benchmark (highlights)

| CIS area | Control | How it's met |
| --- | --- | --- |
| Identity and access | MFA on root, no root access keys | Week 1 by hand; root denied in members by SCP |
| Identity and access | Password policy | `compliance/baseline.tf` |
| Storage | S3 public access blocked | Account-level block in every account |
| Storage | EBS encryption by default | Every account |
| Logging | CloudTrail on in all regions, log validation on | Organisation trail in `security/` |
| Logging | AWS Config on in all regions | `compliance/config.tf` |
| Monitoring | Alerts on root use, IAM changes, CloudTrail changes | Security Hub CIS controls; add CloudWatch metric filters if a client asks |
| Networking | No security groups open to 0.0.0.0/0 on admin ports | Security groups in code; Security Hub EC2.19 |

## Current score

| Date | Security Hub score (security account view) | Failed critical/high | Notes |
| --- | --- | --- | --- |
| | | | |
