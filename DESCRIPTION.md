# Voyager in plain language

Voyager turns the Cloud Cartographer recommendation into a real GCP design.
There are three GCP projects: shared holds container images and Terraform state,
test is inexpensive and disposable, and production is highly available. GitLab
builds immutable images. Argo CD pulls the desired configuration from Git and
keeps the clusters aligned with it.

## Why GCP?

Cloud Cartographer compared AWS and GCP and recommended GCP for the first
implementation. GKE Standard meets the requirement for operator-controlled node
pools, `europe-north1` keeps the workload close to Finland, and Cloud SQL,
Artifact Registry, Cloud DNS, Secret Manager, and Workload Identity form a
cohesive managed platform. Helm charts and application images remain portable,
so this choice does not permanently couple the application to GCP.

## Concepts to explain

- Least privilege grants only the actions and resources a person or workload
  needs. It reduces the damage caused by mistakes or compromised credentials.
- A NAT gateway lets private nodes initiate outbound connections while refusing
  unsolicited inbound internet connections.
- Public DNS is resolvable on the internet; private DNS resolves only from the
  attached VPC. Public zones expose application names, while private zones hold
  database and tool names.
- An external load balancer accepts internet traffic. An internal load balancer
  has a private address and is used for tools and private services.
- HA costs more because components run in several zones. Production accepts
  that cost; test favors recoverability and reproducibility instead.
- Point-in-time recovery replays database logs to a precise moment. A daily
  backup is a discrete snapshot and may lose changes since that snapshot.
- External Secrets reads values from Secret Manager and materializes
  short-lived Kubernetes Secrets. Secret values never enter Git.
- External DNS observes Kubernetes ingress resources and maintains Cloud DNS
  records automatically.
- Argo CD continuously compares Git's desired state with cluster state. It
  highlights drift and safely reconciles it.
