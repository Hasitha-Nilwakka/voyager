# Voyager - Live Review Script

## Current evidence classification

This script follows every **mandatory** item in `Voyeger-TestingCriteria.pdf` in
the same order as the official review checklist.

Each criterion has one of these two statuses:

- **Implemented and Tested** - verified from the repository, Terraform output,
  GitLab history, GCP output, or a successful deployment during project work.
  A cloud-dependent item may still need restoration so the reviewer can replay
  the proof; that does not erase the earlier successful test.
- **Implemented but not tested - needs restoration** - the implementation is in
  the repository, but the final live check requires the deleted GKE clusters,
  deleted Private CAs, stopped Cloud SQL instances, or recreated load balancers.

The second status does not mean that the feature must be redesigned. It means
that it must be demonstrated after the review environment is restored.

## How to use this script without getting trapped by follow-up questions

Do not open a large file and say only, "the proof is somewhere here." For every
criterion, follow this order:

1. **Define the technology in plain language.** Assume the listener has never
   worked in DevOps.
2. **Explain why this project needs it.** Connect the technology to a real
   problem instead of repeating its name.
3. **Point to one exact setting or live field.** Use the search phrase provided
   in the criterion. Read the important value aloud.
4. **Explain what that value proves.** A line of code is not evidence until you
   explain its effect.
5. **State the trade-off.** Most review follow-up questions ask what the design
   costs or makes more difficult.

### How to show a Terraform file

Terraform is an **Infrastructure as Code** tool. Infrastructure as Code means
that cloud resources are described in version-controlled text files rather than
created only by clicking through the cloud console. Terraform reads files ending
in `.tf`, compares the requested configuration with its state record and the
real cloud, and then produces a plan of what it would create, change or delete.

In Terraform:

- A `resource` block describes one cloud object Terraform manages, such as a
  bucket or budget.
- A `module` is a reusable group of resources. Our test and production roots
  both call the same `module "environment"` so their architecture stays
  consistent.
- A variable is an input that allows test and production to use different sizes
  or zones without copying the architecture.
- Terraform **state** records which real cloud object belongs to each resource
  block. State is not the infrastructure itself; it is Terraform's mapping and
  memory of the infrastructure.

When this guide says to open a Terraform file, use the editor's search function
for the exact block name shown. Point at the small block and its important
values. Do not scroll through hundreds of lines.

### Essential terms used throughout the review

| Term | Plain-language meaning |
| --- | --- |
| Environment | A separate copy of the system used for a purpose; test is for safe checking and production serves real users. |
| GCP | Google Cloud Platform, the cloud provider used by Voyager. |
| GKE | Google Kubernetes Engine, Google's managed service for running Kubernetes clusters. |
| Kubernetes | A system that starts, replaces, connects and scales application containers across worker machines. |
| Container | A packaged application with its runtime and dependencies, designed to run consistently anywhere. |
| Worker/node | A virtual machine on which Kubernetes runs application or platform containers. |
| Node pool | A group of Kubernetes workers with the same size and purpose. |
| Spot worker | A discounted virtual machine that Google may reclaim; suitable for replaceable test workloads, not critical production capacity. |
| Zone | One independently operated data-centre area inside a cloud region. |
| Zonal | Running in one zone; cheaper and simpler, but a zone failure can stop the resource. |
| Regional | Spread or replicated across zones in one region; more resilient and more expensive. |
| HA | High Availability: redundant capacity intended to keep a service operating when one component or zone fails. |
| Helm | A templating and packaging tool for Kubernetes configuration. A Helm chart is a reusable package of Kubernetes resources. |
| Argo CD | A GitOps controller that makes the live Kubernetes cluster match the desired configuration stored in Git. |
| GitOps | Operating infrastructure or applications by reviewing changes in Git and letting a controller apply them. |
| IAM | Identity and Access Management: rules defining who or what may perform an action. |
| Service account | A non-human identity used by software or a workload. |
| TLS | Transport Layer Security, which encrypts connections and authenticates the server using a certificate. |
| DNS | Domain Name System, which converts a human-readable hostname into the address of a service. |
| CI/CD | Continuous Integration and Continuous Delivery: automated testing, building and deployment steps triggered by Git changes. |
| PITR | Point-in-time recovery: restoring a database to a selected moment using backups and transaction logs. |

### Current summary

- Mandatory criteria: **72**
- Implemented and tested: **58**
- Implemented but not yet tested and requiring restoration: **14**
- Optional Extra criteria are not required for acceptance and are listed at the
  end only so the reviewer can see their scope.

---

## Commands to prepare before the review

Run these after the infrastructure restoration is complete. Keep several
terminal tabs open: one for GCP, one for test Kubernetes, one for production
Kubernetes, and one for demonstration changes.

### Terminal 1 - repository and fixed values

```bash
cd /Users/hasithanilwakka/projects/koodsisu/DevOps/voyager

export ORG_ID="194953681195"
export BILLING_ACCOUNT="0132F7-4619E6-874131"
export SHARED_PROJECT="hasitha-voyager-shared-681195"
export TEST_PROJECT="hasitha-voyager-test-681195"
export PROD_PROJECT="hasitha-voyager-prod-681195"
export REGION="europe-north1"

./scripts/validate-project.sh
git status --short
git log --oneline -10
```

Expected result: static validation passes and no credentials are printed.

### Terminal 2 - organization, projects, billing and registry

```bash
gcloud organizations describe "$ORG_ID"
gcloud projects list --filter="projectId:hasitha-voyager-*"
gcloud billing budgets list --billing-account="$BILLING_ACCOUNT"
gcloud storage buckets describe gs://hasitha-voyager-tfstate-681195
gcloud artifacts docker images list \
  "$REGION-docker.pkg.dev/$SHARED_PROJECT/voyager-images" \
  --include-tags
```

### Terminal 3 - test cluster

```bash
./scripts/get-cluster-credentials.sh test
kubectl get nodes -L cloud.google.com/gke-nodepool,topology.kubernetes.io/zone
kubectl get pods -A -o wide
kubectl get service,ingress -A
kubectl get applications -n argocd
kubectl get externalsecret,secretstore,clustersecretstore -A
kubectl get prometheusrule -A
```

### Terminal 4 - production cluster

```bash
./scripts/get-cluster-credentials.sh prod
kubectl get nodes -L cloud.google.com/gke-nodepool,topology.kubernetes.io/zone
kubectl get pods -A -o wide
kubectl get service,ingress -A
kubectl get applications -n argocd
kubectl get externalsecret,secretstore,clustersecretstore -A
```

### GCP infrastructure evidence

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
```

### Public endpoints and DNS

```bash
dig NS hasitha-voyager.website +short
dig NS test-public.hasitha-voyager.website +short
dig frontend.test-public.hasitha-voyager.website +short
dig www.hasitha-voyager.website +short

curl -I https://frontend.test-public.hasitha-voyager.website
curl -I https://www.hasitha-voyager.website
```

### Important safety rule

Never run commands that print Secret values. Show only names, status, metadata,
IAM bindings and `READY=True`. Keep GitLab variables masked while screen sharing.

---

# Part 1 - Repository, architecture and design

## M01 - README with overview, setup and usage guide

> **Criterion:** A README file with project overview, setup instructions, and
> usage guide exists.

**Status: Implemented and Tested**

**Open:** `README.md`

**Say and show:** "Yes. The README explains the architecture, repository
layout, prerequisites, deployment order, CI/CD behavior, monitoring, security,
cost controls and review procedure. It also links to the detailed operations
and review guides."

**Remark:** Static evidence; no cloud restoration is required.

## M02 - GitLab repository contains all source and configuration

> **Criterion:** A GitLab repository with all source code and configuration
> files exists.

**Status: Implemented and Tested**

**Open:** `https://gitlab.com/hasitha.nilwakka/voyager`

**Say and show:** "This is the monorepo used by the deployment pipeline. It
contains the React frontend, Go backend, Terraform, Helm charts, Argo CD,
platform configuration, scripts and documentation."

**Remark:** The repository was pushed successfully and `main` tracks GitLab.

## M03 - Repository structure separates components

> **Criterion:** The GitLab repository is well structured and every service has
> its own logically organized directory.

**Status: Implemented and Tested**

**Open:** repository root and the layout section of `README.md`.

**Say and show:** "Application code is under `sample-app-main`, cloud resources
under `terraform`, GitOps definitions under `argocd`, cluster tools under
`platform`, and operational material under `scripts` and `docs`. Frontend and
backend have separate source, Docker and Helm definitions."

## M04 - Architecture diagram

> **Criterion:** An architecture diagram clearly communicates key components
> and relationships.

**Status: Implemented and Tested**

**Open:** `README.md` - Architecture.

**Say and show:** "The diagram traces an internet user through the external
load balancer, frontend, backend and private Cloud SQL. It also shows the shared
registry, GitLab-to-Argo CD flow, three GKE pools, DNS, secrets, logging and
monitoring relationships."

## M05 - Cloud-provider reasoning

> **Criterion:** Student can explain the reasoning behind choosing the cloud
> provider.

**Status: Implemented and Tested**

**Open:** `DESCRIPTION.md` and `README.md` - Architecture.

