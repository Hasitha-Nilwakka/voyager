# Reviewer demonstration guide

This is the short review-day companion to the full Voyager live-demo script. It
uses the same terminology, evidence, safety rules and demonstration order.

## Status and safety

The project has 72 mandatory criteria:

- 58 are implemented and were tested before the environment was hibernated.
- 14 are implemented but require live testing after restoration.

After restoration, recheck every claim that depends on live pods, endpoints,
certificates, dashboards or pipelines. Never display Secret values, recovery
codes, tokens or unmasked GitLab variables. Secret names, metadata,
`SecretSynced=True`, application health and pod readiness are sufficient
evidence.

## Terms to explain in plain language

- **Container:** an application packaged with its runtime and dependencies.
- **Worker/node:** a virtual machine that runs Kubernetes workloads.
- **Node pool:** workers grouped by machine size and purpose.
- **Spot worker:** a discounted test virtual machine that Google may reclaim.
- **Zone:** one independently operated data-centre area inside a cloud region.
- **Zonal:** running in one availability zone; cheaper, but less resilient.
- **Regional/HA:** redundant capacity across zones so one zone can fail without
  stopping production.
- **Helm:** reusable templates for Kubernetes resources.
- **Argo CD/GitOps:** Argo CD continually makes the cluster match the desired
  configuration stored in Git.
- **IAM:** rules defining who or what may perform an action.
- **Service account:** a non-human identity used by software.
- **TLS:** encryption and server authentication using a certificate.
- **DNS:** translation from a human-readable hostname to a service address.
- **CI/CD:** automated testing, building and controlled delivery triggered by
  Git changes.
- **PITR:** point-in-time recovery, which restores a database to a chosen moment
  by replaying transaction logs.

## Prepare the terminals

Run these commands only after restoration has completed.

### Repository and fixed values

```bash
cd /Users/hasithanilwakka/projects/koodsisu/DevOps/voyager

export ORG_ID="194953681195"
export BILLING_ACCOUNT="0132F7-4619E6-874131"
export SHARED_PROJECT="hasitha-voyager-shared-681195"
export TEST_PROJECT="hasitha-voyager-test-681195"
export PROD_PROJECT="hasitha-voyager-prod-681195"
export REGION="europe-north1"
export GCP_TEST_PROJECT_ID="$TEST_PROJECT"
export GCP_PROD_PROJECT_ID="$PROD_PROJECT"

./scripts/validate-project.sh
git status --short
git log --oneline -10
```

The project validator checks common secret patterns and repository structure.
It does not print credentials.

### Landing zone and shared resources

```bash
gcloud organizations describe "$ORG_ID"
gcloud projects list --filter="projectId:hasitha-voyager-*"
gcloud billing budgets list --billing-account="$BILLING_ACCOUNT"
gcloud storage buckets describe gs://hasitha-voyager-tfstate-681195
gcloud artifacts docker images list \
  "${REGION}-docker.pkg.dev/${SHARED_PROJECT}/voyager-images" \
  --include-tags
```

### Test cluster

```bash
./scripts/get-cluster-credentials.sh test
kubectl get nodes -L cloud.google.com/gke-nodepool,topology.kubernetes.io/zone
kubectl get pods -A -o wide
kubectl get service,ingress -A
kubectl get applications -n argocd
kubectl get externalsecret,secretstore,clustersecretstore -A
kubectl get prometheusrule -A
```

### Production cluster

```bash
./scripts/get-cluster-credentials.sh prod
kubectl get nodes -L cloud.google.com/gke-nodepool,topology.kubernetes.io/zone
kubectl get pods -A -o wide
kubectl get service,ingress -A
kubectl get applications -n argocd
kubectl get externalsecret,secretstore,clustersecretstore -A
```

### GCP infrastructure

```bash
gcloud compute networks list --project="$TEST_PROJECT"
gcloud compute networks subnets list --project="$TEST_PROJECT"
gcloud compute firewall-rules list --project="$TEST_PROJECT"
gcloud compute routers nats list \
  --router=voyager-test-router --region="$REGION" --project="$TEST_PROJECT"

gcloud container clusters describe voyager-test-gke \
  --location=europe-north1-a --project="$TEST_PROJECT"
gcloud container clusters describe voyager-prod-gke \
  --region="$REGION" --project="$PROD_PROJECT"

gcloud sql instances describe voyager-test-postgres --project="$TEST_PROJECT"
gcloud sql instances describe voyager-prod-postgres --project="$PROD_PROJECT"

gcloud dns managed-zones list --project="$TEST_PROJECT"
gcloud dns managed-zones list --project="$PROD_PROJECT"
gcloud certificate-manager certificates list \
  --location=global --project="$TEST_PROJECT"
gcloud certificate-manager certificates list \
  --location=global --project="$PROD_PROJECT"

gcloud privateca roots describe voyager-test-private \
  --pool=voyager-test-private \
  --location="$REGION" \
  --project="$TEST_PROJECT"
gcloud privateca roots describe voyager-prod-private \
  --pool=voyager-prod-private \
  --location="$REGION" \
  --project="$PROD_PROJECT"
```

