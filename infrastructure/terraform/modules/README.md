# Terraform modules

- `networking/`: reusable VPC, public/private subnet, internet gateway, and NAT gateway configuration.
- Future modules may cover IAM, ECR, EKS, and storage when those milestones are approved.

The networking module discovers currently available Availability Zones at apply/plan time. Its subnet CIDR lists must have an entry for every configured zone. The `nat_gateway_mode` input supports `single` (the dev default) and `per_az`.

