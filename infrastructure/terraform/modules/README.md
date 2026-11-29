# Terraform modules

- `networking/`: reusable VPC, public/private subnet, internet gateway, and NAT gateway configuration.
- `ecr/`: backend and frontend repositories with scan-on-push and configurable lifecycle policies.
- `iam/`: EKS cluster, node, and VPC CNI roles.
- `eks/`: EKS cluster and managed node group.
- Future modules may cover storage when that milestone is approved.

The networking module discovers currently available Availability Zones at apply/plan time. Its subnet CIDR lists must have an entry for every configured zone. The `nat_gateway_mode` input supports `single` (the dev default) and `per_az`.