**Say and show:** "A cloud provider rents managed computing, storage, networking
and higher-level services from its data centres. I selected Google Cloud based
on this project's requirements rather than because it is universally best.

First, GCP has the Finland region `europe-north1`, which keeps the infrastructure
geographically close to the intended context. Second, Google Kubernetes Engine,
or GKE, directly supports the required Standard Kubernetes design with explicit
private node pools. Third, the surrounding managed services integrate cleanly:
Cloud SQL operates PostgreSQL, Cloud DNS hosts the domain records, Certificate
Manager handles public TLS, Secret Manager stores sensitive values, and Workload
Identity gives software short-lived permissions without key files.

The trade-off is provider dependence: the Terraform resources and identity
integration use GCP-specific services. I reduce application-level lock-in by
using standard containers, Kubernetes, Helm and PostgreSQL, which are portable
concepts even though the managed service configuration would need rewriting."

**Likely follow-up - Why not AWS or Azure?** "They could satisfy the technical
requirements. GCP won the earlier comparison for this particular location and
Kubernetes-centered design. A team with existing AWS/Azure skills, contracts or
integrations could rationally choose differently."

## M06 - Cost-optimization strategy

> **Criterion:** Explain instance sizing, billing alerts, lifecycle policies,
> efficient test configuration and cleanup strategy.

**Status: Implemented and Tested**

**Open and point at these exact settings:**

1. `terraform/test/main.tf` - search for `node_machine_types`. Point at
   `e2-medium`, `e2-standard-2`, `production = false` and
   `database_tier = "db-custom-1-3840"`.
2. `terraform/prod/main.tf` - search for the same block. Point at
   `production = true`, the two production zones in `terraform.tfvars`, and the
   deliberately small machine types.
3. `terraform/modules/environment/main.tf` - search for
   `spot = !var.production`. Explain that this makes test workers Spot but keeps
   production workers on normal, non-reclaimable pricing.
4. In the same module, search for `availability_type`. Point at the conditional
   `REGIONAL` for production and `ZONAL` for test.
5. Search for `retained_backups`. Point at 30 for production and 7 for test.
6. `terraform/bootstrap/main.tf` - search for `threshold_percent`. Point at the
   four percentage thresholds.
7. `terraform/shared/main.tf` - search for `cleanup_policies`. Point at the rules
   that delete untagged and old image versions.

**Say and show:** "Cost optimization means meeting the requirement without
paying for capacity or retention that does not provide useful value. I will show
the decisions rather than just list them.

First, the test environment is temporary and its data can be recreated, so its
workers use **Spot virtual machines**. Spot machines are discounted spare Google
Cloud capacity. Google may reclaim them, which makes them inappropriate for a
critical production baseline, but Kubernetes can replace them and interruption
is acceptable during testing. The line `spot = !var.production` means 'use Spot
when this is not production.'

Second, test is **zonal**. A zone is one independently operated data-centre area
inside the Finland region. A zonal cluster and zonal database run in one zone,
which costs less but can become unavailable if that zone fails. Production uses
a **regional** cluster and regional database. Regional means the important
control-plane and database capacity is distributed or replicated across zones.
That is part of **High Availability**, or HA: keeping redundant capacity so one
failure does not immediately stop the service. HA costs more, so I use it for
production but not for disposable test data.

Third, retention matches value. Test retains seven daily database backups and
one day of transaction logs; production retains thirty backups and seven days
of logs. Longer retention improves recovery options but consumes more storage.

Fourth, lifecycle policies automatically remove old objects and container-image
versions. A lifecycle policy is a rule such as 'delete an untagged image after
seven days,' preventing forgotten storage from growing forever.

Finally, budgets notify us when spending reaches 25, 50, 75 and 100 percent of
the planned amount. The environments are deliberately destroyed outside setup
and review periods because deletion stops the expensive compute charges."

**Likely follow-up - Why not use Spot machines in production?** "Google can
reclaim Spot capacity with short notice. It is useful for retryable or temporary
work, but making all production capacity interruptible would undermine the HA
requirement."

**Likely follow-up - Does a budget prevent overspending?** "No. A Google Cloud
budget is an alerting mechanism, not a hard spending cap. It gives humans time
to investigate and stop resources. That is why our cleanup process matters."

**Likely follow-up - Why retain fewer backups in test?** "Test data is not the
authoritative business record and can be recreated. Paying for production-level
retention in test would add cost without the same recovery value."

**Honest boundary:** Billing thresholds notify; they do not automatically stop
services. Spot savings also vary because Spot pricing and availability change.

## M07 - Least privilege

> **Criterion:** Student can explain least privilege and why it matters.

**Status: Implemented and Tested**

**Open and point at:** `terraform/shared/main.tf` - show Artifact Registry
`reader` for GKE nodes and `writer` for GitLab. Then
`terraform/modules/environment/main.tf` - show separate workload service
accounts and narrowly scoped IAM resources for External DNS, External Secrets,
Loki, Grafana and CAS Issuer.

**Say and show:** "Least privilege means giving an identity only the permissions
needed for its job. GitLab, GKE nodes, External DNS, External Secrets, CAS
Issuer, Grafana and Loki use separate service accounts and narrowly scoped
roles. This limits the damage from a compromised workload."

**Explain the proof:** "IAM stands for Identity and Access Management. A
principal is an identity, a role is a named collection of permissions, and a
resource is the object on which those permissions apply. GitLab needs to push
images, so it receives writer access to one registry. GKE nodes only need to
pull images, so they receive reader access. External DNS may change DNS but does
not receive permission to read database passwords."

**Likely follow-up - Why not use one powerful service account for everything?**
"It is simpler initially but creates a large blast radius. Compromising one pod
would grant every unrelated permission. Separate identities also improve audit
logs because actions can be traced to a workload purpose."

---

# Part 2 - Identity, projects, billing and Terraform

## M08 - Separate administrative user

> **Criterion:** A separate user for administrative tasks exists.

**Status: Implemented and Tested**

**Open:** Google Cloud IAM/Cloud Identity.

**Say and show:** "Daily administration uses
`identity-admin@hasitha-voyager.website`; the root or recovery identity is not
used for routine work."

**Explain the term:** "A human administrator is an identity assigned to a named
person for interactive work. A recovery or highest-privilege identity is kept
for account recovery and rare organization-level emergencies. Separating them
means ordinary activity is auditable and does not expose the most powerful
credentials every day."

## M09 - Why root is not used daily

> **Criterion:** Explain why a separate administrator is needed and why the root
> user must not be used.

**Status: Implemented and Tested**

**Say and show:** "A recovery identity has organization-wide blast radius. A
named administrator is auditable, can be restricted and can be disabled without
losing recovery access."

## M10 - MFA for users

> **Criterion:** MFA is enabled for all users.

**Status: Implemented and Tested**

**Open:** Cloud Identity security screen without showing recovery codes.

**Say and show:** "Multi-factor authentication is enabled for the human
accounts. Workloads use short-lived identity federation rather than interactive
passwords or downloaded service-account keys."

**Likely follow-up - What are the factors?** "Authentication factors come from
different categories: something you know, such as a password, and something you
possess or are, such as a security key, authenticator device or biometric.
Stealing only the password should not be sufficient to sign in."

## M11 - Separate shared, test and production projects

> **Criterion:** Separate accounts/projects exist for test, production and
> shared resources.

**Status: Implemented and Tested**

**Run:** `gcloud projects list --filter="projectId:hasitha-voyager-*"`

**Say and show:** "The projects are `hasitha-voyager-shared-681195`,
`hasitha-voyager-test-681195` and `hasitha-voyager-prod-681195`."

**Explain the term:** "A GCP project is an administrative boundary for cloud
resources, IAM, quotas, APIs and billing attribution. It is not the same as the
GitLab source-code project. Shared holds the registry and CI identity; test and
production contain independent networks, clusters, databases, DNS and secrets."

## M12 - Project-separation trade-offs

> **Criterion:** Explain the benefits and drawbacks of separate projects.

**Status: Implemented and Tested**

**Say and show:** "Separation gives independent IAM, quotas, budgets, audit
boundaries and blast radii. Shared resources avoid duplicating the registry.
The drawback is more IAM, Terraform state, billing and cross-project access to
manage."

## M13 - Billing alerts

> **Criterion:** Billing alerts exist.

**Status: Implemented and Tested**

**Open:** Billing - Budgets and alerts, or run the budget-list command. In
`terraform/bootstrap/main.tf`, search for
`resource "google_billing_budget" "project"` and point specifically at
`threshold_percent`.

**Say and show:** "Terraform created per-project budgets with 25, 50, 75 and
100 percent thresholds. We also used the Billing Reports and Cost Table to
identify Compute Engine, Cloud SQL, Monitoring, CA Service and networking as
the main costs."

**Explain the evidence:** The `for_each` creates one budget for each of shared,
test and production. `threshold_percent` is the fraction of the configured
monthly amount that triggers notification. Values `0.25`, `0.50`, `0.75` and
`1.0` mean 25%, 50%, 75% and 100%.

**Likely follow-up - What happens at 100%?** "Google sends the configured
notification. It does not shut the project down, because an automatic shutdown
could cause an outage. For this student project we respond by stopping or
destroying the environment manually."

## M14 - Terraform provisioning

