# Lumina Kubernetes workloads

Standard Kubernetes YAML for the `lumina` namespace. This directory does not create an EKS cluster or AWS resources. Deploy only after the cluster, worker nodes, EBS CSI driver, and ECR images are available.

## Workloads and service discovery

| Workload | Replicas | Service | Internal address | Storage |
| --- | ---: | --- | --- | --- |
| Qdrant | 1 | `qdrant` (ClusterIP, 6333) | `qdrant.lumina.svc.cluster.local:6333` | `lumina-qdrant-data`, mounted at `/qdrant/storage` |
| Ollama | 1 | `ollama` (ClusterIP, 11434) | `ollama.lumina.svc.cluster.local:11434` | `lumina-ollama-models`, mounted at `/root/.ollama` |
| Backend | 1 | `backend` (ClusterIP, 8080) | `backend.lumina.svc.cluster.local:8080` | `lumina-backend-data`, mounted at `/app/data` |
| Frontend | 1 | `frontend` (ClusterIP, 8080) | `frontend.lumina.svc.cluster.local:8080` | None |

The application Services remain ClusterIP. The Phase 3.3 Ingress exposes only the frontend through an internet-facing ALB; the frontend image's Nginx config proxies `/api/`, `/health/`, and `/ws/` to `backend:8080`. Kubernetes DNS resolves this service name within the namespace. SignalR WebSocket upgrade headers and the long read timeout are preserved.

## Images and ECR

Terraform defines ECR repositories `<name_prefix>-backend` and `<name_prefix>-frontend`; the dev default prefix is `lumina-dev-zsolt`. Root Terraform outputs expose their actual URLs as the `ecr_repository_urls` map (`backend` and `frontend`). The Deployment image values are safe placeholders, not deployable image references. Replace each with the corresponding Terraform output URL and an immutable pushed tag before applying, for example:

```sh
terraform -chdir=infrastructure/terraform/environments/dev output -json ecr_repository_urls
# Set backend/frontend deployment image values to the returned URLs plus :git-<commit-sha>.
```

The worker node role is configured for ECR image pulls. Build and push images only after the AWS infrastructure workflow has been approved and completed. Qdrant and Ollama use the public upstream images already used/anticipated by the project; pin and review versions as part of the release process rather than relying indefinitely on `latest`.

## Configuration and secrets

`config/configmap.yaml` supplies non-sensitive backend settings, including in-cluster Qdrant and Ollama URLs. The selected embedding model is `embeddinggemma-2:270m`, matching the existing appsettings and ConfigMap; the Ollama init container downloads that model before the server container starts. This explicit model identifier is retained because it is the repository's current configuration and the requested 270m variant.

`config/secrets.example.yaml` is a template only. Create `lumina-app-secrets` through a protected secret workflow with `Jwt__Key` (at least 32 characters) and `Gemini__ApiKey`. Do not apply the example or commit populated credentials. For example, use the secure file workflow documented below:

```sh
kubectl -n lumina create secret generic lumina-app-secrets \
  --from-file=Jwt__Key=/secure/path/jwt-key \
  --from-file=Gemini__ApiKey=/secure/path/gemini-api-key
```

Production startup rejects `AllowedHosts: "*"`. The ConfigMap permits the placeholder `lumina.example.com`, the in-cluster backend/frontend service names, and localhost. Replace the placeholder with the approved hostname in both ConfigMap and Ingress before deployment. Browser traffic uses the frontend and same-origin Nginx proxy; CORS allowed origins remain empty as in the app's default configuration.

## Startup and dependencies

Qdrant and Ollama start independently. Backend startup applies SQLite migrations and recovers pending indexing work; its `/health/ready` check requires both SQLite connectivity and Qdrant health, so it stays unready until Qdrant is available. Ollama is not part of backend readiness, and the backend can start while it is temporarily unavailable; embedding operations will fail until Ollama is reachable. Kubernetes does not impose Compose `depends_on` ordering. The frontend can start before the backend, while requests begin succeeding once the backend Service has a ready endpoint.

