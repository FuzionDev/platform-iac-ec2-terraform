environment = "prod"

tags = {
  Owner      = "platform"
  Repository = "platform-iac-ec2-terraform"
  Env        = "prod"
}

# Before the first prod apply:
# - set certificate_arn and route53 records for your domain
# - keep allowed_ssh_cidrs empty and use SSM Session Manager, or restrict it to known addresses