> **Criterion:** Infrastructure is provisioned using Terraform.

**Status: Implemented and Tested**

**Open and point at these exact blocks:**

1. `terraform/bootstrap/main.tf` - `resource "google_project" "environment"`,
   `resource "google_storage_bucket" "terraform_state"`, and
   `resource "google_billing_budget" "project"`.
2. `terraform/shared/main.tf` -
   `resource "google_artifact_registry_repository" "images"` and
   `resource "google_iam_workload_identity_pool_provider" "gitlab"`.
3. `terraform/test/main.tf` and `terraform/prod/main.tf` - point at
   `module "environment"` in both files.
4. `terraform/modules/environment/main.tf` - briefly show that this reusable
   module contains the network, GKE, Cloud SQL, DNS, storage, certificates,
   secrets and workload identities.

**Say and show:** "Terraform is an Infrastructure as Code tool. Instead of
creating the whole platform only by clicking through Google Cloud, I describe
the intended resources in version-controlled `.tf` files. Terraform creates a
plan showing the difference between that description and the real cloud, and I
review the plan before applying it.

The project is divided into four Terraform **roots**, meaning four independently
managed groups of infrastructure. Bootstrap creates the three GCP projects,
billing budgets and remote state bucket. Shared creates resources used by both
environments, especially Artifact Registry and GitLab identity federation.
Test and production each call the same reusable `environment` module. A module
is a package of Terraform resources. Reusing it means the environments have the
same architecture, while variables change only legitimate differences such as
zone count, machine size, HA and retention.

The proof is not simply that `main.tf` exists. These specific resource blocks
describe real GCP objects, and the earlier Terraform applies completed
successfully. Their outputs included the real project IDs, cluster names,
certificate resources and service-account addresses."

**Likely follow-up - Why not create everything manually?** "Manual clicks are
difficult to review, reproduce and compare across environments. Terraform makes
the desired infrastructure auditable in Git and repeatable after destruction."

**Likely follow-up - Does Terraform deploy the application?** "Terraform creates
the cloud foundation and installs only Argo CD. Argo CD then installs the other
Helm charts. This keeps cloud provisioning and continuous application delivery
as separate responsibilities."

## M15 - Remote Terraform state

> **Criterion:** Terraform state is stored in a storage bucket.

**Status: Implemented and Tested**

**Run:** `gcloud storage buckets describe gs://hasitha-voyager-tfstate-681195`

**Point at:** `terraform/bootstrap/main.tf` -
`resource "google_storage_bucket" "terraform_state"`, especially
`versioning { enabled = true }`. Then open one `backend.hcl` without displaying
credentials; it should contain the bucket name and a root-specific prefix.

**Say and show:** "Terraform state is Terraform's record connecting a line such
as `google_sql_database_instance.postgres` to the exact Cloud SQL instance that
already exists. Without state, Terraform would not reliably know whether to
update an existing object or attempt to create another one.

The state is stored in the private bucket
`hasitha-voyager-tfstate-681195` instead of only on my laptop. This gives one
authoritative location and makes recovery possible from another workstation.
Bucket versioning retains older object versions, which helps if the latest state
is accidentally replaced. Each Terraform root uses a different prefix so test,
production, shared and bootstrap do not overwrite each other."

**Likely follow-up - Why is state sensitive?** "State can contain resource IDs,
network details and generated sensitive values. The bucket must therefore be
private and access-controlled; I would never commit state into Git."

## M16 - Terraform installs only Argo CD Helm chart

> **Criterion:** Terraform is not used to install Helm charts except Argo CD.

**Status: Implemented and Tested**

**Run:** `rg -n 'resource "helm_release"' terraform`

**Say and show:** "Helm is a packaging and templating tool for Kubernetes. A
Helm chart takes reusable templates plus environment values and produces
Kubernetes resources such as Deployments and Services.

The requirement allows Terraform to install only Argo CD. The search result
shows that the only Terraform `helm_release` resources are named `argocd` in
the test and production roots. After Argo CD starts, it reads Git and installs
External DNS, External Secrets, Prometheus, Loki, Grafana and the sample
application. This avoids two tools simultaneously managing the same Kubernetes
resources."

**Likely follow-up - Why is having two deployment owners a problem?** "If
Terraform and Argo CD both manage the same chart, one can overwrite or reverse
the other's change. Giving each resource one owner makes drift and rollback
predictable."

## M17 - Registered domain

> **Criterion:** Student has registered a domain name.

**Status: Implemented and Tested**

**Open:** Namecheap domain page and Cloud DNS.

**Say and show:** "The registered root domain is
`hasitha-voyager.website`, protected by account 2FA and delegated to Cloud DNS."

**Likely follow-up - What is the difference between Namecheap and Cloud DNS?**
"Namecheap is the registrar: it records our ownership and which name servers are
authoritative. Cloud DNS hosts the actual records that map Voyager hostnames to
services. Purchasing a domain does not by itself create application DNS
records."

---

# Part 3 - Shared registry and network

## M18 - Private registry in shared project

> **Criterion:** A private container/artifact registry exists in the shared
> account.

**Status: Implemented and Tested**

**Run:** `gcloud artifacts repositories describe voyager-images --location="$REGION" --project="$SHARED_PROJECT"`

**Point at:** `terraform/shared/main.tf` -
`resource "google_artifact_registry_repository" "images"`. Point at
`format = "DOCKER"`, `cleanup_policy_dry_run = false`, and the repository IAM
members with reader/writer roles.

**Say and show:** "A container registry is a controlled storage service for
container images. A container image is the packaged application filesystem and
startup instructions used to create running containers. The registry is private,
so an unauthenticated internet user cannot pull our backend image.

It is in the shared project because both test and production need the same
immutable application builds. GitLab receives writer permission so it can push
new images. GKE node service accounts receive reader permission so they can pull
images but cannot replace them. That is least privilege in practice."

**Likely follow-up - Why not keep a separate image copy in every project?**
"A shared registry avoids duplicated builds and storage and ensures that the
exact same image tested in test is promoted to production. Access is still
restricted through cross-project IAM."

## M19 - Frontend and backend images exist

> **Criterion:** The shared registry contains frontend and backend images.

**Status: Implemented and Tested**

**Run:** the Artifact Registry image-list command from the preparation section.

**Say and show:** "GitLab built and pushed both images with immutable commit SHA
tags. Test and production GKE node identities have reader access only."

## M20 - VPC exists

> **Criterion:** A Virtual Private Cloud exists.

**Status: Implemented and Tested**

**Run:** `gcloud compute networks list --project="$TEST_PROJECT"`

**Point at:** `terraform/modules/environment/main.tf` - search for
`module "network"`, then show `network_name`, the test/prod subnets and the
secondary ranges for pods and services.

**Say and show:** "A Virtual Private Cloud, or VPC, is an isolated software
network inside Google Cloud. It defines private address ranges, routing and
firewall boundaries for resources that should communicate.

Each environment has its own custom-mode VPC rather than sharing one global
default network. That keeps test traffic and permissions separated from
production. The reusable network module creates the VPC, its subnet and
separate secondary ranges used by Kubernetes pods and services."

**Likely follow-up - Is a VPC a physical network?** "No. It is a logically
isolated network implemented by the cloud provider across its physical
infrastructure."

## M21 - Private IPv4 subnet ranges

> **Criterion:** VPC and subnets use valid private IPv4 ranges.

**Status: Implemented and Tested**

**Run:** `gcloud compute networks subnets list --project="$TEST_PROJECT"`

**Say and show:** "An IP address identifies a network endpoint. The ranges
`10.0.0.0/8`, `172.16.0.0/12` and `192.168.0.0/16` are reserved for private
networks and are not routed directly across the public internet.

Voyager assigns distinct private ranges to Kubernetes nodes, pods, services and
the control plane. Keeping them non-overlapping prevents routing ambiguity. The
CIDR suffix, such as `/20`, describes how large the range is: a smaller suffix
number represents a larger address space."

**Likely follow-up - Why separate pod and service ranges?** "GKE uses alias IP
ranges so pods receive routable private addresses, while ClusterIP services use
a separate virtual address range. Separation prevents collisions and makes
network policy and routing easier to reason about."

## M22 - Firewall rules

> **Criterion:** Firewall rules/security groups exist and are configured.

**Status: Implemented and Tested**

**Run:** `gcloud compute firewall-rules list --project="$TEST_PROJECT"`

**Point at:** `terraform/modules/environment/main.tf` -
`resource "google_compute_firewall" "admin_private_ingress"`; also point at
`add_master_webhook_firewall_rules` and `firewall_inbound_ports` inside the GKE
module.

**Say and show:** "A firewall rule decides which network traffic is allowed or
denied based on direction, source, protocol and port. A port identifies a
specific network service on a machine.

Voyager does not allow arbitrary public traffic directly to private nodes. The
rules permit only necessary paths, including approved private administration,
Google load-balancer health checks, Kubernetes control-plane communication and
webhook ports used by cluster controllers. Public application traffic reaches
a managed load balancer first rather than connecting to worker IP addresses."

**Likely follow-up - Is a firewall enough security by itself?** "No. It is one
layer. Voyager also uses private IPs, IAM, workload identities, TLS, Kubernetes
NetworkPolicies and restricted container security settings."

