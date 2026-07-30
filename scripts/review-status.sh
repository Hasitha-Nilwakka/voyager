#!/usr/bin/env sh
set -eu

kubectl get nodes -L cloud.google.com/gke-nodepool,topology.kubernetes.io/zone
kubectl get pods -A -o wide
kubectl get ingress -A
kubectl get externalsecret,secretstore,clustersecretstore -A
kubectl get applications -n argocd
kubectl get prometheusrule -A
