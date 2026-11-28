# Lumina Terraform infrastructure

This directory contains an isolated bootstrap stack, environment configurations, and reusable infrastructure modules. The dev configuration currently includes VPC networking only; it does not include application compute or EKS resources.

## Structure

- `bootstrap/`: creates the dedicated S3 bucket used for Terraform state. Its own state remains local.
- `environments/dev/`: dev root configuration, prepared to use S3 state with native S3 lockfiles.
- `modules/networking/`: reusable VPC, subnet, routing, internet gateway, and NAT gateway resources.
- Future modules: IAM, ECR, EKS, and storage (not implemented).

Terraform requires version 1.10 or later for native S3 lockfiles. The AWS provider is constrained to major version 6. Resources use the `project-environment-suffix` naming prefix where appropriate and receive common tags through provider default tags.

## AWS CLI setup

Configure credentials using your organization’s approved method (for example, IAM Identity Center):

```sh
aws configure sso
aws sso login --profile lumina
export AWS_PROFILE=lumina
aws configure set region eu-north-1 --profile lumina
aws sts get-caller-identity
```

Do not put credentials in Terraform files or tfvars. Terraform uses the AWS CLI credential chain. The configured identity needs permission to create the state bucket during bootstrap and access it afterward, plus permissions for any future infrastructure.

## Bootstrap remote state

The state bucket must exist before initializing the dev backend. The bootstrap configuration uses local state and creates only an S3 bucket with versioning, server-side encryption, and all public access blocked. It does not create a DynamoDB table. The commands below describe the future bootstrap process; run `terraform apply` only after explicit approval to create AWS resources.

The default bucket name is `lumina-terraform-state-zsolt`; S3 names are globally unique, so change it in `bootstrap/terraform.tfvars` if it is already taken. Run:

```sh
cd infrastructure/terraform/bootstrap
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
terraform output -raw state_bucket_name
```

Review the plan before applying. This is the one-time state-bucket setup; bootstrap state remains in this directory's local `terraform.tfstate` and must be kept securely backed up. Do not commit it.

## Initialize dev

Copy the backend example and set its bucket name to the value returned by bootstrap:

```sh
cd ../environments/dev
cp backend.hcl.example backend.hcl
# Edit backend.hcl if you chose a different bucket name
terraform init -backend-config=backend.hcl
terraform fmt -check -recursive
terraform validate
```

The backend key is `environments/dev/terraform.tfstate`; `use_lockfile = true` enables S3-native state locking. The backend configuration file is local and ignored by git. Terraform will create the state object when infrastructure is first applied.

## Dev networking

The dev networking module uses a `10.0.0.0/16` VPC across two dynamically discovered Availability Zones. It creates one public and one private subnet in each AZ, an Internet Gateway, public and private route tables, and a single NAT Gateway in the first public subnet. Private subnets do not receive public IPv4 addresses and send outbound IPv4 through NAT. Kubernetes ELB discovery tags are applied to the subnet tiers.

The default single NAT Gateway is cheaper but is a single-AZ dependency for private-subnet outbound traffic. If that AZ or gateway is unavailable, private workloads in both AZs lose internet egress; private traffic from the other AZ may also incur cross-AZ transfer charges. Set `nat_gateway_mode = "per_az"` to create one NAT Gateway per AZ and route each private subnet through its local gateway, improving AZ resilience and avoiding that cross-AZ NAT path at a higher fixed cost.

AWS currently lists a NAT Gateway rate of about **$0.045 per gateway-hour** and **$0.045 per GB processed** in its pricing examples. One gateway running continuously for 730 hours is about **$32.85/month**, plus about **$3.65/month** for its in-use public IPv4 address at $0.005/hour, data processing, and any applicable data-transfer charges. Two gateways roughly double the hourly and IPv4-address components to **$73/month** total before data processing and transfer. Actual charges depend on traffic and current regional rates. See [AWS VPC pricing](https://aws.amazon.com/vpc/pricing/) and [NAT Gateway pricing guidance](https://docs.aws.amazon.com/vpc/latest/userguide/nat-gateway-pricing.html).

## Format and validate

From `infrastructure/terraform`, run:

```sh
terraform fmt -check -recursive
terraform -chdir=bootstrap init
terraform -chdir=bootstrap validate
terraform -chdir=environments/dev init -backend=false
terraform -chdir=environments/dev validate
```

When network state access and the bucket are available, initialize dev with its backend file as shown above. Neither validation nor initialization provisions AWS resources.

