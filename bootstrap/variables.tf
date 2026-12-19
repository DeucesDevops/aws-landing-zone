variable "region" {
  description = "Home region for the landing zone."
  type        = string
  default     = "eu-west-2" # London
}

variable "owner" {
  description = "Your name, used in tags."
  type        = string
}

variable "github_owner" {
  description = "Your GitHub user or organisation name."
  type        = string
}

variable "github_repo" {
  description = "The repository allowed to use the GitHub Actions role."
  type        = string
  default     = "aws-landing-zone"
}

variable "budget_email" {
  description = "Where budget alerts are sent."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget. AWS Budgets bills in USD."
  type        = number
  default     = 25
}
