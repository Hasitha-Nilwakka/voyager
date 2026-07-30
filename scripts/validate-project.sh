#!/usr/bin/env sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

required_files="
README.md
.gitlab-ci.yml
terraform/bootstrap/main.tf
terraform/shared/main.tf
terraform/test/main.tf
terraform/prod/main.tf
argocd/test-values.yaml
argocd/prod-values.yaml
sample-app-main/backend/helm/Chart.yaml
sample-app-main/frontend/helm/Chart.yaml
platform/config/templates/dashboards.yaml
platform/storage-class/templates/storage-class.yaml
docs/requirements-traceability.md
docs/review-guide.md
"

for file in $required_files; do
  if [ ! -f "$file" ]; then
    echo "Missing required file: $file" >&2
    exit 1
  fi
done

helm lint sample-app-main/backend/helm
helm lint sample-app-main/frontend/helm
helm lint platform/config
helm lint platform/storage-class
helm lint argocd

helm template backend-test sample-app-main/backend/helm \
  -f sample-app-main/backend/helm/environments/test.yaml >/dev/null
helm template backend-prod sample-app-main/backend/helm \
  -f sample-app-main/backend/helm/environments/prod.yaml >/dev/null
helm template frontend-test sample-app-main/frontend/helm \
  -f sample-app-main/frontend/helm/environments/test.yaml >/dev/null
helm template frontend-prod sample-app-main/frontend/helm \
  -f sample-app-main/frontend/helm/environments/prod.yaml >/dev/null
helm template platform-test platform/config \
  -f platform/config/values-test.yaml >/dev/null
helm template platform-prod platform/config \
  -f platform/config/values-prod.yaml >/dev/null
helm template storage-class platform/storage-class >/dev/null
helm template voyager-test argocd -f argocd/test-values.yaml >/dev/null
helm template voyager-prod argocd -f argocd/prod-values.yaml >/dev/null

if command -v terraform >/dev/null 2>&1; then
  terraform fmt -check -recursive terraform
else
  echo "Terraform is not installed; skipped terraform fmt check."
fi

if rg -n --hidden \
  -g '!sample-app-main/backend/.env' \
  -g '!sample-app-main/backend/.env.test' \
  -g '!scripts/validate-project.sh' \
  -g '!.git/**' \
  '(BEGIN (RSA|OPENSSH|EC) PRIVATE KEY|AIza[0-9A-Za-z_-]{35}|-----BEGIN PRIVATE KEY-----)' .; then
  echo "Potential credential material found." >&2
  exit 1
fi

echo "Voyager static validation passed."
