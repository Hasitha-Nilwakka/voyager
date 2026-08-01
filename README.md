# Voyager

Voyager is the implementation phase of Cloud Cartographer. It migrates the
provided React, Go, and PostgreSQL application to Google Cloud using GKE,
Cloud SQL, GitLab CI, Helm, and Argo CD. The design deliberately separates
shared, test, and production resources and keeps environment differences in
Terraform and Helm values.

The repository contains a deployable infrastructure definition. Creating the
real resources still requires a GCP organization or three existing projects, a
billing account, a registered domain, GitLab CI variables, and an operator
authenticated with `gcloud`.

## Architecture

```mermaid
flowchart TB
    User["Internet user"] --> GLB["GKE external HTTPS load balancer"]
    GLB --> FE["Frontend - sample-app namespace"]
    FE --> BE["Backend - sample-app namespace"]
    BE --> SQL[("Private Cloud SQL PostgreSQL")]

    subgraph Shared["Shared GCP project"]
        GAR["Artifact Registry<br/>frontend and backend images"]
        TFState["Encrypted Terraform state bucket"]
    end

    subgraph Environment["Test or production GCP project"]
        DNS["Cloud DNS<br/>public and private zones"]
        SM["Secret Manager"]
        Logs["Encrypted log archive bucket"]
        NAT["Cloud NAT"]

        subgraph GKE["Private standard GKE cluster"]
            Main["main node pool<br/>frontend + backend"]
            Tools["tools node pool<br/>Argo CD + External DNS + External Secrets"]
            Monitoring["monitoring node pool<br/>Prometheus + Loki + Alloy + Grafana"]
        end
    end

    GitLab["GitLab CI"] -->|"build and push"| GAR
    GitLab -->|"sync and wait"| Argo["Argo CD"]
    Argo --> GKE
    GAR --> GKE
    SM -->|"External Secrets"| BE
    Prom["Prometheus + postgres exporter"] --> Grafana["Grafana"]
    Loki["Loki"] --> Grafana
    Alloy["Grafana Alloy"] --> Loki
    SQL --> Prom
    GKE --> NAT
    Loki --> Logs
    DNS --> GLB
```

Production uses a regional GKE control plane, each node pool across two zones,
a regional Cloud SQL instance, and longer backup retention. Two zones are the
smallest topology that satisfies the mandatory multi-zone requirement. Test
uses a zonal control plane, smaller Spot nodes, and short retention to control
cost. Both use private GKE nodes, private Cloud SQL, least-privilege workload
identities, encrypted storage, lifecycle policies, and Cloud NAT for controlled
outbound access.

## Repository layout

```text
argocd/                    App-of-apps chart and environment values
docs/                      Design decisions, reviewer guide, and traceability
platform/                  Helm values and dashboards for cluster tools
sample-app-main/backend/   Go API, container, and reusable backend chart
sample-app-main/frontend/  React UI, container, and reusable frontend chart
scripts/                   Static validation and operator helpers
terraform/bootstrap/       State bucket and billing budgets
terraform/shared/          Shared Artifact Registry and access
terraform/modules/         Reusable GCP environment module
terraform/test/            Test inputs only
terraform/prod/            Production inputs only
.gitlab-ci.yml              Build, GitOps deployment, approval, and rollback
```

## Prerequisites

- A GCP organization, billing account, and separate shared/test/prod projects
- A registered root domain delegated to Cloud DNS
- Terraform 1.8+, `gcloud`, Helm 3.14+, `kubectl`, Docker, Go 1.24, and Node 22
- A GitLab project with protected `main` and protected production environment
- GCP Workload Identity Federation for GitLab CI; do not store service-account
  keys in GitLab or this repository

## Deployment order

1. Copy each `terraform.tfvars.example` to an untracked
   `terraform.tfvars` and replace every `REPLACE_ME`.
2. Initialize `terraform/bootstrap` with `-backend=false`, apply it once to
   create the remote state bucket and budget alerts, then reinitialize with
   `-migrate-state` and `backend.hcl`.
3. Initialize and apply `terraform/test`, then `terraform/prod`. This creates
   the two GKE node service accounts.
4. Initialize and apply `terraform/shared`, including Artifact Registry reader
   access for those two existing node service accounts.
5. Authenticate to each private GKE control plane with the DNS endpoint and
   confirm the Terraform-installed Argo CD release is Ready.
6. Replace project, domain, repository, workload identity, and bucket
   placeholders in `argocd/test-values.yaml` and `argocd/prod-values.yaml`.
7. Apply the root Application from `argocd/root-test.yaml` and
   `argocd/root-prod.yaml`. Argo CD installs every other Helm chart.
8. Configure the protected GitLab variables described in
   [docs/operations.md](docs/operations.md), then push to `main`.

Typical commands are documented rather than hidden in automation:

```bash
./scripts/validate-project.sh
./scripts/get-cluster-credentials.sh test
kubectl get pods -A -o wide
```

## CI/CD behavior

Every commit runs backend tests and validates Terraform and Helm. A `main`
commit builds both images and pushes immutable commit tags to the shared
Artifact Registry. The pipeline updates only the test image values, asks Argo CD
to refresh, diff, sync, and wait, and fails if reconciliation is not Healthy.
Production promotion is a protected manual job that depends on the successful
test deployment. A separate protected manual rollback job invokes Argo CD's
revision history; it never rewrites application source.

## Monitoring and alerts

Argo CD installs kube-prometheus-stack (Prometheus, Alertmanager, and Grafana),
postgres-exporter, Loki, and Grafana Alloy on the monitoring pool. Grafana
provisions Prometheus, Loki, and Google Cloud Monitoring data sources plus four
review dashboards: Kubernetes health, PostgreSQL exporter health, Cloud SQL
provider metrics, and sample application logs. Alertmanager reads its receiver
URL from Secret Manager through External Secrets.

## Cost controls

- Small test node pools, one node per pool, and a zonal test control plane
- Six production workers across two zones instead of nine across three
- A one-vCPU regional production database, scaled up only if testing requires it
- Autoscaling with explicit maximums instead of permanently large pools
- Regional HA only where production needs it
- Seven-day test backups versus thirty-day production backups
- Seven-day test log retention versus thirty-day production retention
- Artifact Registry and storage lifecycle deletion
- Billing alerts at 25, 50, 75, and 100 percent
- Test and production are deployed only while configuring or demonstrating the
  project, then destroyed using the reviewed Terraform destroy plans documented
  in [docs/operations.md](docs/operations.md)

## Security

Root users are reserved for account recovery. Human administration uses
separate MFA-protected identities; workloads use dedicated service accounts.
GKE nodes and Cloud SQL have no public IPs. Secrets are stored in Secret
Manager and synchronized at runtime. Workload Identity replaces static cloud
keys. Network policies, restricted pod security contexts, shielded nodes,
private DNS, TLS, encryption, backups, and deletion protection reduce both
blast radius and recovery risk.

## Review

Use [docs/review-guide.md](docs/review-guide.md) for the live demonstration,
[docs/voyager-live-demo-script.md](docs/voyager-live-demo-script.md) for the
criterion-by-criterion speaking script and command checklist,
[docs/requirements-traceability.md](docs/requirements-traceability.md) for the
mandatory checklist, and [docs/operations.md](docs/operations.md) for setup,
rollback, backups, DNS demonstrations, and cleanup.
