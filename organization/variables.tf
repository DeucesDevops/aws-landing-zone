variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "account_emails" {
  description = "One unused email per member account. Plus addressing works: you+security@gmail.com"
  type = object({
    security = string
    shared   = string
    network  = string
    dev      = string
    prod     = string
  })
}

variable "allowed_regions" {
  description = "Regions member accounts may use. us-east-1 stays for global services such as ACM for CloudFront."
  type        = list(string)
  default     = ["eu-west-2", "eu-west-1", "us-east-1"]
}

variable "sso_user" {
  description = "Your own Identity Center user."
  type = object({
    user_name   = string
    given_name  = string
    family_name = string
    email       = string
  })
}
