# Terraform modules

- `networking/`: reusable VPC, public/private subnet, internet gateway, and NAT gateway configuration.
- `ecr/`: backend and frontend repositories with scan-on-push and configurable lifecycle policies.
- `iam/`: EKS cluster, node, VPC CNI, and EBS CSI roles.
- `eks/`: EKS cluster, managed node group, and managed add-ons (Pod Identity Agent, VPC CNI, EBS CSI).
- `bastion/`: single EC2 administrative host with Session Manager access and optional CIDR-restricted SSH.
- Future modules may cover storage when that milestone is approved.

The networking module discovers currently available Availability Zones at apply/plan time. Its subnet CIDR lists must have an entry for every configured zone. The `nat_gateway_mode` input supports `single` (the dev default) and `per_az`.