The private CAs were deleted during hibernation to stop their hourly cost. They
must be undeleted and enabled before the review and before their August 30,
2026 recovery deadline.

### Public endpoints and DNS

```bash
dig NS hasitha-voyager.website +short
dig NS test-public.hasitha-voyager.website +short
dig frontend.test-public.hasitha-voyager.website +short
dig www.hasitha-voyager.website +short

curl -I https://frontend.test-public.hasitha-voyager.website
curl -I https://www.hasitha-voyager.website
```

## 1. Repository, architecture and cost controls

Show `README.md`, the architecture diagram and the separation between:

- bootstrap and shared Terraform roots;
- the reusable environment module and test/production inputs;
- application Helm charts and environment values;
- the Argo CD app-of-apps chart and platform values.

Explain that Terraform is Infrastructure as Code: reviewed files describe the
cloud resources so the environments can be reproduced instead of being rebuilt
manually. GCP was selected from the earlier Cloud Cartographer analysis for its
Finland region, GKE characteristics and integrated managed services. Helm and
PostgreSQL preserve application portability.

For cost controls, show:

- smaller Spot workers and a zonal database in test;
- regional HA only in production;
- 7-day test and 30-day production log retention;
- Artifact Registry cleanup and Terraform-state versioning;
- budget thresholds at 25, 50, 75 and 100 percent;
- the policy of destroying expensive environments outside review periods.

## 2. Identity, projects and least privilege

Show the organization, separate test/production/shared projects, administrator
identity and MFA without exposing recovery material. Explain that a recovery or
super-administrator identity is reserved for emergencies; everyday work uses a
separate MFA-protected administrator.

Show the individual workload service accounts. GitLab uses Workload Identity
Federation instead of a downloaded service-account key. GKE node identities
receive repository-reader access at the shared registry.

External DNS has project-level `roles/dns.admin` inside its own environment
project. Its `domainFilters` setting restricts the controller to the
environment's public domain, while project separation prevents test from
accessing production. Do not describe this as zone-level IAM.

## 3. Network, GKE and database

Show the VPC, private CIDRs, subnet, firewall rules and Cloud NAT. Explain that
Cloud Router holds the Cloud NAT control-plane configuration; packets do not
pass through a router appliance. Cloud NAT lets private nodes initiate outbound
connections and receive replies without accepting unsolicited internet
connections.

In Kubernetes, point out:

- Standard GKE rather than Autopilot;
- private nodes and private control-plane access through the authenticated DNS
  endpoint;
- the `main`, `tools` and `monitoring` pools;
- replaceable Spot workers in test;
- production pools spread across two zones;
- the regional production control plane.

For Cloud SQL, show the private address, encryption, daily backups and PITR.
Test is zonal with 7 backups and 1 day of transaction logs. Production is
regional HA with 30 backups and 7 days of transaction logs.

## 4. DNS, certificates and load balancers

Show public and private Cloud DNS zones. Namecheap is the registrar; Cloud DNS
is authoritative. The production public zone delegates
`test-public.hasitha-voyager.website` to the test project's name servers.

Voyager deliberately contains two public-certificate integrations:

- Terraform creates the Certificate Manager wildcard certificate required by
  the cloud infrastructure design.
- The live GKE Ingress uses Kubernetes `ManagedCertificate` resources because
  GKE Ingress does not attach Certificate Manager certificates directly.

The private wildcard certificate is issued through cert-manager, Google CAS
Issuer and the restored private CA. A normal laptop will not trust it unless
the private root CA is installed.

Show the external application load balancer and Grafana's internal load
balancer. Production shares one application Ingress and one managed certificate
for `api.hasitha-voyager.website` and `www.hasitha-voyager.website`. The backend
chart owns that Ingress and routes the `www` additional host to the frontend
Service. This avoids a second external load balancer and duplicate certificate
resource. The frontend production values correctly have `ingress.enabled:
false`.

## 5. Argo CD, secrets and automatic DNS

Show the root Application, child Applications, sync waves and Synced/Healthy
status. Explain that GitLab performs tests, builds and approvals, while Argo CD
continuously reconciles the cluster from Git.

