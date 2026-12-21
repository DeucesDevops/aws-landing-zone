# Security Hub, run from the security account for the whole organisation,
# scoring every account against the CIS benchmark and AWS best practices.

resource "aws_securityhub_account" "management" {}

resource "aws_securityhub_organization_admin_account" "security" {
  admin_account_id = local.ids["security"]
  depends_on       = [aws_securityhub_account.management]
}

# Turn it on for every member, existing and new, with the default standards
# (AWS Foundational Security Best Practices and CIS).
resource "aws_securityhub_organization_configuration" "this" {
  provider              = aws.security
  auto_enable           = true
  auto_enable_standards = "DEFAULT"
  depends_on            = [aws_securityhub_organization_admin_account.security]
}

# The newest CIS version in the security account itself. Check the Security Hub
# console (Security standards) for the newest version number and update it here.
resource "aws_securityhub_standards_subscription" "cis" {
  provider      = aws.security
  standards_arn = "arn:aws:securityhub:${var.region}::standards/cis-aws-foundations-benchmark/v/3.0.0"
  depends_on    = [aws_securityhub_organization_admin_account.security]
}

resource "aws_securityhub_standards_subscription" "fsbp" {
  provider      = aws.security
  standards_arn = "arn:aws:securityhub:${var.region}::standards/aws-foundational-security-best-practices/v/1.0.0"
  depends_on    = [aws_securityhub_organization_admin_account.security]
}

# One place for findings from every region.
resource "aws_securityhub_finding_aggregator" "this" {
  provider     = aws.security
  linking_mode = "ALL_REGIONS"
  depends_on   = [aws_securityhub_organization_admin_account.security]
}
