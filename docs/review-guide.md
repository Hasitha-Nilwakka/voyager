# Reviewer demonstration

## 1. Repository and architecture

Show the README diagram and the separation between bootstrap, shared, reusable
environment module, test/prod roots, application charts, platform values, and
Argo CD app-of-apps.

Explain that GCP was selected by Cloud Cartographer for Finland-region
proximity, GKE cost characteristics, and integrated managed services, while
Helm and PostgreSQL preserve portability.

## 2. Identity, billing, and accounts

Show the three projects and budget thresholds. Demonstrate MFA on human
identities without revealing recovery material. Explain why the root identity
is not used daily and how Workload Identity removes static workload keys.

## 3. Network, GKE, and database

Run:

```bash
./scripts/review-status.sh
gcloud compute networks subnets list
gcloud compute routers nats list --router voyager-test-router --region europe-north1
gcloud sql instances describe voyager-prod-postgres
```

Point out private CIDRs, Cloud NAT, private nodes, the private control-plane IP,
the three labeled pools, three production zones, regional production Cloud SQL,
private database address, encryption, daily backups, and PITR.

## 4. DNS, certificates, and load balancers

Show public and private Cloud DNS zones, the public Certificate Manager
certificate, the private CAS certificate, application external ingress, and
Grafana's internal load balancer. Perform the DNS automation procedure from
`operations.md`.

## 5. GitOps and secrets

Show the root Application, child Applications, sync waves, and Healthy/Synced
status. Inspect the ClusterSecretStore and ExternalSecret status. It is safe to
show Secret names and metadata; never print Secret values.

## 6. Monitoring and logging

Open the four provisioned dashboards:

- Kubernetes: Ready pod count and node CPU
- PostgreSQL: exporter availability and database size
- Cloud SQL: provider CPU utilization and disk bytes used
- Application logs: all frontend/backend logs from `sample-app`

Register, log in, and log out, then show the corresponding Loki entries. Show
Prometheus, Loki, and Google Cloud Monitoring data sources. Trigger the
controlled alert described in `operations.md`.

## 7. CI/CD and rollback

Push a harmless frontend text/color change to `main`. Show tests, image pushes,
the values commit, test Argo CD sync/wait, and the protected manual production
approval. Intentionally break an Argo application target revision on a review
branch to prove the deploy job fails.

Run `rollback_prod` with the prior immutable commit tag. Show that Helm values,
not application source, changed and that Argo CD returned both applications to
Healthy.
