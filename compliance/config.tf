# AWS Config in every account, delivering to one bucket in the security account,
# with an organisation-wide aggregator there.
#
# Member accounts get their recorder from a CloudFormation StackSet (service-managed,
# deploys automatically to new accounts). Run this once first:
#   aws cloudformation activate-organizations-access

# ---------- delivery bucket (security account)
resource "aws_s3_bucket" "config" {
  provider = aws.security
  bucket   = "aws-config-${local.org_id}-${local.ids["security"]}"
}

resource "aws_s3_bucket_public_access_block" "config" {
  provider                = aws.security
  bucket                  = aws_s3_bucket.config.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "config" {
  provider = aws.security
  bucket   = aws_s3_bucket.config.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "ConfigAclCheck"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = ["s3:GetBucketAcl", "s3:ListBucket"]
        Resource  = aws_s3_bucket.config.arn
        Condition = { StringEquals = { "aws:SourceOrgID" = local.org_id } }
      },
      {
        Sid       = "ConfigWrite"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.config.arn}/AWSLogs/*/Config/*"
        Condition = {
          StringEquals = { "aws:SourceOrgID" = local.org_id, "s3:x-amz-acl" = "bucket-owner-full-control" }
        }
      },
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.config]
}

# ---------- management account: its own recorder (StackSets don't cover it)
resource "aws_iam_service_linked_role" "config" {
  aws_service_name = "config.amazonaws.com"
}

resource "aws_config_configuration_recorder" "management" {
  name     = "default"
  role_arn = aws_iam_service_linked_role.config.arn
  recording_group {
    all_supported                 = true
    include_global_resource_types = true # record IAM once, in the home region
  }
}

resource "aws_config_delivery_channel" "management" {
  name           = "default"
  s3_bucket_name = aws_s3_bucket.config.id
  depends_on     = [aws_config_configuration_recorder.management, aws_s3_bucket_policy.config]
}

resource "aws_config_configuration_recorder_status" "management" {
  name       = aws_config_configuration_recorder.management.name
  is_enabled = true
  depends_on = [aws_config_delivery_channel.management]
}

# ---------- member accounts: recorder via StackSet
resource "aws_cloudformation_stack_set" "config_recorder" {
  name             = "config-recorder"
  description      = "AWS Config recorder and delivery channel in every member account"
  permission_model = "SERVICE_MANAGED"
  capabilities     = ["CAPABILITY_IAM"]

  auto_deployment {
    enabled                          = true
    retain_stacks_on_account_removal = false
  }

  template_body = jsonencode({
    AWSTemplateFormatVersion = "2010-09-09"
    Resources = {
      ConfigRole = {
        Type       = "AWS::IAM::ServiceLinkedRole"
        Properties = { AWSServiceName = "config.amazonaws.com" }
      }
      Recorder = {
        Type      = "AWS::Config::ConfigurationRecorder"
        DependsOn = "ConfigRole"
        Properties = {
          Name    = "default"
          RoleARN = { "Fn::Sub" = "arn:aws:iam::$${AWS::AccountId}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig" }
          RecordingGroup = {
            AllSupported               = true
            IncludeGlobalResourceTypes = false # IAM is recorded once, in the management account
          }
        }
      }
      DeliveryChannel = {
        Type       = "AWS::Config::DeliveryChannel"
        Properties = { Name = "default", S3BucketName = aws_s3_bucket.config.id }
      }
    }
  })

  lifecycle {
    ignore_changes = [administration_role_arn] # set by AWS for service-managed stack sets
  }
}

resource "aws_cloudformation_stack_set_instance" "config_recorder" {
  stack_set_name            = aws_cloudformation_stack_set.config_recorder.name
  stack_set_instance_region = var.region
  deployment_targets {
    organizational_unit_ids = [data.terraform_remote_state.org.outputs.root_id]
  }
  depends_on = [aws_s3_bucket_policy.config]
}

# ---------- security account runs Config for the organisation
resource "aws_organizations_delegated_administrator" "config" {
  account_id        = local.ids["security"]
  service_principal = "config.amazonaws.com"
}

resource "aws_iam_role" "aggregator" {
  provider = aws.security
  name     = "config-org-aggregator"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "config.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "aggregator" {
  provider   = aws.security
  role       = aws_iam_role.aggregator.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSConfigRoleForOrganizations"
}

resource "aws_config_configuration_aggregator" "org" {
  provider = aws.security
  name     = "organization"
  organization_aggregation_source {
    all_regions = true
    role_arn    = aws_iam_role.aggregator.arn
  }
  depends_on = [aws_organizations_delegated_administrator.config, aws_iam_role_policy_attachment.aggregator]
}