Ollama's init container starts a temporary local Ollama server, pulls `embeddinggemma-2:270m`, and stores model files on the 5Gi EBS claim. On pod replacement in the same claim, already downloaded files are reused. The claim is single-writer and AZ-bound like the other EBS volumes. Model download needs worker egress to the Ollama registry; a failed pull keeps the pod in init and requires resolving the image/network/registry issue. The official Ollama Docker setup uses port 11434 and `/root/.ollama` for its persistent model volume.

## Storage

The backend claim keeps `lumina.db`, SQLite WAL/sidecar files, and document files together under `/app/data`. Qdrant uses its existing 20Gi claim at `/qdrant/storage`. Ollama adds a 5Gi claim for model files. All three use the existing encrypted gp3 `lumina-ebs-gp3` StorageClass with `WaitForFirstConsumer` and `Retain`. The EBS CSI driver and its IAM permissions must work before claims can bind. Retained volumes require deliberate cleanup, and claims may bind to different Availability Zones; each consuming pod must schedule in its volume's AZ.

## Resource starting estimates

Requests total approximately **2.3Gi memory and 1.05 CPU cores** for the four long-running containers. Limits total approximately **4.6Gi memory and 3.75 CPU cores**. The Ollama init container requests 256Mi/250m and is limited to 512Mi/1 CPU while it downloads the model. Requests drive scheduling; limits are per-container ceilings, not reserved capacity.

| Workload | Requests (CPU, memory) | Limits (CPU, memory) |
| --- | --- | --- |
| Qdrant | 250m, 512Mi | 1, 1Gi |
| Ollama | 500m, 1Gi | 1500m, 2Gi |
| Backend | 250m, 768Mi | 1, 1536Mi |
| Frontend | 50m, 64Mi | 250m, 128Mi |

Two `t3.medium` nodes provide 4GiB RAM and 2 vCPU each before the OS, kubelet, EKS add-ons, and other system pods. The aggregate application requests leave headroom, but requests do not guarantee that each individual node can fit every placement. The backend and Ollama together request about 1.75Gi and 750m, so they fit on one node by request; the Qdrant and frontend requests can fit on the other. Actual allocatable resources and system pod placement must be checked after cluster creation. The 2Gi Ollama ceiling leaves room for the current small embedding model and runtime, but CPU-only latency and memory use under real embedding load are uncertain. These are initial values, not measured capacity; monitor memory, CPU throttling, restarts, and pending scheduling before adjusting. No HPA is configured.

## Health checks

- Qdrant uses its documented `/healthz` endpoint for startup, readiness, and liveness checks.
- Ollama uses `/api/tags` to verify its HTTP server is responding. Model download completes in the init container before the main container starts.
- Backend startup/liveness use the anonymous `/health/live` endpoint. Readiness uses `/health/ready`, which verifies SQLite and Qdrant.
- Frontend Nginx uses `/` for readiness and liveness; the SPA serves `index.html` at that path.

Probe delays and thresholds are deliberately tolerant of initial startup. If backend database migration exceeds the startup window, increase the startup probe threshold based on observed migration time.

## External access: ALB and HTTPS (Phase 3.3)

The traffic path is **Internet → internet-facing ALB → frontend ClusterIP Service (`frontend:8080`) → Nginx → backend ClusterIP Service (`backend:8080`)**. The ALB does not route directly to the backend. Qdrant and Ollama remain ClusterIP-only. `ingress/ingress.yaml` is a Kubernetes Ingress; the AWS Load Balancer Controller watches it and creates/configures the AWS ALB, listeners, target group, and security group. Terraform owns the VPC, subnets, EKS, IAM roles/policies, and Pod Identity association; Kubernetes owns the Ingress and controller objects. The ALB itself is created by the controller in response to the Ingress.

The Ingress uses class `alb`, scheme `internet-facing`, IP targets, listener ports 80 and 443, and `ssl-redirect: "443"`. Its only route is `/` to the existing `frontend` Service on port 8080. The ALB health check uses HTTP `/` on the target traffic port and expects 200. The configured idle timeout is 3600 seconds to match Nginx's long SignalR read timeout; SignalR WebSocket upgrade headers and HTTP/1.1 proxying remain enabled in Nginx. The ALB supports WebSockets over its HTTP(S) listeners.

