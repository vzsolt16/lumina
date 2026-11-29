# Lumina Terraform infrastructure

This directory contains an isolated bootstrap stack, environment configurations, and reusable infrastructure modules. The dev configuration defines VPC networking, ECR repositories, IAM role foundations, an EKS control plane, and a managed node group. No infrastructure is created until an approved apply is run.

## Structure

- `bootstrap/`: creates the dedicated S3 bucket used for Terraform state. Its own state remains local.
- `environments/dev/`: dev root configuration, prepared to use S3 state with native S3 lockfiles.
- `modules/networking/`: reusable VPC, subnet, routing, internet gateway, and NAT gateway resources.
- `modules/ecr/`: separate immutable image repositories and lifecycle policies for the backend and frontend.
- `modules/iam/`: EKS cluster, managed node, VPC CNI, and EBS CSI IAM role foundations.
- `modules/eks/`: EKS cluster, managed EC2 node group, and EKS managed add-ons.
- `modules/bastion/`: optional-tools EC2 administration host, Session Manager IAM role, and restricted network rules.
- Future modules: storage (not implemented).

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

The module also creates the `com.amazonaws.eu-north-1.eks-auth` interface endpoint (built from the configured region) by default. The Pod Identity Agent on private worker nodes calls the EKS Auth API to obtain workload credentials; the endpoint keeps this traffic on PrivateLink without relying on NAT or public internet access. Endpoint ENIs are placed in all private subnets. Private DNS is enabled by default, and the endpoint security group permits HTTPS only from the configured private subnet CIDRs. Set `enable_eks_auth_endpoint = false` to disable it, or `eks_auth_endpoint_private_dns_enabled = false` to turn off private DNS.

Interface endpoints incur an hourly charge for each enabled Availability Zone and a per-GB data-processing charge. For two AZs, AWS's published example rate of $0.01 per endpoint ENI-hour would be about $14.60 for a 730-hour month, plus data processing (published first tier: $0.01/GB); actual `eu-north-1` rates should be checked in the AWS Pricing Calculator before provisioning. Pod Identity credential calls should typically use little data, but the hourly charge remains while the endpoint exists. These charges are separate from NAT Gateway costs. [AWS PrivateLink pricing](https://aws.amazon.com/privatelink/pricing/)

The default single NAT Gateway is cheaper but is a single-AZ dependency for private-subnet outbound traffic. If that AZ or gateway is unavailable, private workloads in both AZs lose internet egress; private traffic from the other AZ may also incur cross-AZ transfer charges. Set `nat_gateway_mode = "per_az"` to create one NAT Gateway per AZ and route each private subnet through its local gateway, improving AZ resilience and avoiding that cross-AZ NAT path at a higher fixed cost.

