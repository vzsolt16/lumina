# Lumina deployment runbook

This is a reviewable procedure for a future deployment. It has not been executed. No AWS resources should be created until the Terraform plans receive explicit approval. Commands that provision or change AWS/Kubernetes resources are shown for the approved deployment window only.

## 1. Bootstrap remote state once

Use `infrastructure/terraform/bootstrap` first. It starts with local state and creates the encrypted, versioned, public-access-blocked S3 state bucket. Keep its local `terraform.tfstate` secure and backed up; never move it into the dev backend or commit it. Confirm the globally unique bucket name in `terraform.tfvars` first.

```sh
terraform -chdir=infrastructure/terraform/bootstrap init
terraform -chdir=infrastructure/terraform/bootstrap fmt -check -recursive
terraform -chdir=infrastructure/terraform/bootstrap validate
terraform -chdir=infrastructure/terraform/bootstrap plan
# Apply only after explicit approval to create the bootstrap bucket:
terraform -chdir=infrastructure/terraform/bootstrap apply
terraform -chdir=infrastructure/terraform/bootstrap output -raw state_bucket_name
```

After the bucket exists, copy `infrastructure/terraform/environments/dev/backend.hcl.example` to the ignored local `backend.hcl`, set the actual bucket name, and initialize dev using `terraform -chdir=infrastructure/terraform/environments/dev init -backend-config=backend.hcl`. Do not initialize dev with local state and later initialize against S3 casually: use Terraform's backend migration prompt (`-migrate-state`) only when deliberately migrating an existing local state, and verify the destination key first. For this clean deployment, the dev S3 key is `environments/dev/terraform.tfstate`; Terraform creates its object on the first approved apply. The bootstrap stack remains independent.

## 2. Plan and provision infrastructure

Confirm the AWS profile/account/region, selected EKS version and compatible add-ons/controller release, unique bucket, and all variables. The EKS API is private by default. The bastion is the planned admin path, and its IAM role is granted cluster admin access; keep its Session Manager access protected.

```sh
terraform -chdir=infrastructure/terraform/environments/dev fmt -check -recursive
terraform -chdir=infrastructure/terraform/environments/dev validate
terraform -chdir=infrastructure/terraform/environments/dev plan -out=dev.tfplan
terraform -chdir=infrastructure/terraform/environments/dev show dev.tfplan
# Provision only after explicit approval of the reviewed plan:
terraform -chdir=infrastructure/terraform/environments/dev apply dev.tfplan
```

The dev outputs expose subnet, cluster, node group, ECR URLs, role ARNs, Pod Identity association IDs, and bastion details. Read them with `terraform output` from the dev directory. Do not apply both a local-state and S3-state copy of this environment; always use the initialized dev backend and the same state key.

Check that cluster, node group, Pod Identity Agent, VPC CNI and EBS CSI add-on are `ACTIVE`; verify the three Pod Identity associations including `kube-system/aws-load-balancer-controller`. The EBS CSI driver and its role/association must be ready before PVCs are expected to bind. Check node allocatable resources and current system pod requests before deploying the AI workloads.

```sh
aws eks update-kubeconfig --region eu-north-1 --name "$(terraform -chdir=infrastructure/terraform/environments/dev output -raw eks_cluster_name)"
kubectl config current-context
kubectl get nodes -o wide
kubectl get pods -n kube-system
kubectl get csidriver ebs.csi.aws.com
terraform -chdir=infrastructure/terraform/environments/dev output
```

If kubectl runs from the bastion, use its approved Session Manager session and the same kubeconfig command there. Confirm the context is the intended cluster before continuing.

## 3. Build and push immutable app images

Read the ECR repository URL map from Terraform and use a unique commit-derived tag. The Docker build contexts must match the repository Dockerfiles:

```sh
TAG="git-$(git rev-parse --short HEAD)"
ECR_URLS="$(terraform -chdir=infrastructure/terraform/environments/dev output -json ecr_repository_urls)"
BACKEND_REPO="$(printf '%s' "$ECR_URLS" | jq -r .backend)"
FRONTEND_REPO="$(printf '%s' "$ECR_URLS" | jq -r .frontend)"
REGISTRY="${BACKEND_REPO%%/*}"
aws ecr get-login-password --region eu-north-1 | docker login --username AWS --password-stdin "$REGISTRY"
docker build -t "${BACKEND_REPO}:${TAG}" -f backend/Lumina/Lumina/Dockerfile backend
docker push "${BACKEND_REPO}:${TAG}"
docker build -t "${FRONTEND_REPO}:${TAG}" frontend
docker push "${FRONTEND_REPO}:${TAG}"
```

Replace the two safe placeholder image fields in `backend/deployment.yaml` and `frontend/deployment.yaml` with these full repository URLs and immutable tags, or use an approved image-rendering pipeline. Do not use `latest`; ECR tag immutability rejects overwrites.

## 4. Install AWS Load Balancer Controller

Terraform now creates the version-matched v3.7.0 IAM policy and role and associates it to `kube-system/aws-load-balancer-controller` through Pod Identity. Verify the Pod Identity Agent and association first. Before installation, check the selected controller release against the actual EKS version and retrieve its official full release manifest. Set its `--cluster-name` argument to the Terraform output. The static manifest includes the ServiceAccount, CRDs and RBAC.