## M23 - NAT gateway

> **Criterion:** A NAT gateway exists.

**Status: Implemented and Tested**

**Run:** the Cloud NAT command from the preparation section.

**Point at:** `terraform/modules/environment/main.tf` -
`resource "google_compute_router" "main"` and
`resource "google_compute_router_nat" "main"`. Point at
`source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"`.

**Say and show:** "The Cloud Router provides dynamic routing control, and Cloud
NAT provides outbound address translation for the selected private subnet. The
configuration limits NAT to the intended subnet instead of silently covering
every future network range."

## M24 - Explain NAT

> **Criterion:** Explain why NAT is needed and how it works.

**Status: Implemented and Tested**

**Say and show:** "Network Address Translation lets private nodes initiate
outbound internet connections, for example to pull packages, without assigning
public IP addresses to those nodes. Return traffic is mapped back to the
originating private connection; unsolicited inbound traffic is not opened."

## M25 - Internal and external load balancers

> **Criterion:** Internal and external load balancers exist.

**Status: Implemented but not tested - needs restoration**

**After restoration run:** `kubectl get service,ingress -A` and
`gcloud compute forwarding-rules list --project="$TEST_PROJECT"`.

**Say and show:** "Application and Argo CD ingresses use external HTTPS load
balancing. Grafana uses an internal load-balancer service. The forwarding rules
were intentionally deleted during hibernation and will be recreated by GKE."

## M26 - Explain internal versus external load balancers

> **Criterion:** Explain the difference and appropriate use cases.

**Status: Implemented and Tested**

**Say and show:** "An external load balancer has an internet-routable frontend
for public users. An internal load balancer receives traffic only from the VPC
or connected private networks, so it is suitable for administration and
monitoring tools such as Grafana."

---

# Part 4 - Kubernetes design and placement

## M27 - Three node pools

> **Criterion:** Kubernetes clusters have `monitoring`, `tools` and `main` node
> pools.

**Status: Implemented but not tested - needs restoration**

**After restoration run:** `kubectl get nodes -L cloud.google.com/gke-nodepool`.

**Point at:** `terraform/modules/environment/main.tf` - search for
`node_pools = [` and show the three objects named `main`, `tools` and
`monitoring`. Point at each `machine_type`, `min_count`, `max_count`,
`node_locations` and `spot` value.

**Say and show:** "A Kubernetes **node** is a worker virtual machine. A **node
pool** is a group of workers with the same size and operating policy. Separating
the pools prevents platform workloads from competing unpredictably with the
application and lets each workload use an appropriate machine size.

The `main` pool runs the frontend and backend. The `tools` pool runs controllers
such as Argo CD, External DNS and External Secrets. The `monitoring` pool runs
Prometheus, Loki, Alloy and Grafana. Test starts with one discounted Spot node
per pool. In production, every pool has nodes in two zones for resilience."

**Likely follow-up - Why not use one large pool?** "One pool would be simpler,
but a monitoring spike could consume resources needed by the customer-facing
application. Separate labels, taints and autoscaling limits provide workload
isolation and clearer cost attribution."

## M28 - Workloads on the correct pools

> **Criterion:** Grafana/Loki use monitoring, Argo CD/External DNS use tools,
> and frontend/backend use main.

**Status: Implemented but not tested - needs restoration**

**After restoration run:** `kubectl get pods -A -o wide` and compare the pod
node names to `kubectl get nodes --show-labels`.

**Open before the command:** `platform/values/external-dns.yaml`,
`platform/values/kube-prometheus-stack.yaml` and either application
`helm/values.yaml`. Point at `nodeSelector` and `tolerations`.

**Say and show:** "A pod is Kubernetes' smallest deployable unit and normally
contains one application container. The Kubernetes **scheduler** chooses a node
for each pod.

A node selector says, for example, 'this pod requires a node labeled
`workload=monitoring`.' A taint says 'ordinary pods must stay away from this
node.' A matching toleration is the pod's explicit permission to use that
tainted node. The configuration expresses the intention; `kubectl get pods -A
-o wide` provides the live proof by displaying the actual node selected for
each pod."

**Likely follow-up - Why use both selector and taint?** "The selector attracts
the intended workload to the right pool. The taint repels unrelated workloads.
Using both enforces the boundary from both directions."

## M29 - Namespace organization

> **Criterion:** Applications are logically organized and the sample app runs in
> `sample-app`.

**Status: Implemented and Tested**

**After restoration run:** `kubectl get namespace` and
`kubectl get pods -n sample-app`.

**Open and point at:** `platform/config/templates/namespaces.yaml`, which creates
the namespace list from values, and `argocd/test-values.yaml`, where each child
Application declares its destination namespace.

**Say and show:** "A Kubernetes namespace is a logical partition inside one
cluster. It groups related names and provides a boundary for access policies,
quotas and operational searches. It is not as strong an isolation boundary as a
separate cluster, but it prevents every component from being mixed into the
`default` namespace.

Voyager places the customer-facing frontend and backend in `sample-app`.
Argo CD, External DNS, External Secrets, cert-manager and monitoring components
have dedicated namespaces. The template proves the intended namespace set, and
`kubectl get pods -n sample-app` proves the application actually runs in its
assigned namespace."

**Likely follow-up - Why not put every workload in its own cluster?** "Separate
clusters provide stronger isolation but multiply control planes, node capacity,
cost and administration. Namespaces are the appropriate lighter-weight
organization inside each already separated test or production cluster."

## M30 - Production cluster HA and multi-zone pools

> **Criterion:** Production has an HA control plane and pools split across
> multiple availability zones.

**Status: Implemented and Tested**

**After restoration run:** the production cluster describe command and node
listing with zone labels.

**Point at:** `terraform/prod/terraform.tfvars` - the two `zones`; then
`terraform/modules/environment/main.tf` - `regional = var.production` and each
pool's `node_locations = join(",", var.zones)`.

**Say and show:** "A cloud **region** is a geographical area; our region is
`europe-north1` in Finland. A **zone** is an independently operated data-centre
area inside that region. Production is regional, so Google operates a highly
available Kubernetes control plane across zones. Every worker pool is also
placed in `europe-north1-a` and `europe-north1-b`.

If one worker or one zone fails, Kubernetes can run replicas in the remaining
capacity. This improves availability, but it roughly multiplies minimum worker
capacity and therefore cost. Test is zonal because short test outages are
acceptable and the environment can be rebuilt."

**Likely follow-up - Does two-zone placement guarantee the application never
goes down?** "No. It reduces infrastructure failure risk. Availability still
depends on multiple application replicas, correct disruption budgets, healthy
dependencies and sufficient capacity in the surviving zone."

## M31 - Explain HA benefits and drawbacks

> **Criterion:** Student can explain High Availability.

**Status: Implemented and Tested**

**Say and show:** "HA keeps the service available when a pod, node or zone
fails, and allows safer maintenance. The drawbacks are duplicated capacity,
higher cost and greater operational complexity. HA is not a backup: it also
replicates accidental changes, so backups and PITR are still required."

## M32 - Standard GKE mode

> **Criterion:** The cluster uses standard mode, not Autopilot.

**Status: Implemented and Tested**

**After restoration open:** GKE cluster details.

**Say and show:** "GKE has two operating models. In **Standard mode**, I define
and pay for worker node pools and control their machine types, zones, labels and
taints. In **Autopilot**, Google chooses and manages most worker capacity based
on pod requests.

The task explicitly forbids Autopilot because it wants evidence that I can
design node pools. The Terraform GKE module contains three explicit `node_pools`
with Compute Engine machine types, which proves Standard mode is being used."

**Likely follow-up - Is Standard always better?** "No. Autopilot can reduce
operational work and charge closer to pod requests. Standard is appropriate
here because the assignment requires explicit pool design and placement."

## M33 - Private nodes and control plane

> **Criterion:** Cluster control plane and nodes do not have public IP addresses.

**Status: Implemented and Tested**

**After restoration run:** cluster describe and node wide-output commands.

**Say and show:** "`enable_private_nodes` and `enable_private_endpoint` are
enabled. Administration uses GKE's authenticated DNS endpoint; worker nodes use
private addresses and Cloud NAT for outbound access."

## M34 - Explain private-cluster trade-offs

> **Criterion:** Explain the benefits and drawbacks of no public IP addresses.

**Status: Implemented and Tested**

**Say and show:** "Removing public addresses reduces attack surface and prevents
direct scanning of nodes and the API endpoint. The drawback is more complex
operator access and a dependency on private routing, VPN or an authenticated
endpoint, plus NAT costs for outbound traffic."

---

# Part 5 - DNS, TLS, storage and database

## M35 - Public and private DNS zones

> **Criterion:** Public and private DNS zones exist.

**Status: Implemented and Tested**

**Run:** the Cloud DNS listing and `dig NS` commands.

**Point at:** `terraform/modules/environment/main.tf` -
`resource "google_dns_managed_zone" "public"`,
`resource "google_dns_managed_zone" "private"`, and
`resource "google_dns_record_set" "public_delegation"`.

**Say and show:** "The Domain Name System, or DNS, is the internet's naming
system. It converts a hostname such as `www.hasitha-voyager.website` into an IP
address that a browser can contact. A DNS **zone** is the managed set of records
for a part of the domain.

