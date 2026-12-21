# VPC Flow Logs from every account land in one bucket in the security account.

resource "aws_s3_bucket" "flow_logs" {
  provider = aws.security
  bucket   = "vpc-flow-logs-${local.org_id}-${local.ids["security"]}"
}

resource "aws_s3_bucket_public_access_block" "flow_logs" {
  provider                = aws.security
  bucket                  = aws_s3_bucket.flow_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "flow_logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.flow_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "flow_logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.flow_logs.id
  rule {
    id     = "expire"
    status = "Enabled"
    filter {}
    expiration {
      days = 90
    }
  }
}

# Any account in the organisation may deliver flow logs here.
resource "aws_s3_bucket_policy" "flow_logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.flow_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AclCheck"
        Effect    = "Allow"
        Principal = { Service = "delivery.logs.amazonaws.com" }
        Action    = ["s3:GetBucketAcl", "s3:ListBucket"]
        Resource  = aws_s3_bucket.flow_logs.arn
        Condition = { StringEquals = { "aws:SourceOrgID" = local.org_id } }
      },
      {
        Sid       = "Write"
        Effect    = "Allow"
        Principal = { Service = "delivery.logs.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.flow_logs.arn}/AWSLogs/*"
        Condition = {
          StringEquals = { "aws:SourceOrgID" = local.org_id, "s3:x-amz-acl" = "bucket-owner-full-control" }
        }
      },
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.flow_logs]
}

resource "aws_flow_log" "egress" {
  provider             = aws.network
  vpc_id               = aws_vpc.egress.id
  traffic_type         = "ALL"
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.flow_logs.arn
  depends_on           = [aws_s3_bucket_policy.flow_logs]
}

output "flow_logs_bucket_arn" {
  description = "Spoke VPCs send their flow logs here too."
  value       = aws_s3_bucket.flow_logs.arn
}
