# Lumina Kubernetes workloads

Standard Kubernetes YAML for the `lumina` namespace. This directory does not create an EKS cluster or AWS resources. Deploy only after the cluster, worker nodes, EBS CSI driver, and ECR images are available.

## Workloads and service discovery

| Workload | Replicas | Service | Internal address | Storage |
| --- | ---: | --- | --- | --- |
| Qdrant | 1 | `qdrant` (ClusterIP, 6333) | `qdrant.lumina.svc.cluster.local:6333` | `lumina-qdrant-data`, mounted at `/qdrant/storage` |
| Ollama | 1 | `ollama` (ClusterIP, 11434) | `ollama.lumina.svc.cluster.local:11434` | `lumina-ollama-models`, mounted at `/root/.ollama` |
| Backend | 1 | `backend` (ClusterIP, 8080) | `backend.lumina.svc.cluster.local:8080` | `lumina-backend-data`, mounted at `/app/data` |
| Frontend | 1 | `frontend` (ClusterIP, 8080) | `frontend.lumina.svc.cluster.local:8080` | None |

Services are internal only. There is no Ingress, LoadBalancer, or public app endpoint in this phase. The frontend image's Nginx config proxies `/api/`, `/health/`, and `/ws/` to `backend:8080`; Kubernetes DNS resolves this service name within the namespace. Existing SignalR WebSocket upgrade headers and the long read timeout are preserved. No Nginx or application source change was needed.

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

Production startup rejects `AllowedHosts: "*"`. The ConfigMap currently permits the in-cluster backend/frontend service names and localhost, which supports this internal-only phase. Add the eventual approved host name before configuring external access. Browser traffic uses the frontend and same-origin Nginx proxy; CORS allowed origins currently remain empty as in the app's default configuration.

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

Parse every YAML document offline and review selectors, ports, probes, image placeholders, and PVC references before deployment. For example:

```sh
python -c 'import yaml, pathlib; [list(yaml.safe_load_all(p.read_text())) for p in pathlib.Path("infrastructure/kubernetes").rglob("*.yaml")]'
```

No live cluster is needed for that syntax check. `kubectl apply --dry-run=client` can still require API discovery depending on the installed kubectl context; do not use `kubectl apply` against a live cluster for local validation.

Outstanding deployment decisions: EKS and ECR must exist; backend/frontend image tags must be pushed and substituted; production JWT/Gemini secrets must be delivered securely; the final permitted host name must be added before external access; confirm node allocatable memory and Ollama CPU performance after the cluster exists. This phase does not add ingress, external load balancing, monitoring, or autoscaling.
