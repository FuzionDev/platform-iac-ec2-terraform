# platform-iac-ec2-terraform

Terraform for running an application on a single **Ubuntu EC2 instance behind an Application Load Balancer**: network, instance, load balancer, HTTPS, DNS and GitHub Actions deploys, for any number of environments.

Built and maintained by [FuzionDev](https://github.com/FuzionDev). We use this layout for products that fit on one VM: an API, a monolith, an internal tool or a first version before moving to containers.

This is the plain Terraform edition: no Ruby or extra tooling, just `terraform` and a Makefile. If your team already uses Terraspace, see [platform-iac-ec2](https://github.com/FuzionDev/platform-iac-ec2), which covers the same stack. When you outgrow one instance, [platform-iac-ecs-terraform](https://github.com/FuzionDev/platform-iac-ecs-terraform) runs the same kind of setup on ECS Fargate.

## What it creates

- **Network:** VPC with public and private subnets, Internet Gateway, and an optional NAT gateway (off by default; one shared, or one per AZ, if you move the instance to a private subnet).
- **Instance:** an Ubuntu 24.04 LTS EC2 instance (latest Canonical AMI from SSM, or your own `ami_id`), bootstrapped by a `user_data` bash script. Encrypted gp3 root volume, IMDSv2 only, optional Elastic IP, in a public or private subnet.
- **Access:** AWS Systems Manager Session Manager by default, so you don't need to open port 22. SSH is optional, with a key pair and an explicit list of allowed CIDRs.
- **Routing:** an Application Load Balancer with HTTP, optional HTTPS (TLS 1.3 policy) and an HTTP to HTTPS redirect, plus an optional Route53 alias record.
- **Prod defaults:** in the `prod` environment, instance termination protection, detailed monitoring, VPC flow logs and load balancer deletion protection are on unless you turn them off.

## Layout

```text
bootstrap/            run once per account: S3 bucket for Terraform state
modules/              alb, alb_security_group, ec2_instance,
                      instance_target_group, network, route53_alias
stacks/ec2_app/       wires the modules together (the Terraform root)
envs/base.tfvars      settings shared by every environment
envs/<env>/           terraform.tfvars overrides + backend.hcl for that environment
Makefile              make plan / apply / destroy ENV=<env>
```

## Quick start

Requires Terraform 1.15+, AWS credentials and `make`.

```bash
# 1. Once per AWS account: create the state bucket
cd bootstrap
terraform init && terraform apply -var bucket_name=<your-unique-state-bucket>
cd ..

# 2. Point each environment at that bucket
cp envs/dev/backend.hcl.example envs/dev/backend.hcl   # then edit bucket and region

# 3. Set your instance size and user_data in envs/base.tfvars, then
make plan ENV=dev
make apply ENV=dev
```

The starter `user_data` installs Nginx and serves a health page, so `alb_dns_name` from the outputs should answer once the instance is healthy.

Add an environment by copying `envs/dev` to `envs/<name>` and changing `environment` and the state `key`.

## Environments

`envs/base.tfvars` is applied first and `envs/<env>/terraform.tfvars` second, so an environment file only needs what differs: usually `environment`, tags, instance size and domain. `make plan ENV=prod` uses `envs/prod/backend.hcl` for state.

These settings default to `null`, which means on in `prod` and off everywhere else. Set them explicitly to override:

```hcl
termination_protection  = true   # block terminating the instance through the API
detailed_monitoring     = true   # one-minute CloudWatch metrics
alb_deletion_protection = true   # block deleting the load balancer
enable_flow_logs        = true   # VPC flow logs to CloudWatch
```

To destroy a prod environment, set them to `false` and apply first.

VPC flow logs go to the CloudWatch log group `/vpc/<name>-<env>/flow-logs` and are kept for `flow_logs_retention_days` (30 by default). They cost about $0.50 per GB ingested, usually a few dollars a month for a small app.

## Configuring the instance

```hcl
instance_type        = "t3.small"
instance_subnet_tier = "public"   # or "private", with enable_nat_gateway = true
create_eip           = true
app_port             = 80
health_check_path    = "/"
root_volume_size     = 30

user_data = <<-EOT
#!/usr/bin/env bash
set -euo pipefail
# install and start your app here
EOT
```

`user_data` runs only on first boot, and changing it later does not run it again. For repeatable deploys, bake an AMI and set `ami_id`, or have your CI pull and restart the app over SSM.

### Shell access

With `enable_ssm = true` (the default) the instance gets an instance profile for Session Manager. The `ssm_command` output gives the command:

```bash
aws ssm start-session --target <instance-id>
```

To use SSH instead, provide a key and restrict who can connect:

```hcl
ssh_key_name      = "platform-dev"
ssh_public_key    = "ssh-ed25519 AAAA..."
allowed_ssh_cidrs = ["203.0.113.10/32"]
```

### HTTPS and DNS

```hcl
certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/example"

route53 = {
  enabled        = true
  hosted_zone_id = "Z1234567890"
  record_name    = "app.example.com"
}
```

With a certificate, HTTP redirects to HTTPS. Set `http_redirect_to_https = false` to serve both.

## CI/CD

- `.github/workflows/ci.yml` checks formatting, validates the stack and bootstrap, and runs Checkov (report-only). Findings that are by design in a public web template (internet-facing load balancer, HTTP before a certificate is set, outbound access to any address) are skipped inline with `#checkov:skip` comments that give the reason.
- `.github/workflows/deploy.yml` plans or applies one environment through a GitHub OIDC role. Set the repository variables `AWS_ROLE_TO_ASSUME` and `TF_STATE_BUCKET`, and add required reviewers to the `prod` environment.

## Security notes

- Prefer Session Manager to SSH. If you do open SSH, list specific `/32` addresses, never `0.0.0.0/0`.
- The instance accepts application traffic only from the load balancer's security group.
- Instance metadata requires IMDSv2 tokens, and the root volume is encrypted.
- `user_data` is readable by anyone with `ec2:DescribeInstanceAttribute`. Don't put secrets in it: read them at boot from SSM Parameter Store or Secrets Manager.
- State can contain sensitive values. Keep it in the encrypted, versioned bootstrap bucket, which blocks public access and denies non-TLS requests.

## What it costs

See [docs/costs.md](docs/costs.md) for rough monthly numbers. The short version: a small dev environment is roughly $45 a month before traffic. The NAT gateway is off by default; turning it on adds about $37. The load balancer costs more than a small instance.

## Need help?

FuzionDev sets up and runs this for startups: AWS architecture, migrations, CI/CD and resident DevOps. Reach us through the [FuzionDev GitHub profile](https://github.com/FuzionDev).

## License

MIT