TLS terminates at the ALB. Traffic from the ALB to Nginx and from Nginx to the backend is HTTP inside the VPC/cluster. The ALB redirects HTTP requests to HTTPS. The frontend uses relative API and hub URLs, so browser requests and WebSocket upgrades remain same-origin (HTTPS/WSS at the browser). Nginx now preserves the ALB-provided `X-Forwarded-Proto` when proxying and falls back to its received scheme for local/direct HTTP requests. The current ASP.NET app does not register forwarded-header middleware and has no scheme-dependent URL generation; do not configure backend HTTPS redirection or scheme-sensitive URL generation until the app is updated to trust and process proxy headers safely. No backend is externally routed.

### AWS Load Balancer Controller installation

The Terraform configuration already installs the EKS Pod Identity Agent and associates roles for the VPC CNI and EBS CSI driver. It does **not** define the AWS Load Balancer Controller IAM policy, IAM role, or Pod Identity association. Before controller installation, add these Terraform resources:

1. Add the official IAM policy for the selected controller release as a customer-managed policy (review/scoping it to this VPC and cluster where practical).
2. Add a controller IAM role trusted by `pods.eks.amazonaws.com` for EKS Pod Identity. Constrain its trust with the `kubernetes-namespace=kube-system` and `kubernetes-service-account=aws-load-balancer-controller` request tags.
3. Attach the policy and expose the role ARN from the IAM module.
4. Add an EKS Pod Identity association for `kube-system/aws-load-balancer-controller` in the EKS module and wire the role ARN from the dev environment. The Pod Identity Agent is already present in Terraform.

No static AWS credentials or worker-node IAM permissions should be used for this controller. The IAM policy must include the EC2/ELB permissions from the matching official release, including security-group rule management. Terraform currently has no ALB-specific security-group rules. The controller creates an ALB security group for inbound ports 80/443 and manages the target ingress rules needed for IP targets; keep node/pod ingress scoped to the controller-managed ALB security group, not public CIDRs. The public listener is intentionally open to `0.0.0.0/0`; private worker subnets have no direct inbound internet route.

Use the official AWS Load Balancer Controller **v3.7.0** static release manifest as a pinned starting point. It is published with CRDs/RBAC and the controller Deployment, so do not assemble a partial controller install by hand. The cluster's configured Kubernetes version is 1.37; confirm compatibility again when the EKS version is finalized and before installation. Follow the official static-manifest instructions to download the matching `v3_7_0_full.yaml`, set its `--cluster-name` argument to the Terraform EKS cluster name, and use the included `kube-system/aws-load-balancer-controller` ServiceAccount name that matches the Pod Identity association. Apply the IAM/association prerequisites first, then the full manifest. No Helm dependency is introduced. The controller must be installed in `kube-system`, outside the application namespace. [AWS LBC release manifest instructions](https://github.com/kubernetes-sigs/aws-load-balancer-controller/blob/main/docs/deploy/installation.md), [EKS Pod Identity setup](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)

The upstream release artifacts and IAM policy are versioned; retrieve and review them during the later cluster installation, not in this workload change:

```sh
curl -fL -o v3_7_0_full.yaml \
  https://github.com/kubernetes-sigs/aws-load-balancer-controller/releases/download/v3.7.0/v3_7_0_full.yaml
curl -fL -o lbc-iam-policy.json \
  https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v3.7.0/docs/install/iam_policy.json
# Edit --cluster-name in the downloaded manifest, then apply only after the
# Terraform IAM role and Pod Identity association are ready.
```

### Subnets, ACM, DNS, and security

