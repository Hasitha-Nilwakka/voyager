# Operations guide

## Landing zone

Use a recovery-only root identity and a separate MFA-protected administrator.
Create or import the three GCP projects with `terraform/bootstrap`. Restrict the
Terraform deployer to the roles needed by these configurations; do not use a
downloaded owner key. The first bootstrap apply has local state, so run it from
an encrypted administrator workstation and migrate its state to the new bucket.

Initialize roots with explicit backend files:

```bash
terraform -chdir=terraform/bootstrap init -backend=false
terraform -chdir=terraform/bootstrap apply
terraform -chdir=terraform/bootstrap init -migrate-state -backend-config=backend.hcl
terraform -chdir=terraform/test init -backend-config=backend.hcl
terraform -chdir=terraform/test apply
terraform -chdir=terraform/prod init -backend-config=backend.hcl
terraform -chdir=terraform/prod apply
terraform -chdir=terraform/shared init -backend-config=backend.hcl
terraform -chdir=terraform/shared apply
```

The Argo CD Helm release is the only chart installed by Terraform. Because the
clusters use a private IP endpoint, run the environment applies from a client
with private/VPN reachability or use the IAM-protected GKE DNS endpoint.

## Values that must be replaced

Search for `REPLACE_ME` and `example.com`. Replace project IDs, GitLab repository
URLs, GCP service-account annotations, image repositories, log bucket names,
and public/private domain names. Put the test zone's output name servers in the
production `public_dns_delegations` map, and delegate the production root domain
at the registrar to the production output name servers before waiting for
managed certificates.

## Argo CD bootstrap

Create an Argo CD repository credential out-of-band, then apply the root app:

```bash
kubectl apply -f argocd/root-test.yaml
argocd app sync voyager-test
argocd app wait voyager-test --health --timeout 1200
```

Repeat for production. Do not store the repository password or deploy token in
Git.

## GitLab protected variables

Configure these as masked and protected:

- `GCP_REGION`, `GCP_SHARED_PROJECT_ID`
- `GCP_WIF_AUDIENCE`, `GCP_WIF_PROVIDER`, `GCP_CI_SERVICE_ACCOUNT`
- `GITOPS_PUSH_TOKEN`
- `ARGOCD_TEST_SERVER`, `ARGOCD_TEST_AUTH_TOKEN`
- `ARGOCD_PROD_SERVER`, `ARGOCD_PROD_AUTH_TOKEN`

The Argo CD tokens need only `get`, `sync`, and application-action access to
their own environment. The GitLab project access token needs repository write
access because deployment is represented by image-tag changes in Helm values.
Protect the production environment so only reviewers/maintainers can approve.

## Populate the alert receiver

Pass `alertmanager_receiver_url` as a sensitive Terraform input or create a
Secret Manager version out-of-band:

```bash
printf '%s' "$ALERT_RECEIVER_URL" |
  gcloud secrets versions add voyager-alertmanager --data-file=- \
  --project "$GCP_TEST_PROJECT_ID"
```

Repeat for production. External Secrets mounts the URL and Alertmanager reads it
with `url_file`, so the URL never enters Git.

## DNS automation demonstration

Add `dnstest.<environment-public-domain>` to the frontend ingress hosts and its
`external-dns.alpha.kubernetes.io/hostname` annotation, commit, and sync. Watch:

```bash
kubectl logs -n external-dns deploy/external-dns --follow
gcloud dns record-sets list --zone voyager-test-public
```

Remove the demonstration host afterward; `policy: sync` deletes the record.

## Alert demonstration

Change only `VoyagerTestAlert` from `vector(0)` to `vector(1)`, commit, and sync
`platform-config`. Verify it is Firing in Prometheus and received by the chosen
messenger. Restore `vector(0)` after evidence is captured.

## Backup and recovery

- Cloud SQL automated backups provide daily recovery points.
- Point-in-time recovery replays transaction logs to a chosen timestamp.
- Production keeps 30 backups and 7 days of transaction logs; test keeps 7 and
  1 respectively.
- Terraform state versioning retains previous infrastructure definitions.
- Artifact Registry retains recent immutable image tags.
- GitLab's `rollback_prod` job sets production Helm values to a prior immutable
  image tag and Argo CD verifies Healthy state. This changes deployment
  configuration, not application source.

Practice recovery in test:

```bash
gcloud sql backups list --instance voyager-test-postgres
gcloud sql instances clone voyager-test-postgres voyager-test-restore-check
```

Delete the restore-check instance after validation.

## Cost cleanup

Review budget alerts before every deployment. Both environments are
reproducible and should exist only while the project is being configured or
demonstrated. Inspect and save a destruction plan for each environment:

```bash
terraform -chdir=terraform/test plan -destroy -out=destroy.tfplan
terraform -chdir=terraform/test apply destroy.tfplan

terraform -chdir=terraform/prod plan -destroy -out=destroy.tfplan
terraform -chdir=terraform/prod apply destroy.tfplan
```

Destroy the shared project resources after both environments, then destroy the
bootstrap resources last. Always inspect each plan before applying it. Complete
destruction remains a protected manual operation because it removes the live
review environment.