The public zone is visible on the internet and contains application records.
The private zone is attached to its VPC, so internal names such as the database
can resolve only for clients inside that private network. Namecheap is the
registrar, meaning it records who owns the domain. Google Cloud DNS is the
authoritative DNS service, meaning it answers queries for the records.

The registrar delegates the root domain to the production name servers. The
production zone then delegates the child name
`test-public.hasitha-voyager.website` to the separate test project's name
servers. Delegation means telling DNS which authoritative servers are
responsible for the child zone."

**Likely follow-up - Why not put all records in one zone?** "Separate zones let
test and production External DNS identities manage only their own namespace of
records. This reduces the chance that a test controller changes production
DNS."

## M36 - Explain public and private DNS

> **Criterion:** Explain the benefits and drawbacks of public/private zones.

**Status: Implemented and Tested**

**Say and show:** "Public DNS makes application names resolvable on the
internet. Private DNS exposes internal service names only inside an associated
VPC. Private zones reduce exposure but require connected private clients and
careful split-horizon management."

## M37 - Public and private TLS certificates

> **Criterion:** TLS certificates exist for public and private DNS zones.

**Status: Implemented but not tested - needs restoration**

**After restoration show:** public Certificate Manager state `ACTIVE`, restored
Private CA state `ENABLED`, CAS Issuer readiness and private Certificate status.

**Remark:** Public certificates previously reached `ACTIVE`. The two Private CAs
were deleted to stop cost and must be undeleted before August 30, 2026.

**Open and point at:**

- `terraform/modules/environment/main.tf` -
  `google_certificate_manager_certificate.public` for the public wildcard
  certificate and `google_privateca_certificate_authority.private` for the
  private Certificate Authority.
- `platform/config/templates/private-certificate.yaml` -
  `GoogleCASClusterIssuer` and `Certificate`.

**Say and show:** "TLS, or Transport Layer Security, encrypts connections and
lets a client verify the identity of the server. Public browser-facing names use
a Google-managed public certificate. Google verifies control of the domain
through a special DNS authorization record and renews the certificate.

Private names cannot normally receive a public certificate because they are not
publicly verifiable. For those, Voyager uses a private Certificate Authority,
or CA. A CA is a trusted signer that issues certificates. The Google CAS Issuer
connects Kubernetes certificate-manager to GCP's private CA and issues a private
wildcard certificate for internal hostnames."

**Likely follow-up - Will a random laptop trust the private certificate?** "Not
automatically. The private CA's root certificate must be installed in the
client's trust store. Public certificates are already chained to roots trusted
by normal browsers."

## M38 - Explain TLS certificates

> **Criterion:** Explain what TLS certificates are and why they are used.

**Status: Implemented and Tested**

**Say and show:** "A TLS certificate binds a hostname or private identity to a
cryptographic public key. It enables encrypted connections, server
authentication and protection against interception or modification in transit."

## M39 - Log storage bucket

> **Criterion:** A storage bucket for logs exists.

**Status: Implemented and Tested**

**Run:** `gcloud storage buckets list --project="$TEST_PROJECT"` and repeat for
production.

**Point at:** `terraform/modules/environment/main.tf` -
`resource "google_storage_bucket" "logs"`. Show uniform bucket-level access,
public-access prevention, versioning and both `lifecycle_rule` blocks. Then show
`google_storage_bucket_iam_member.loki` and explain that Loki receives only the
bucket role it needs.

**Say and show:** "A storage bucket is durable object storage: it stores named
objects rather than acting like a virtual machine disk. Loki uses the bucket to
retain archived log data beyond the lifetime of a pod.

Public-access prevention means internet users cannot accidentally download the
logs. Uniform bucket-level access keeps permissions at the IAM level instead of
mixing them with per-object access lists. Lifecycle rules automatically remove
old versions and expire objects after the environment-specific retention period,
which controls both privacy exposure and cost."

**Likely follow-up - Why not keep logs forever?** "Long retention increases cost
and the amount of potentially sensitive operational data exposed by a security
incident. Retention should match a real troubleshooting or compliance need."

## M40 - Managed PostgreSQL

> **Criterion:** A managed PostgreSQL database exists.

**Status: Implemented and Tested**

**Open:** Cloud SQL instances or run the describe commands.

**Point at:** `terraform/modules/environment/main.tf` -
`resource "google_sql_database_instance" "postgres"`. Show
`database_version = "POSTGRES_17"`, the tier input, `ipv4_enabled = false`,
`private_network`, `ssl_mode = "ENCRYPTED_ONLY"` and the backup block.

**Say and show:** "PostgreSQL is the relational database used by the Go backend.
It stores structured data such as users and sessions and supports transactions,
which keep related database changes consistent.

Cloud SQL is a **managed database service**. Google operates the underlying
database machine, patches the service, performs backups and provides HA
failover features. We still own the schema, users, data, sizing and recovery
policy. `ipv4_enabled = false` means there is no public database address. The
backend reaches it through the private VPC, and `ENCRYPTED_ONLY` requires an
encrypted connection."

**Likely follow-up - Why not run PostgreSQL inside Kubernetes?** "Running it in
Kubernetes would make us responsible for storage replication, database
failover, patching and backup reliability. Cloud SQL reduces that operational
risk, although it costs more and increases dependence on GCP."

## M41 - Production database HA

> **Criterion:** Production PostgreSQL is Highly Available.

**Status: Implemented and Tested**

**Show:** `availabilityType: REGIONAL` in the production SQL description.

**Say and show:** "Production uses a regional HA instance with synchronous
standby capacity in another zone. Test deliberately uses a cheaper zonal
instance."

**Explain further:** "Synchronous replication means a transaction is not
reported as committed until the standby has also received the required data.
If the primary instance or its zone fails, Cloud SQL can fail over to the
standby. This reduces downtime but approximately doubles the database compute
and storage infrastructure compared with a single-zone instance."

**Likely follow-up - Is the standby a backup?** "No. Replication copies current
changes, including accidental deletion or corrupted application data. Backups
and PITR protect against historical data loss; HA protects service availability."

## M42 - PITR and daily backups

> **Criterion:** Production has point-in-time recovery and daily backups.

**Status: Implemented and Tested**

**Show:** backup configuration in the production SQL description and
`terraform/modules/environment/main.tf`.

**Say and show:** "Daily backups retain 30 production recovery points, while
transaction logs provide seven days of point-in-time recovery. Test retains
seven backups and one day of logs."

## M43 - Explain PITR versus daily backup

> **Criterion:** Explain the difference between PITR and daily backups.

**Status: Implemented and Tested**

**Say and show:** "A daily backup is a discrete snapshot at its scheduled time.
Point-in-time recovery combines a base backup with transaction logs to restore
to a chosen moment between backups, such as immediately before an accidental
deletion. PITR is more precise but consumes additional log storage."

---

# Part 6 - Argo CD, secrets and External DNS

## M44 - Argo CD operational

> **Criterion:** Argo CD is installed and operational in the cluster.

**Status: Implemented and Tested**

**After restoration run:** `kubectl get pods,service,ingress -n argocd` and
`kubectl get applications -n argocd`.

**Remark:** The root test Application previously reported Synced/Healthy and
the application deployment completed. Restoration is required only to replay
this evidence for the reviewer.

**Say and show:** "Argo CD runs inside Kubernetes and continually compares live
objects with the desired YAML and Helm configuration stored in GitLab. `Synced`
means live configuration matches Git. `Healthy` means the resulting Kubernetes
resources, such as Deployments, report an operational state. These are different:
an application can match Git while still being unhealthy if Git asks for a
broken image."

**Likely follow-up - Why are both status values necessary?** "Sync answers
'did Kubernetes receive the desired configuration?' Health answers 'did that
configuration produce a working workload?' A deployment pipeline must check
both."

## M45 - App-of-apps pattern

> **Criterion:** The app-of-apps pattern is used.

**Status: Implemented and Tested**

**Open:** `argocd/root-test.yaml`, `argocd/root-prod.yaml` and
`argocd/templates/applications.yaml`.

**Point at:** `argocd/root-test.yaml` - show `kind: Application`, the GitLab repo
URL and `path: argocd`. Then open `argocd/templates/applications.yaml` and show
the loop that produces `{{ .name }}-{{ $.Values.environment }}` child names.
Finally open `argocd/test-values.yaml` and point at the list of child apps.

**Say and show:** "An Argo CD **Application** is a custom Kubernetes object that
says where desired configuration lives in Git and where it should be installed.
The app-of-apps pattern starts with one root Application. That root installs a
Helm chart whose output is a collection of child Argo Applications: backend,
frontend, External DNS, External Secrets, Prometheus, Loki and the other tools.

This gives one bootstrap object and a visible hierarchy. Adding or removing a
child is a reviewed Git change to the root chart rather than a manual console
action. Each child still has its own health, synchronization and deployment
order."

**Likely follow-up - Is app-of-apps a Kubernetes feature?** "No. It is an Argo
CD organizational pattern implemented with Application custom resources."

## M46 - Explain Argo CD

> **Criterion:** Explain why Argo CD is used and how it works.

**Status: Implemented and Tested**

