# skillgap-platform: SkillGap on Kubernetes, built with Terraform

Infrastructure as code for [SkillGap](https://github.com/Nino-Prog/skillgap) (a React + FastAPI app). Terraform
creates a Kubernetes cluster with a Gateway API controller and metrics, Kustomize deploys the app with
production defaults, and **every push spins up the whole platform in GitHub Actions, tests it end to end and tears
it down.**

```
                 http://localhost:8080
                          │  (kind port mapping → NodePort 30080)
          ┌───────────────▼────────────────┐
          │ Traefik (Gateway API controller)│  namespace traefik · Helm via Terraform
          └───────┬──────────────────┬─────┘
     HTTPRoute /api/* (prefix strip)  │ HTTPRoute /*
          ┌───────▼───────┐   ┌──────▼───────┐
          │ api (FastAPI) │   │ web (nginx)  │  namespace skillgap · Kustomize
          │ 2–6 pods, HPA │   │ 2 pods       │  PSS "restricted", default-deny NetworkPolicy
          └───────────────┘   └──────────────┘
   metrics-server (HPA)  ·  Gateway API CRDs v1.7  ·  kind: 1 control plane + 1 worker
```

## What's in it
| Layer | Tooling | Details |
|---|---|---|
| Cluster | Terraform (`tehcyx/kind`, `hashicorp/helm`) | kind cluster pinned to Kubernetes 1.37, port mapping to the host, Gateway API standard CRDs, Traefik and metrics-server Helm releases with pinned chart versions |
| Routing | Gateway API (`HTTPRoute`) | `/api/*` → API with `URLRewrite` prefix stripping, `/` → web; no legacy Ingress (ingress-nginx is retired) |
| Workloads | Kustomize base + `dev` / `prod` overlays | rolling updates with zero unavailability, readiness/liveness probes, requests/limits, topology spread, HPA (CPU 70 %, 2–6 pods), PodDisruptionBudget, ConfigMap config |
| Security | Pod Security Standards, NetworkPolicy | namespace enforces **restricted**; non-root, read-only root filesystem, all capabilities dropped, seccomp `RuntimeDefault`, no service-account token; default-deny network policy with only gateway → app and DNS allowed |
| Images | Docker, GHCR | built from the app repo; `dev` loads them into kind, `prod` pins `ghcr.io/nino-prog/skillgap-*` |

## CI (GitHub Actions)
1. **lint:** `terraform fmt -check`, `terraform validate`, and `kubeconform -strict` on both rendered overlays
   (Kubernetes + Gateway API schemas).
2. **e2e:** builds both images from the app repo, `terraform apply` (cluster + platform), `kind load`, `kubectl apply -k`,
   waits for rollouts, then [`scripts/smoke.sh`](scripts/smoke.sh) checks the site, `/api/health` and a real
   `/api/analyze` call **through the Gateway**, and proves the NetworkPolicy blocks a pod outside the gateway
   namespace. Always tears down with `terraform destroy`.
3. Runs weekly too, to catch drift in charts, images and the app.

## Run it yourself (needs Docker, Terraform, kubectl, kind)
```bash
git clone https://github.com/Nino-Prog/skillgap src/skillgap
docker build -t skillgap-api:dev src/skillgap/api && docker build -t skillgap-web:dev src/skillgap/web
terraform -chdir=terraform init && terraform -chdir=terraform apply
kind load docker-image skillgap-api:dev skillgap-web:dev --name skillgap
export KUBECONFIG=$PWD/terraform/kubeconfig
kubectl apply -k k8s/overlays/dev && kubectl -n skillgap rollout status deploy/api
bash scripts/smoke.sh http://localhost:8080        # then open http://localhost:8080
terraform -chdir=terraform destroy
```

## Design notes
- **Why kind + Terraform instead of a cloud cluster?** Zero cost and fully reproducible in CI. The Terraform
  layout separates the cluster resource from the platform add-ons (Helm releases), so swapping `kind_cluster` for
  an EKS/GKE module leaves the rest unchanged; the `prod` overlay already targets registry images.
- **Gateway API over Ingress:** role-oriented (the platform owns the `Gateway`, the app team owns its `HTTPRoute`,
  allowed across namespaces by the listener policy), and the portable successor to Ingress.
- **Least privilege by default:** the restricted Pod Security level is enforced at the namespace, so a manifest
  that drifts from the security settings is rejected at admission, not discovered later.