AWS currently lists a NAT Gateway rate of about **$0.045 per gateway-hour** and **$0.045 per GB processed** in its pricing examples. One gateway running continuously for 730 hours is about **$32.85/month**, plus about **$3.65/month** for its in-use public IPv4 address at $0.005/hour, data processing, and any applicable data-transfer charges. Two gateways roughly double the hourly and IPv4-address components to **$73/month** total before data processing and transfer. Actual charges depend on traffic and current regional rates. See [AWS VPC pricing](https://aws.amazon.com/vpc/pricing/) and [NAT Gateway pricing guidance](https://docs.aws.amazon.com/vpc/latest/userguide/nat-gateway-pricing.html).

## ECR repositories and image workflow

Dev creates separate repositories named `<project>-<environment>-<suffix>-backend` and `...-frontend` (by default, `lumina-dev-zsolt-backend` and `lumina-dev-zsolt-frontend`). The backend and frontend have different build contexts, dependencies, release cadence, and rollback paths, so separate repositories let each image lifecycle independently. Both repositories scan on push, use AWS-managed AES-256 encryption, and reject tag overwrites. The lifecycle policy keeps the 30 newest tagged images and expires untagged images after 14 days; both retention values are configurable in the ECR module.

Use a unique commit-derived tag for each build, such as `git-<short-sha>`. Immutable repositories do not allow retagging an existing tag (including `latest`). After AWS resources are approved and created, a future build/push flow can use the Terraform output URLs:

```sh
TAG="$(git rev-parse --short HEAD)"
BACKEND_REPO="<backend repository URL from terraform output>"
FRONTEND_REPO="<frontend repository URL from terraform output>"

aws ecr get-login-password --region eu-north-1 \
  | docker login --username AWS --password-stdin "${BACKEND_REPO%%/*}"

docker build -t "lumina-backend:${TAG}" ./backend/Lumina/Lumina
docker tag "lumina-backend:${TAG}" "${BACKEND_REPO}:git-${TAG}"
docker push "${BACKEND_REPO}:git-${TAG}"

docker build -t "lumina-frontend:${TAG}" ./frontend
docker tag "lumina-frontend:${TAG}" "${FRONTEND_REPO}:git-${TAG}"
docker push "${FRONTEND_REPO}:git-${TAG}"
```

Replace placeholders using approved account information and Terraform outputs. This is documentation only; no images are built or pushed by this Terraform setup.

## IAM roles and workload identity

The EKS cluster role is trusted by `eks.amazonaws.com` and receives `AmazonEKSClusterPolicy` for control-plane operations. The managed node role is trusted by `ec2.amazonaws.com` and receives `AmazonEKSWorkerNodePolicy` plus `AmazonEC2ContainerRegistryPullOnly`, so EC2 workers can join the cluster and retrieve images. `AmazonEKSWorkerNodePolicy` includes `eks-auth:AssumeRoleForPodIdentity`, which the Pod Identity Agent needs; no duplicate inline permission is added. The node role does not receive administrator access. [AWS managed EKS policies](https://docs.aws.amazon.com/eks/latest/userguide/security-iam-awsmanpol.html)

The VPC CNI has a separate role trusted only by `pods.eks.amazonaws.com`, with `sts:AssumeRole` and `sts:TagSession`, and receives `AmazonEKS_CNI_Policy`. The EKS module associates this existing role with `kube-system/aws-node` through EKS Pod Identity. The managed Pod Identity Agent add-on must run on the nodes to deliver the temporary credentials. The CNI needs its own role because it manages ENIs and pod IP addresses; those permissions are not attached to the general worker role. No second mechanism manages either add-on. The AWS Load Balancer Controller uses a customer-managed copy of its official v3.7.0 IAM policy, stored in `modules/iam/aws-load-balancer-controller-v3.7.0-policy.json`, and a separate role associated to `kube-system/aws-load-balancer-controller`. Its IAM trust is constrained to that namespace and service account. Confirm the controller release's policy and EKS compatibility before updating either pinned version. [EKS node role guidance](https://docs.aws.amazon.com/eks/latest/userguide/create-node-role.html), [EKS Pod Identity overview](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)

EKS Pod Identity maps an IAM role to a Kubernetes service account. Pods then receive temporary credentials for that role instead of sharing the EC2 node role. The backend currently has no AWS access requirement, so no backend workload role or S3 policy is created. Add a role and narrowly scoped policy only when a concrete AWS integration is selected.

Trust policies are scoped to their intended AWS service principals. No IAM user, access key, wildcard application policy, hardcoded account ID, or custom permission boundary is introduced. No permission boundary was specified for this account; if the organization mandates one, pass its approved ARN and apply it to roles before deployment. The AWS-managed EKS policies are used for the specific control-plane, worker, image-pull, and CNI responsibilities.

## EKS cluster and managed nodes

The dev module uses the existing private subnet IDs and cluster/node IAM role ARNs. It defaults to Kubernetes `1.37`, currently under standard EKS support. The version is configurable; verify supported versions again before deployment because AWS updates them regularly. The upgrade policy defaults to `STANDARD`, which avoids extended-support fees but allows EKS to automatically upgrade the control plane after standard support ends. Set it to `EXTENDED` only if you need to hold an older version and accept the higher hourly fee. [EKS Kubernetes version lifecycle](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html), [EKS pricing](https://aws.amazon.com/eks/pricing/)

The Kubernetes API private endpoint is always enabled. Public endpoint access defaults off; enabling it requires an explicit, non-empty IPv4 CIDR allowlist. With public access disabled, kubectl clients need a network path into the VPC, such as a VPN or future bastion host. Network connectivity only reaches the API server; it does not authenticate an IAM principal or grant Kubernetes permissions.

The cluster uses `API_AND_CONFIG_MAP` authentication by default, allowing EKS access entries alongside existing `aws-auth` mappings during migration. No access entry or administrator policy is created for an arbitrary principal. Before operating the cluster, add an access entry for an approved IAM role, such as a future bastion role, and associate an EKS access policy or Kubernetes groups as appropriate. Access entries establish identity and may grant AWS-managed EKS access policies; Kubernetes RBAC bindings are still needed when using Kubernetes groups. A future bastion host will need both a VPC network path to the private API and an access entry (plus suitable permissions). The authentication mode is configurable through `eks_authentication_mode`.

The Pod Identity Agent and VPC CNI are EKS managed add-ons. Their versions default to the latest versions compatible with the configured Kubernetes version and can be pinned with `eks_pod_identity_agent_addon_version` and `eks_vpc_cni_addon_version`. The Pod Identity Agent is installed before the `aws-node` association; the VPC CNI add-on depends on that association. The CNI add-on needs no custom configuration for this setup: its existing role is supplied through Pod Identity.

### EBS CSI driver and future persistent storage

The Amazon EBS CSI driver lets Kubernetes dynamically provision and attach EBS volumes for PersistentVolumeClaims. It is installed only as the EKS managed add-on `aws-ebs-csi-driver`; its version defaults to the latest compatible with the configured Kubernetes version, with optional pinning through `eks_ebs_csi_addon_version`. The existing Pod Identity Agent is reused. Terraform creates a dedicated IAM role restricted to `kube-system/ebs-csi-controller-sa`, attaches `AmazonEBSCSIDriverPolicyV2`, creates that service account's Pod Identity association, and orders the add-on after the association and IAM module. No driver is installed through Helm or another mechanism.

`AmazonEBSCSIDriverPolicyV2` is selected over the older broad `AmazonEBSCSIDriverPolicy` because its permissions limit EBS volume and snapshot operations to resources tagged `ebs.csi.aws.com/cluster: true` (and supported in-tree migrated volumes). The driver applies the cluster tag to volumes it creates dynamically, which fits the planned PVC workflow. If we later import externally created volumes or snapshots, they need the tag the policy expects. No customer-managed KMS key is planned, so no custom KMS permissions are attached. [EBS CSI IAM recommendations](https://docs.aws.amazon.com/eks/latest/best-practices/identity-and-access-management.html), [Policy V2 reference](https://docs.aws.amazon.com/aws-managed-policy/latest/reference/AmazonEBSCSIDriverPolicyV2.html)

For Phase 3, use separate dynamically provisioned EBS gp3 PVCs for SQLite data and Qdrant data, with encryption enabled and a StorageClass using `WaitForFirstConsumer`. That binding mode waits for Kubernetes to schedule a pod before choosing the volume's Availability Zone. EBS volumes are AZ-specific: a volume can attach to an EC2 instance in its own AZ and cannot be freely mounted by a pod on a node in another AZ. Keeping backend replicas at one is important while SQLite uses a single database file; EBS does not make that file safe for concurrent multi-replica access. Qdrant will use its own PVC and persistence path. No StorageClass, PVC, EBS volume, or snapshot is created in this milestone.

EBS volumes incur storage charges once provisioned, including when the application is idle; gp3 also has its own capacity and any provisioned performance charges. The driver add-on and IAM role alone do not create volumes or incur EBS volume storage charges. Check current regional EBS pricing before deploying Phase 3 storage. [EBS volume types and pricing](https://aws.amazon.com/ebs/pricing/)

Control plane API, audit, and authenticator logs are enabled with 14-day CloudWatch retention. Controller-manager and scheduler logs are omitted by default to limit ingestion and storage. The enabled categories and retention are configurable.

The managed node group starts at 2 on-demand `t3.medium` nodes, can scale between 1 and 2 nodes, and uses 30 GiB root disks. This is a modest starting point across the two private subnet AZs; no cluster autoscaler, Spot capacity, extra node groups, or custom launch templates are configured. The node disk stores the worker OS and container data; the future EBS CSI/storage milestone will supply separate persistent volumes for SQLite and Qdrant.

The Kubernetes workload requests total about 2.3 GiB and 1.05 CPU across four containers, before init containers, DaemonSets, and system pods. Each `t3.medium` has 4 GiB and 2 vCPU before kubelet/OS reservations. Requests do not prove feasible placement on two nodes, particularly with Ollama and backend on the same node; inspect actual node allocatable and system pod requests before rollout. Treat memory pressure, pending pods, OOMs or sustained CPU throttling as evidence for a reviewed node-size adjustment. This is an **Important** capacity risk for deployment planning, not grounds to silently resize Terraform.

Creating this configuration later will incur EKS control-plane, EC2 node, EBS, NAT Gateway, and CloudWatch Logs charges. EKS managed nodes use EC2 instances under the hood, but no standalone EC2 resources are declared here. Review regional prices and expected runtime before approval.

## EKS administrative bastion

The dev environment includes one small Amazon Linux 2023 bastion in the first existing public subnet, with a public IPv4 address and an encrypted gp3 root disk. The AMI is looked up from AWS's public SSM parameter for the latest recommended AL2023 x86_64 image in the selected region. Bootstrap installs AWS CLI v2 and the latest kubectl patch release matching the configured EKS Kubernetes minor version. The instance is an administration host only; it is not an EKS worker and runs no application workload. [Amazon Linux public AMI parameters](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/finding-an-ami-parameter-store.html)

Use Systems Manager Session Manager by default. The instance profile trusts EC2 and has `AmazonSSMManagedInstanceCore`; AWS CLI reads temporary credentials from that role, with no static keys. The bastion security group has no inbound rule by default and permits outbound HTTPS for the private EKS API and Systems Manager through the public subnet's Internet Gateway. The EKS cluster security group has a single additional HTTPS ingress rule sourced from the bastion security group. The cluster API remains private. To connect, use an authorized operator session to start a Session Manager session for the `bastion_instance_id` output, then run `aws eks update-kubeconfig --name <eks_cluster_name> --region <aws_region>` and `kubectl` on the host.

Network access and Kubernetes authorization are separate. The security-group rule and VPC route let the host reach the private API. The bastion's EC2 IAM role authenticates the request; its EKS access entry and cluster-scoped `AmazonEKSClusterAdminPolicy` grant Kubernetes administrator permissions. The access entry is created only for this dedicated bastion role. A separate narrowly scoped IAM policy grants `eks:DescribeCluster` for this cluster so `aws eks update-kubeconfig` can retrieve the API endpoint and certificate data. These Kubernetes administrator permissions are intentionally powerful and are not attached to the Terraform operator or arbitrary principals. [EKS access policies](https://docs.aws.amazon.com/eks/latest/userguide/access-policy-permissions.html)

SSH is disabled by default. To enable it, set `bastion_enable_ssh = true`, provide explicit trusted IPv4 CIDRs in `bastion_ssh_allowed_cidrs`, and set `bastion_ssh_key_name` to an already existing EC2 key pair. This Terraform configuration does not create key pairs. Session Manager remains available.

The bastion incurs EC2 instance runtime charges, encrypted root-volume storage, internet data transfer, and a public IPv4 address charge while it runs. AWS currently lists public IPv4 addresses at **$0.005/hour** (about **$3.65 per 730-hour month**); the `t3.small` instance and gp3 disk are additional regional charges. Stop the instance when it is not needed to reduce compute costs; the public IPv4 address charge applies while assigned, and the EBS root disk continues to incur storage charges. Check the regional pricing calculator before provisioning. [Amazon VPC pricing](https://aws.amazon.com/vpc/pricing/), [EC2 T3 pricing](https://aws.amazon.com/ec2/instance-types/t3/)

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