**Say and show:** "Argo CD is a GitOps controller. It continuously compares the
desired Kubernetes configuration in Git with live cluster state, displays
drift, and synchronizes the cluster to the reviewed version. Git becomes the
auditable deployment source of truth."

## M47 - External Secrets with Helm and Argo CD

> **Criterion:** External Secrets is installed through Helm and Argo CD.

**Status: Implemented and Tested**

**After restoration run:** `kubectl get pods -n external-secrets` and list the
Argo applications.

**Open:** `argocd/test-values.yaml` - child application named
`external-secrets`; `platform/values/external-secrets.yaml` - chart values; and
`platform/config/templates/cluster-secret-store.yaml` - the GCP provider.

**Say and show:** "The community External Secrets Helm chart is declared as an
Argo CD child Application. Helm renders the controller's Kubernetes resources;
Argo CD installs and monitors them. The controller then processes
`ExternalSecret` objects. This division matters: Argo deploys the controller,
while the controller retrieves secret values at runtime."

## M48 - Explain External Secrets

> **Criterion:** Explain why External Secrets is used and how it works.

**Status: Implemented and Tested**

**Say and show:** "Applications inside Kubernetes usually consume a Kubernetes
Secret, but committing the secret's password into Git would expose it to every
repository reader and preserve it in Git history.

External Secrets solves this by storing the authoritative value in Google
Secret Manager. The controller authenticates with **Workload Identity**, which
maps a Kubernetes service account to a GCP service account and supplies
short-lived credentials without a downloaded key file. It reads only the named
Secret Manager secret and creates a namespace-scoped Kubernetes Secret for the
pod. It periodically refreshes the value."

**Likely follow-up - Is a Kubernetes Secret automatically encrypted?** "A
Kubernetes Secret is primarily an API object and base64 is not encryption.
Cluster encryption and access control still matter. External Secrets prevents
the long-lived source value from being stored in Git and narrows who may fetch
it."

## M49 - No sensitive data in Git

> **Criterion:** Git contains no API keys, IAM credentials or passwords.

**Status: Implemented and Tested**

**Run:** `./scripts/validate-project.sh` and show `.gitignore`.

**Say and show:** "The repository contains secret names and templates, not
values. GitLab uses federated short-lived credentials, and the static validator
checks for common private-key and credential patterns."

## M50 - Database credentials through External Secrets

> **Criterion:** Database credentials are stored in cloud secret management and
accessed through External Secrets.

**Status: Implemented but not tested - needs restoration**

**After restoration run:**

```bash
kubectl get clustersecretstore gcp-secret-manager
kubectl get externalsecret -A
```

**Say and show:** "Terraform stores the generated database connection data in
Secret Manager. The ClusterSecretStore and application ExternalSecret read it
using a dedicated workload identity. I will show only status and metadata, not
the resulting Secret value."

**Point at:**

- `terraform/modules/environment/main.tf` -
  `google_secret_manager_secret.database` and its IAM member
  `external_secrets_database`.
- `platform/config/templates/cluster-secret-store.yaml` - the reference to the
  External Secrets Kubernetes service account.
- `sample-app-main/backend/helm/templates/external-secret.yaml` - remote key
  `voyager-database` and target Secret name, but no password value.

**Explain the chain:** "Terraform generates a random database password and
writes a connection document into GCP Secret Manager. IAM permits only the
dedicated External Secrets GCP identity to read it. The ClusterSecretStore tells
the controller which GCP project and identity to use. The backend ExternalSecret
requests `voyager-database` and produces the local Secret expected by the pod.
The pod receives the values as environment variables."

**Likely follow-up - Why not print the Secret to prove it works?** "Displaying
the value would turn a security demonstration into a credential disclosure.
`SecretSynced=True`, the Secret metadata, pod readiness and a successful
database connection prove the flow without revealing the password."

## M51 - External DNS through Helm and Argo CD

> **Criterion:** External DNS is installed with Helm and Argo CD.

**Status: Implemented and Tested**

**After restoration show:** the child Application and Running External DNS pod.

**Open:** `argocd/test-values.yaml` - External DNS child; then
`platform/values/external-dns.yaml` - `provider.name: google`,
`sources: [ingress]`, domain filters and `policy: sync`; finally show the
environment-specific service-account annotation.

**Say and show:** "External DNS is installed as a community Helm chart managed
by an Argo CD child Application. Its GCP service account has permission only for
the environment's Cloud DNS zone. `sources: ingress` means it observes
Kubernetes Ingress objects, and the domain filter prevents it from managing
unrelated domains."

## M52 - Explain External DNS

> **Criterion:** Explain why External DNS is used and what it does.

**Status: Implemented and Tested**

**Say and show:** "A Kubernetes Ingress describes how HTTP or HTTPS traffic
should enter the cluster and which hostname should route to which Service.
Without automation, every new hostname would require a second manual change in
Cloud DNS.

External DNS watches annotated Ingress objects, reads the requested hostname
and the load balancer address, and creates the matching DNS record in the
authorized Cloud DNS zone. With `policy: sync`, it also removes a record when
the desired hostname is removed. This reduces configuration drift: Git,
Kubernetes and DNS describe the same intended hostname."

**Likely follow-up - Does External DNS provide the IP address?** "No. The GKE
Ingress controller creates the load balancer and address. External DNS observes
that result and publishes the corresponding DNS record."

## M53 - Demonstrate automatic DNS record creation

> **Criterion:** Add an additional frontend subdomain and verify that External
> DNS creates the record automatically.

**Status: Implemented but not tested - needs restoration**

**Demo plan:** Add `dnstest.test-public.hasitha-voyager.website` to the frontend
test ingress hosts and External DNS hostname annotation, commit and sync. Then
run:

```bash
kubectl logs -n external-dns deployment/external-dns --follow
gcloud dns record-sets list \
  --zone=voyager-test-public --project="$TEST_PROJECT"
dig dnstest.test-public.hasitha-voyager.website +short
```

Remove the demo hostname after evidence is captured and confirm that
`policy: sync` removes the record.

---

# Part 7 - Monitoring and logging

## M54 - Prometheus installed with Helm and Argo CD

> **Criterion:** Prometheus is installed with Helm and Argo CD.

**Status: Implemented and Tested**

**After restoration show:** `kube-prometheus-stack-test` Synced/Healthy and the
Prometheus pods in `monitoring`.

**Remark:** Prometheus and its operator previously reported Running. The live
review still requires the cluster to be restored.

**Open:** `argocd/test-values.yaml` - `kube-prometheus-stack`; then
`platform/values/kube-prometheus-stack.yaml` - Prometheus node placement,
retention and storage values.

**Say and show:** "Prometheus is a time-series monitoring system. A time series
is a sequence of measurements carrying timestamps, such as CPU utilization
every thirty seconds. Prometheus periodically **scrapes**, or requests, metrics
endpoints and stores the returned measurements with labels.

The kube-prometheus-stack Helm chart installs Prometheus, Alertmanager,
Grafana-related integration, node exporters and Kubernetes monitoring rules.
Argo CD manages the chart version and values. Voyager schedules the monitoring
components onto the dedicated monitoring pool so they do not compete with the
sample application."

**Likely follow-up - Is Prometheus the same as Google Cloud Monitoring?** "No.
Prometheus collects Kubernetes and application-style metrics inside the
platform. Google Cloud Monitoring is GCP's managed telemetry service. Grafana
can query both, which gives cluster-level and cloud-service views."

## M55 - PostgreSQL exporter installed

> **Criterion:** Prometheus PostgreSQL exporter is installed through Helm and
> Argo CD.

**Status: Implemented and Tested**

**After restoration show:** exporter pod, ExternalSecret readiness,
ServiceMonitor and Prometheus target state.

**Say and show:** "PostgreSQL does not expose all of its operational statistics
in Prometheus' expected text format. The PostgreSQL exporter connects to the
database, reads safe statistics such as connection count and database size, and
publishes them as Prometheus metrics.

A **ServiceMonitor** tells the Prometheus Operator which Kubernetes service and
port Prometheus should scrape. The exporter receives its database connection
through External Secrets, so the password is not stored in Helm values."

**Likely follow-up - Is the exporter the database?** "No. It is a read-only
translator between PostgreSQL statistics and Prometheus metrics. The real data
remains in Cloud SQL."

## M56 - Prometheus alert notification

> **Criterion:** Prometheus alerts are configured; trigger one and verify that a
> message reaches the configured application.

**Status: Implemented but not tested - needs restoration**

**Open:** `platform/config/templates/prometheus-rules.yaml` and ntfy topic in a
private browser tab.

**Demo plan:** Change only `VoyagerTestAlert` from `vector(0)` to `vector(1)`,
commit and sync `platform-config-test`. Show it Firing in Prometheus and show the
ntfy notification. Immediately restore `vector(0)` and sync again.

**Remark:** The Alertmanager ExternalSecret previously reported
`SecretSynced=True`; the alert itself has not yet been deliberately fired.

**Explain before the demo:** "A Prometheus alerting rule is a query plus a
duration and labels. When the expression remains true, Prometheus sends the
alert to Alertmanager. Alertmanager groups, deduplicates and routes alerts to a
receiver. Our receiver URL is stored in Secret Manager and synchronized through
External Secrets; ntfy is the messaging endpoint used for the review.