```sh
curl -fL -o /tmp/v3_7_0_full.yaml https://github.com/kubernetes-sigs/aws-load-balancer-controller/releases/download/v3.7.0/v3_7_0_full.yaml
# Edit the manifest's --cluster-name to the dev EKS cluster name.
kubectl apply -f /tmp/v3_7_0_full.yaml
kubectl -n kube-system rollout status deployment/aws-load-balancer-controller
```

Before creating the Ingress, verify controller logs/health and confirm its security group rules allow ALB-to-IP-target traffic on frontend port 8080. The controller manages target ingress rules; do not open worker/pod port 8080 to public CIDRs. Confirm two public tagged subnets in distinct AZs are discovered.

## 5. Secrets and application workloads

Set a real hostname in both ConfigMap `AllowedHosts` and Ingress host, and a validated ACM certificate ARN in the Ingress. The certificate must be in the ALB's region and cover the hostname. Create DNS only after ALB provisioning. Create `lumina-app-secrets` using the organization's protected secret delivery process; never apply `config/secrets.example.yaml` or commit credentials.

```sh
kubectl apply -f infrastructure/kubernetes/namespace.yaml
kubectl apply -f infrastructure/kubernetes/config/configmap.yaml
kubectl -n lumina create secret generic lumina-app-secrets \
  --from-file=Jwt__Key=/secure/path/jwt-key \
  --from-file=Gemini__ApiKey=/secure/path/gemini-api-key
kubectl apply -f infrastructure/kubernetes/storage/storage-class.yaml
kubectl apply -f infrastructure/kubernetes/storage/persistent-volume-claims.yaml
kubectl apply -f infrastructure/kubernetes/qdrant/
kubectl apply -f infrastructure/kubernetes/ollama/
kubectl apply -f infrastructure/kubernetes/backend/
kubectl apply -f infrastructure/kubernetes/frontend/
kubectl apply -f infrastructure/kubernetes/ingress/ingress.yaml
```

The StorageClass uses encrypted gp3 EBS, `WaitForFirstConsumer`, and `Retain`. Expect claims to bind only after their pods schedule; each volume is AZ-bound. SQLite stays at one backend replica with database, WAL/sidecar and documents under `/app/data`. Ollama's init container downloads `embeddinggemma-2:270m` to its persistent claim and requires internet egress through NAT. Qdrant and Ollama are internal ClusterIP Services. Only the frontend Service is an ALB target.

## 6. Verify rollout, ALB, DNS and application

```sh
kubectl -n lumina get deployments,pods,services,pvc,ingress
kubectl -n lumina rollout status deployment/qdrant
kubectl -n lumina rollout status deployment/ollama
kubectl -n lumina rollout status deployment/backend
kubectl -n lumina rollout status deployment/frontend
kubectl -n lumina describe ingress lumina
kubectl -n kube-system logs deployment/aws-load-balancer-controller --tail=100
```

Wait for the Ingress address and healthy ALB target group. Create a Route 53 A Alias (and AAAA Alias only when IPv6 is configured) or the DNS provider's supported alias/CNAME to the ALB DNS name; do not pin ALB IPs. Verify HTTP redirects to HTTPS, certificate hostname/chain, frontend page, API health, and a SignalR WebSocket connection. Backend, Qdrant and Ollama must remain unexposed externally.

## Capacity and cost notes

The four app containers request about 1.05 CPU and 2.3 GiB memory; this is not proof of fit. Each `t3.medium` has 2 vCPU and 4 GiB before OS, kubelet, EKS add-ons, and system pods. Workload packing leaves little effective memory margin on the pair, especially on the node with Ollama plus backend. Check actual allocatable resources and system pod consumption; start with the configured two nodes and treat any pending pods, memory pressure, OOM kills, sustained CPU throttling, or slow Ollama embeddings as evidence that the smallest reasonable change may be a larger worker type. Do not resize without reviewing a new plan.

Costs that continue while idle include the EKS control plane, running EC2 nodes, NAT Gateway hourly charge and public IPv4, the EKS Auth interface endpoint ENIs, ALB hourly/LCU charges, EBS PVC/root volume storage, and retained CloudWatch logs. Data processing, NAT bytes, ALB LCUs, ECR storage, inter-AZ traffic, and internet transfer are usage-dependent. Current AWS published EKS standard-support pricing is $0.10/cluster-hour, about $73 per 730-hour month. As order-of-magnitude reference only, one NAT Gateway at the commonly published $0.045/hour rate is about $32.85 per 730-hour month before data, IPv4 and regional adjustments; the two-AZ EKS Auth endpoint at $0.01/ENI-hour is about $14.60/month before data processing. That gives roughly $120/month for only the control plane, single NAT hourly fee, and endpoint ENI hours; add the NAT public IPv4 charge and all worker, bastion, ALB, EBS, logs, storage and data costs. These are published headline rates/examples, not a quote for eu-north-1. Use the AWS Pricing Calculator for a region-specific estimate with actual sizes and usage immediately before approval. Stopping the bastion reduces compute, but its EBS storage remains billed. EKS, NAT, interface endpoint, ALB and running node charges persist while the service is unused. [EKS pricing](https://aws.amazon.com/eks/pricing/) [VPC/NAT pricing](https://aws.amazon.com/vpc/pricing/)

Do not treat deleting PVCs as data cleanup: `Retain` leaves the PV and EBS volume behind. Back up required SQLite/Qdrant data, deliberately identify and remove retained PV/volumes only under an approved cleanup procedure, and separately remove unused ALB, NAT, endpoint, ECR images/logs and bootstrap state only when no longer required. Do not destroy the bootstrap bucket while dev state is still needed.