Show the ClusterSecretStore and ExternalSecrets. Secret Manager holds the
database and monitoring values; External Secrets creates Kubernetes Secrets at
runtime. Show only status and metadata.

For the automatic DNS demonstration, add
`dnstest.test-public.hasitha-voyager.website` to all three locations in the test
frontend values:

1. `ingress.hosts`;
2. the External DNS hostname annotation;
3. `ingress.managedCertificate.domains`.

Commit and sync, then show:

```bash
kubectl logs -n external-dns deployment/external-dns --follow
gcloud dns record-sets list \
  --zone=voyager-test-public --project="$TEST_PROJECT"
dig dnstest.test-public.hasitha-voyager.website +short
```

Remove the hostname afterward and verify that `policy: sync` removes the DNS
record.

## 6. Monitoring, logs and application

Show Prometheus, Loki and Google Cloud Monitoring as Grafana data sources. Loki
uses the environment log bucket as its durable object storage; it is not a
separate archive. Lifecycle rules expire old logs.

Open the four provisioned dashboards:

- Kubernetes: Ready pod count and node CPU;
- PostgreSQL: exporter availability and database size;
- Cloud SQL: provider CPU utilization and disk bytes used;
- Application logs: frontend and backend logs from `sample-app`.

Register, log in and log out through production, then show the resulting Loki
entries. Trigger `VoyagerTestAlert` by changing only `vector(0)` to `vector(1)`,
verify the ntfy notification, and immediately restore `vector(0)`.

## 7. CI/CD, controlled failure and rollback

Show `.gitlab-ci.yml` and the successful pipeline. Explain accurately that it:

- tests the Go backend;
- validates and renders Helm charts;
- checks formatting across every Terraform file and runs `terraform validate`
  for the bootstrap Terraform root;
- builds immutable frontend/backend images tagged with the commit SHA;
- deploys automatically to test from `main`;
- pauses for protected manual production approval;
- verifies Argo CD application health.

For the required failure demonstration, do not use a review branch: deployment
jobs run only on the default branch. Do not use only an invalid image tag: the
pipeline replaces test tags with the newly built commit SHA.

Instead, make a controlled test-only misconfiguration on `main`, such as an
invalid backend image repository or invalid Argo CD application path. Show the
test deployment job failing because Argo CD does not become Healthy. Immediately
push a corrective commit and confirm the following pipeline is green. Never do
this in production or leave invalid desired state on `main`.

For rollback, run the protected `rollback_prod` job with
`ROLLBACK_IMAGE_TAG=<previous-sha>`. Show that only the production Helm image
values changed, application source was not reverted, and
`verify_rollback_prod` waited until both applications became Healthy.

## Optional Extra criteria

These are outside the 72 mandatory statuses:

- Self-managed GitLab was not selected; GitLab.com avoids unnecessary cost and
  maintenance for this short-lived project.
- A dedicated VPN was not implemented; private GKE administration uses the
  authenticated GKE DNS endpoint.
- Public/private DNS, private nodes, Workload Identity, NetworkPolicy, pod
  security contexts, Binary Authorization, HA, backups and PITR can be shown as
  additional security and resilience work.
- Automation, traceability, operations, review and cleanup documentation can be
  presented if the reviewer awards Extra points.

## Review-day order

1. Start the temporary DNS and alert demonstrations.
2. While they reconcile, show architecture, projects, IAM, budgets and
   Terraform.
3. Show registry, VPC, NAT, load balancers, GKE pools and namespaces.
4. Show DNS, TLS, Cloud SQL, backups and External Secrets.
5. Return to DNS and Alertmanager and capture the completed results.
6. Show Grafana dashboards and generate application logs with
   registration/login/logout.
7. Show the successful pipeline, immutable images and manual approval.
8. Perform and repair the controlled test failure.
9. Perform the immutable-image rollback.
10. Confirm both environments are Healthy, then destroy them after the review
    has been accepted.

## Final evidence checklist

- [ ] Both clusters Ready and all Argo applications Synced/Healthy
- [ ] Public and private certificate evidence captured
- [ ] Correct node-pool placement captured
- [ ] Internal and external load balancers captured
- [ ] External DNS `dnstest` creation captured
- [ ] ntfy alert captured and rule restored to `vector(0)`
- [ ] Kubernetes, PostgreSQL and application-log dashboards captured
- [ ] Production registration, login and logout completed
- [ ] Controlled GitLab/Argo CD failure captured and corrected
- [ ] Rollback to a previous immutable image captured
- [ ] Final Healthy state captured
- [ ] Destruction plans reviewed and applied after acceptance
