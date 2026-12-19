output "state_bucket" {
  description = "Put this in backend.tf for every stack."
  value       = aws_s3_bucket.state.bucket
}

output "github_actions_role_arn" {
  description = "Save this as the AWS_ROLE_ARN variable in GitHub."
  value       = aws_iam_role.github_actions.arn
}
