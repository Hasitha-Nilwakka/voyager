# Mandatory criteria traceability

| Criterion | Implementation | Live evidence |
| --- | --- | --- |
| README, structure, diagram | `README.md`, monorepo directories, Mermaid architecture | Open repository |
| Provider and cost reasoning | `DESCRIPTION.md`, README cost controls | Explain GCP choice and tradeoffs |
| Admin user, MFA, least privilege | Landing-zone runbook and dedicated IAM service accounts | GCP IAM and MFA screens |
| Shared/test/prod separation | Bootstrap creates three projects | Resource Manager |
| Billing alerts | Four budget thresholds per project | Billing Budgets |
| Terraform and remote state | Bootstrap/shared/test/prod roots and GCS backend | State bucket/versioning |
| Terraform only bootstraps Argo CD | Only `helm_release.argocd` exists | Search plan/config |
| Domain and registries | Cloud DNS zones; shared private Artifact Registry | DNS and image list |
| VPC, private ranges, firewall, NAT | Reusable environment module | VPC, subnet, firewall, router |
| Internal/external load balancers | GKE ingress and internal Grafana service | Forwarding rules |
| Three GKE pools and placement | `main`, `tools`, `monitoring`; selectors/tolerations | `kubectl get pods -A -o wide` |
| Namespaces | Dedicated tool namespaces and `sample-app` | `kubectl get ns,pods -A` |
| Production HA | Regional GKE, every pool configured in two zones, regional Cloud SQL, multiple app/monitor replicas | GKE/SQL descriptions |
| Standard private GKE | GKE Standard private-cluster module | Cluster mode and node addresses |
| Public/private DNS and TLS | Cloud DNS, Certificate Manager, Private CA/CAS Issuer | DNS and certificate consoles |
| Log bucket | Encrypted private GCS bucket with lifecycle | Storage console |
| Managed private PostgreSQL | Cloud SQL private IP, TLS, backups, PITR | SQL console |
| Argo CD app-of-apps | Root Application creates child Applications | Argo CD tree |
| External Secrets | Helm app, ClusterSecretStore, app/exporter/admin secrets | ExternalSecret status |
| No sensitive Git data | `.gitignore`, Secret Manager, Workload Identity | Repository scan |
| External DNS | Helm app with Cloud DNS identity and ingress sources | Add a demo hostname |
| Prometheus/exporter/alerts | Helm apps, ServiceMonitor, PrometheusRule, Alertmanager receiver | Fire test alert |
| Loki, Alloy, Grafana | Pinned Helm apps and provisioned data sources | Pods and Grafana |
| Three required dashboards | Platform dashboard ConfigMaps | Grafana UI |
| Reusable app charts | One chart per service, test/prod values only | Compare chart templates |
| Public production frontend | `www.hasitha-voyager.website` production values | Register/login/logout |
| GitLab CI image build | Workload-federated build/push job | Pipeline and registry |
| Test auto/prod manual | `main` rules, dependency chain, protected manual job | Pipeline graph |
| Deployment feedback | Argo CD refresh/sync/wait with failing exit status | Controlled failure |
| Rollback without source revert | Manual immutable-tag rollback job | Run with previous tag |

Items in the "Live evidence" column require real GCP/GitLab resources and cannot
be proven by repository files alone.
