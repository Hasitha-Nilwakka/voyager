#!/usr/bin/env sh
set -eu

environment=${1:-}
case "$environment" in
  test)
    project_id=${GCP_TEST_PROJECT_ID:?Set GCP_TEST_PROJECT_ID}
    cluster=voyager-test-gke
    location=europe-north1-a
    location_flag=--zone
    ;;
  prod)
    project_id=${GCP_PROD_PROJECT_ID:?Set GCP_PROD_PROJECT_ID}
    cluster=voyager-prod-gke
    location=europe-north1
    location_flag=--region
    ;;
  *)
    echo "Usage: $0 test|prod" >&2
    exit 2
    ;;
esac

gcloud container clusters get-credentials "$cluster" \
  "$location_flag" "$location" \
  --project "$project_id" \
  --dns-endpoint

kubectl cluster-info