`vector(0)` is a Prometheus expression that evaluates to zero, so the controlled
review alert remains inactive. Changing it to `vector(1)` makes the expression
true without causing a real outage. We then prove the complete path from Git to
Argo CD, Prometheus, Alertmanager, the secret receiver and ntfy."

**Likely follow-up - Why use a synthetic alert instead of breaking the
database?** "The criterion is to prove notification delivery. A synthetic rule
tests the alerting path deterministically without creating data-loss or outage
risk."

## M57 - Loki installed with Helm and Argo CD

> **Criterion:** Loki is installed with Helm and Argo CD.

**Status: Implemented and Tested**

**After restoration show:** Loki child Application and Running Loki pods on the
monitoring pool.

**Say and show:** "Loki is a log aggregation system. Logs are timestamped text
events describing what applications and infrastructure did. Loki indexes a
small set of labels such as namespace and pod, then stores compressed log
content. This is generally cheaper than indexing every word in every log.

Argo CD installs the Loki Helm chart. Grafana Alloy runs on nodes, collects
container logs, attaches useful Kubernetes labels and sends the entries to
Loki. Loki uses GCS-backed storage for durability."

**Likely follow-up - What is the difference between Prometheus and Loki?**
"Prometheus stores numeric time-series metrics suitable for trends and alerts.
Loki stores detailed event text suitable for investigating what happened."

## M58 - Grafana installed with Helm and Argo CD

> **Criterion:** Grafana is installed with Helm and Argo CD.

**Status: Implemented and Tested**

**After restoration show:** Grafana child Application, Running pods and internal
load-balancer service.

**Say and show:** "Grafana is the visualization layer. It does not replace
Prometheus or Loki; it sends queries to configured data sources and turns the
results into graphs, tables and log panels. Voyager provisions Grafana through
the kube-prometheus-stack Helm values, including its data sources and dashboard
sidecar. A sidecar is a helper container that watches dashboard ConfigMaps and
loads them automatically."

**Likely follow-up - Why make Grafana internal?** "Grafana contains operational
information and administration features that ordinary application users do not
need. An internal load balancer reduces public exposure; access requires a
private network path."

## M59 - Prometheus and Loki data sources

> **Criterion:** Prometheus and Loki are configured as Grafana data sources.

**Status: Implemented but not tested - needs restoration**

**Open after restoration:** Grafana - Connections - Data sources.

**Say and show:** "The data sources are provisioned from Helm values rather than
configured manually, so a rebuilt environment receives the same setup."

**Point at:** `platform/values/kube-prometheus-stack.yaml` -
`grafana.datasources.datasources.yaml`, then the environment override under
`platform/values/test/kube-prometheus-stack.yaml`. Show each data source's
`name`, `type`, `url` and `access`, but no credentials.

**Explain the evidence:** "A Grafana data source is a connection definition
telling Grafana which query language and endpoint to use. Prometheus supplies
numeric metrics; Loki supplies logs. Clicking 'Save & test' proves Grafana can
reach each backend. A dashboard existing by itself is not enough if its data
source connection is broken."

## M60 - Kubernetes metrics dashboard

> **Criterion:** A Grafana dashboard displays general Kubernetes metrics from
> Prometheus.

**Status: Implemented but not tested - needs restoration**

**Open after restoration:** the Voyager Kubernetes dashboard.

**Say and show:** "Ready pod count shows scheduling and health. Node CPU shows
resource pressure and whether scaling or rightsizing may be required."

**Point at before opening Grafana:**
`platform/config/templates/dashboards.yaml` - ConfigMap
`voyager-kubernetes-dashboard`. Explain that label `grafana_dashboard: "1"`
makes the Grafana sidecar import it.

**Say and show:** "The Ready pod panel answers whether Kubernetes considers the
workloads able to serve traffic. A pod can exist but not be Ready if its health
checks fail. The node CPU panel shows how much processor capacity the workers
consume over time. Sustained high CPU can justify scaling out or using larger
workers; short spikes alone may not."

**Likely follow-up - What is the difference between Running and Ready?** "A pod
may be Running because its process started, but not Ready because its readiness
probe says it should not yet receive traffic. Load balancers route only to ready
backends."

## M61 - PostgreSQL metrics dashboard

> **Criterion:** A Grafana dashboard displays PostgreSQL metrics from the
> exporter.

**Status: Implemented but not tested - needs restoration**

**Open after restoration:** the Voyager PostgreSQL dashboard.

**Say and show:** "Exporter availability proves Prometheus can scrape the
database metrics endpoint. Database size and connection metrics help identify
growth and capacity pressure."

**Point at:** `platform/config/templates/dashboards.yaml` - ConfigMap
`voyager-postgres-dashboard`, then show the matching live Grafana dashboard.

**Likely follow-up - Why monitor connection count?** "Every database connection
uses memory and server resources. If the application approaches the configured
connection limit, new requests can fail even when CPU is not yet saturated."

## M62 - Application log dashboard and user actions

> **Criterion:** A Grafana dashboard displays sample-application logs from Loki;
> register, log in and log out and verify the logs.

**Status: Implemented but not tested - needs restoration**

**Demo plan:** Open the application-log dashboard, register a temporary review
user, log in and log out, then filter Loki by namespace `sample-app` and the
frontend/backend labels. Point to the corresponding request and session log
entries without exposing credentials.

**Explain before the demo:** "Metrics tell me that something changed; logs often
tell me what specific request or error caused it. Registering, logging in and
logging out creates known events with a known time. I filter Loki to the
`sample-app` namespace and that time window so the reviewer can connect a user
action to the corresponding application logs."

**Likely follow-up - Why not log passwords or session tokens for debugging?**
"Credentials and tokens are sensitive and must never be written to logs. Useful
logs contain event type, status, timestamp and safe request context instead."

---

# Part 8 - Application and CI/CD

## M63 - Sample application installed with Helm and Argo CD

> **Criterion:** The sample application is installed with Helm and Argo CD.

**Status: Implemented and Tested**

**After restoration show:** `backend-*` and `frontend-*` child Applications,
Deployments, Services, Ingresses and Running pods.

**Open and point at:**

- `sample-app-main/frontend/helm/Chart.yaml` and the corresponding backend file
  to show two independent charts.
- Each chart's `templates/deployment.yaml`, `templates/service.yaml` and
  `templates/ingress.yaml`.
- `argocd/test-values.yaml` to show the frontend and backend child Applications.

**Say and show:** "The sample application has a React frontend, a Go backend and
a PostgreSQL database. React renders the browser interface. The Go backend
implements registration, login, session and API logic. PostgreSQL stores the
persistent records.

A Helm chart is a reusable Kubernetes package. Each service has its own chart,
so the frontend and backend can be released independently. The Deployment says
which image and how many pod replicas to run. The Service gives those pods a
stable internal endpoint. The Ingress maps an HTTPS hostname to that Service.
Argo CD renders and synchronizes both charts from Git."

**Likely follow-up - Why does Kubernetes need a Service if pods already have IP
addresses?** "Pod IP addresses are temporary and change when pods are replaced.
A Service provides a stable virtual address and load-balances across the
currently Ready pod replicas."

## M64 - Reusable application charts

> **Criterion:** Test and production use identical reusable charts and put
> environment-specific configuration in values files.

**Status: Implemented and Tested**

**Open:** `sample-app-main/backend/helm`, `sample-app-main/frontend/helm` and
their `environments/test.yaml` and `environments/prod.yaml` files.

**Say and show:** "Each service has one chart. Test and production select
different values for hostnames, replicas, resources and immutable image tags;
the templates are shared."

**Explain the evidence:** "A template contains the common structure; a values
file supplies environment-specific inputs. For example, the frontend Ingress
template is identical, while test values provide
`frontend.test-public.hasitha-voyager.website` and production values provide
`www.hasitha-voyager.website`. This avoids copying templates that would drift
apart over time."

**Likely follow-up - Why are image tags in environment values?** "Deployment is
a change in desired environment state. Test can point to a newly built immutable
SHA while production remains on its approved SHA until manual promotion."

## M65 - Public production frontend on root domain

> **Criterion:** Production frontend is publicly available at the root-domain
website, for example `www.example.com`.

**Status: Implemented and Tested**

**After restoration open:** `https://www.hasitha-voyager.website` and show the
valid browser TLS indicator.

**Open before the browser:**
`sample-app-main/frontend/helm/environments/prod.yaml`. Point at the production
host, External DNS annotation and managed-certificate domain.

**Say and show:** "The public user enters `www.hasitha-voyager.website`. Public
DNS resolves that name to the external GKE load balancer. The TLS certificate
proves the server is authorized for the hostname and encrypts the browser
connection. The Ingress selects the frontend Kubernetes Service, which sends
the request to a Ready frontend pod."

**Likely follow-up - Is `www` the root domain itself?** "The registered root is
`hasitha-voyager.website`; `www` is a subdomain under that root. The testing
criteria explicitly use `www.example.com` as the expected production frontend
pattern."

## M66 - Public registration, login and logout

> **Criterion:** Anyone can register, log in and log out in production.

**Status: Implemented but not tested - needs restoration**

**Demo plan:** Create a temporary review account through the production UI,
log in, show the authenticated session page, then log out. Do not reuse an
administrator password.

