# Rough monthly cost

Approximate us-east-1 on-demand prices, checked December 2026, before traffic and data transfer. Prices change and differ by region, so always confirm with the [AWS Pricing Calculator](https://calculator.aws/).

| Item | Unit price | Small dev | Small prod |
| --- | --- | --- | --- |
| EC2 instance | t3.micro $0.0104 per hour, t3.small $0.0208 per hour | ~$8 (t3.micro) | ~$15 (t3.small) |
| EBS gp3 root volume, 30 GB | $0.08 per GB | ~$2.40 | ~$2.40 |
| Application Load Balancer | $0.0225 per hour + LCUs | ~$17 to $22 | ~$22+ |
| Public IPv4 addresses (ALB, Elastic IP) | $0.005 per hour each | ~$11 (three) | ~$11 (three) |
| NAT gateway (off by default) | $0.045 per hour + $0.045 per GB | $0 (~$37 with its IP if turned on) | $0 (~$37 if turned on) |
| Detailed monitoring (on in prod) | about $0.30 per metric | off | ~$2 |
| VPC flow logs (on in prod) | $0.50 per GB ingested, $0.03 per GB stored | off | ~$1 to $3 |
| **Total** | | **~$40 to $45** (~$80 with NAT) | **~$57** (~$92 with NAT) |

## Ways to spend less

- Leave `enable_nat_gateway = false` (the default) unless you move the instance to a private subnet. It runs in a public subnet and reaches the internet directly.
- Set `create_eip = false` if nothing needs a fixed address for the instance. Traffic arrives through the load balancer anyway.
- Graviton instances (`t4g`) are about 20% cheaper. Set `ubuntu_ami_ssm_parameter` to the arm64 image (`/aws/service/canonical/ubuntu/server/24.04/stable/current/arm64/hvm/ebs-gp3/ami-id`) when you do.
- A one-year Savings Plan or Reserved Instance cuts the instance cost by roughly a third, once the size is settled.