Terraform's public subnets have `kubernetes.io/role/elb=1` and an Internet Gateway route; the private subnets have `kubernetes.io/role/internal-elb=1` and the workers use the private subnet IDs. The public role tags allow the controller to auto-discover public subnets for an internet-facing ALB. Subnets do not currently have `kubernetes.io/cluster/<cluster-name>` tags. Modern controller releases can discover by role tag without that cluster tag, but adding the cluster ownership tag (`shared`) in Terraform is a useful explicit ownership signal; do not add it manually to AWS. The ALB requires at least two eligible public subnets in distinct Availability Zones with enough free IP addresses. [LBC subnet discovery requirements](https://kubernetes-sigs.github.io/aws-load-balancer-controller/v2.16/deploy/subnet_discovery/)

Replace `REPLACE_WITH_ACM_CERTIFICATE_ARN` with an ACM certificate ARN and replace `lumina.example.com` with the real hostname. The certificate must be in the same AWS Region as the ALB, cover that hostname, and be validated before the listener can use it. This repository creates neither the certificate nor DNS records.

After the ALB is provisioned, retrieve its DNS name and create a DNS record for the hostname. In Route 53, create an **A Alias** record (and AAAA Alias if IPv6 is configured) targeting the ALB in the same account/region. With another DNS provider, create the provider's supported ALIAS/ANAME or CNAME record to the ALB DNS name; a CNAME cannot be used at a zone apex. Do not pin the ALB's changing IP addresses. No DNS automation is added.

Security exposure is limited to the public ALB listeners on 80/443 and the frontend target port 8080 behind the controller-managed security-group rules. The backend, Qdrant, and Ollama Services remain ClusterIP. EKS API access and SSH are not routed through the ALB. No Terraform security-group changes are present yet; before provisioning, confirm the LBC IAM permissions let it manage the target rules and that existing EKS/node security groups do not block ALB-to-pod traffic. Do not add public 8080 rules to worker or pod security groups.

## Deploy later

These are example commands only; they have not been run. First make the cluster context explicit and verify it is the intended EKS cluster. Populate Secrets and replace image placeholders. Then apply foundation and workloads in dependency order:

```sh
kubectl apply -f infrastructure/kubernetes/namespace.yaml
kubectl apply -f infrastructure/kubernetes/config/configmap.yaml
# Create lumina-app-secrets using the protected workflow above.
kubectl apply -f infrastructure/kubernetes/storage/storage-class.yaml
kubectl apply -f infrastructure/kubernetes/storage/persistent-volume-claims.yaml
kubectl apply -f infrastructure/kubernetes/qdrant/
kubectl apply -f infrastructure/kubernetes/ollama/
kubectl apply -f infrastructure/kubernetes/backend/
kubectl apply -f infrastructure/kubernetes/frontend/
# Install the pinned AWS Load Balancer Controller after its IAM role and
# Pod Identity association are ready; see the controller section above.
kubectl apply -f infrastructure/kubernetes/ingress/ingress.yaml
```

Check rollout and endpoints after deployment:

```sh
kubectl -n lumina get deployments,pods,services,pvc
kubectl -n lumina rollout status deployment/qdrant
kubectl -n lumina rollout status deployment/ollama
kubectl -n lumina rollout status deployment/backend
kubectl -n lumina rollout status deployment/frontend
```

## Local validation and known limits

Parse every YAML document offline and review selectors, ports, probes, image placeholders, PVC references, Ingress annotations, and Service backend references before deployment. For example:

```sh
python -c 'import yaml, pathlib; [list(yaml.safe_load_all(p.read_text())) for p in pathlib.Path("infrastructure/kubernetes").rglob("*.yaml")]'
```

No live cluster is needed for that syntax check. `kubectl apply --dry-run=client` can still require API discovery depending on the installed kubectl context; do not use `kubectl apply` against a live cluster for local validation.

Outstanding deployment decisions: EKS and ECR must exist; backend/frontend image tags must be pushed and substituted; production JWT/Gemini secrets must be delivered securely; add the LBC IAM policy/role/Pod Identity association in Terraform; confirm controller/EKS version compatibility; provide the real hostname and validated ACM certificate; create its DNS record after ALB provisioning; and confirm node security groups allow controller-managed ALB-to-pod traffic. This phase does not add monitoring, WAF, external DNS automation, or autoscaling.