**Explain what each step proves:** "Registration proves the browser can reach
the frontend, the frontend can call the backend, and the backend can write to
Cloud SQL. Login proves password verification and session creation. Opening the
authenticated page proves the session is returned and accepted on a later
request. Logout proves the session can be invalidated. This is an end-to-end
test across DNS, TLS, load balancing, Kubernetes, application services and the
database."

**Likely follow-up - Why is opening the home page not enough?** "A static page
could load even while the backend or database is broken. Registration and login
exercise the complete request and persistence path."

## M67 - GitLab CI pipeline exists

> **Criterion:** A GitLab CI pipeline exists.

**Status: Implemented and Tested**

**Open:** `.gitlab-ci.yml` and GitLab - Build - Pipelines.

**Point at:** `.gitlab-ci.yml` - show the `stages` list first, then these jobs:
`backend_tests`, `helm_validate`, `terraform_validate`, `build_images`,
`update_test_values`, `deploy_test`, `promote_prod_values`, `deploy_prod`,
`rollback_prod` and `verify_rollback_prod`.

**Say and show:** "CI/CD means Continuous Integration and Continuous Delivery.
**Continuous Integration** automatically tests and validates a Git change so
problems are found before release. **Continuous Delivery** produces a deployable
version and moves it through controlled environments.

This pipeline first tests the Go backend and validates Helm and Terraform. It
then builds immutable frontend and backend images. For the default branch it
updates test's GitOps image values, waits for Argo CD to report the Deployments
Healthy, pauses for a protected manual production decision, updates production,
and again waits for health. Rollback is a separate protected path."

**Likely follow-up - Why use both GitLab CI and Argo CD?** "GitLab performs
event-driven work such as tests, builds and approval. Argo CD continuously
reconciles the cluster from Git. GitLab asks for a desired version; Argo CD is
the cluster-side authority that applies and monitors it."

## M68 - Images built and pushed in CI

> **Criterion:** GitLab CI builds the images and pushes them to the private
> shared registry.

**Status: Implemented and Tested**

**Open:** a successful `build_images` job and Artifact Registry image list.

**Say and show:** "GitLab exchanges its OIDC token through Workload Identity
Federation, builds both Docker images and pushes immutable `$CI_COMMIT_SHA`
tags. No service-account key is stored in GitLab."

**Explain the technical terms:** "OIDC, OpenID Connect, lets GitLab present a
short-lived signed identity token. Workload Identity Federation checks claims
in that token, especially the GitLab project path, and temporarily impersonates
the narrowly scoped GCP CI service account. A commit SHA is the unique hash
identifying a Git commit. Using it as the image tag makes the build immutable
and traceable to exact source."

**Point at:** `.gitlab-ci.yml` - `id_tokens`,
`create-cred-config`, both `docker build` commands and both `docker push`
commands. Then show the same SHA in Artifact Registry.

**Likely follow-up - Why not use the tag `latest`?** "`latest` can point to a
different image tomorrow, so it cannot prove which code is running or support a
reliable rollback. An immutable SHA tag preserves that identity."

## M69 - Manual production approval

> **Criterion:** Production deployment requires manual approval.

**Status: Implemented and Tested**

**Open:** the pipeline graph and `promote_prod_values` job.

**Say and show:** "Test deployment is automatic. Production promotion is a
protected manual job with `allow_failure: false`; we successfully used the
approval step during the original deployment."

**Explain the control:** "Automatic test deployment gives fast feedback.
Production has a larger blast radius and an HA cost, so the same artifact is not
promoted until an authorized person reviews test evidence and clicks the manual
job. Protecting the GitLab production environment limits who can approve it."

**Likely follow-up - Does manual approval change the image?** "No. It promotes
the already built and tested immutable SHA. Rebuilding during promotion could
produce a different artifact and break traceability."

## M70 - Pipeline reports Argo CD deployment failure

> **Criterion:** Misconfigure an Argo CD application and verify that the
> pipeline fails.

**Status: Implemented but not tested - needs restoration**

**Demo plan:** Use a temporary review branch or controlled invalid image tag,
run the deployment verification, and show that Argo CD does not become Healthy
and the CI job exits non-zero. Restore the valid value immediately afterward.

**Safety:** Do this in test, not production. Never leave the invalid desired
state on `main`.

**Explain what proves failure handling:** "A pipeline that always turns green
after issuing a deployment command gives false confidence. The `deploy_test`
job repeatedly hard-refreshes Argo CD until it sees the expected Git revision,
then uses `argocd app wait --health`. If the desired image cannot start or Argo
cannot reconcile it, the command exits non-zero and GitLab marks the job failed.

For the demonstration I introduce a controlled, reversible problem in test,
show the job failure and Argo health message, restore the valid value, and show
recovery. This proves the pipeline reports the deployment result rather than
only reporting that a command was sent."

**Likely follow-up - Why not intentionally fail production?** "The same logic is
used there, but causing a deliberate production outage would add unnecessary
risk. Test proves the feedback path safely."

## M71 - Main-branch automatic test and manual production deployment

> **Criterion:** A code change to the default branch automatically deploys test
> and can be manually promoted to production.

**Status: Implemented and Tested**

**Open:** the successful pipeline that created the `deploy(test)` and
`deploy(prod)` GitOps commits.

**Say and show:** "A main commit built immutable images, updated test values,
waited for the test deployment, and paused for production approval. Approving
production created the production values commit and waited for both production
applications to become healthy."

**Point at the pipeline graph:** Follow one commit from `build_images` to
`update_test_values`, `deploy_test`, the paused `promote_prod_values`, and
`deploy_prod`. Then open the automatically generated `deploy(test)` and
`deploy(prod)` commits and show that they changed image tags in values files.

**Likely follow-up - Why does CI commit deployment values back to Git?** "Argo
CD treats Git as the desired-state source. Changing only a live cluster would be
temporary drift that Argo could reverse. Committing the approved tag keeps the
deployment auditable and reproducible."

## M72 - Rollback without source revert

> **Criterion:** Restore the application to a previous version without using a
> source-code revert.

**Status: Implemented but not tested - needs restoration**

**Demo plan:** Find a previous valid immutable image SHA, start the protected
`rollback_prod` job with `ROLLBACK_IMAGE_TAG=<previous-sha>`, then show:

1. Only the production Helm image values changed.
2. `verify_rollback_prod` waited for Argo CD health.
3. The production application is running the previous image.
4. No application source commit was reverted.

**Explain before running it:** "A rollback restores a previously known-good
deployed artifact. It is different from `git revert` of application source. The
source history may contain a legitimate new commit whose deployment is faulty;
the immediate operational action is to point production at the earlier immutable
image SHA.

The manual rollback job requires `ROLLBACK_IMAGE_TAG`, updates only the
production frontend and backend Helm values, commits that new desired state,
and pushes it. Argo CD deploys the older images, and the verification job waits
for both applications to become Healthy. This preserves a complete audit trail:
the rollback itself is a new configuration commit."

**Likely follow-up - Why roll back both frontend and backend together?** "The
provided job restores both to one previously tested commit SHA, preventing an
untested frontend/backend version mismatch. In a more mature system, an
explicit compatibility policy could allow independent rollback."

---

# Optional Extra criteria - not required for acceptance

These are intentionally outside the 72 mandatory statuses:

- Self-managed GitLab was not selected. GitLab.com is appropriate for this
  short-lived student project and avoids unnecessary cost and maintenance.
- A dedicated VPN was not implemented. Private GKE administration uses the
  authenticated GKE DNS endpoint.
- Public/private DNS, private nodes, Workload Identity, NetworkPolicy, Pod
  security contexts, Binary Authorization, HA, backups and PITR provide useful
  security and resilience beyond the smallest possible implementation.
- Automation, traceability, operations, review and cleanup documentation are
  implemented and can be presented if the reviewer awards Extra points.

---

# Review-day order

Use this shorter order during the live session so the reviewer does not have to
wait for asynchronous systems:

1. Start the temporary DNS and alert demonstrations first.
2. While they reconcile, show README, architecture, projects, IAM, budgets and
   Terraform.
3. Show registry, VPC, NAT, load balancers, GKE pools and namespaces.
4. Show DNS, TLS, Cloud SQL, backups and External Secrets.
5. Return to DNS and Alertmanager and capture their completed results.
6. Show Grafana metrics and generate application logs with register/login/logout.
7. Show the successful GitLab pipeline, manual production approval and images.
8. Perform the controlled test failure.
9. Perform the immutable-image rollback.
10. Confirm both environments are Healthy, then destroy them after the review is
    accepted.

## Final evidence checklist

- [ ] Both clusters Ready and all Argo applications Synced/Healthy
- [ ] Public and private certificate evidence captured
- [ ] Correct node-pool placement captured
- [ ] Internal and external load balancers captured
- [ ] External DNS `dnstest` creation captured
- [ ] ntfy alert captured and test rule restored to `vector(0)`
- [ ] Kubernetes, PostgreSQL and application-log dashboards captured
- [ ] Production register/login/logout completed
- [ ] Controlled GitLab/Argo failure captured and corrected
- [ ] Rollback to previous immutable image captured
- [ ] Final Healthy state captured
- [ ] Destruction plans reviewed and applied after acceptance
