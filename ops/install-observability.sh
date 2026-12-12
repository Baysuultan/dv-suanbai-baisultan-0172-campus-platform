#!/usr/bin/env bash
# Install Prometheus + Grafana (kube-prometheus-stack), MySQL exporter, Loki + Alloy, dashboard and alerts.
# Usage: ops/install-observability.sh
set -euo pipefail
. "$(dirname "$0")/lib.sh"
need helm kubectl aws
M="$(cd "$(dirname "$0")/../monitoring" && pwd)"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo add grafana https://grafana.github.io/helm-charts >/dev/null
helm repo update >/dev/null
kubectl get ns monitoring >/dev/null 2>&1 || kubectl create ns monitoring
kubectl -n monitoring create secret generic grafana-admin \
  --from-literal=admin-user=admin --from-literal=admin-password="$(secret grafana-admin-password)" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null

helm upgrade --install kps prometheus-community/kube-prometheus-stack -n monitoring -f "$M/kube-prometheus-stack-values.yaml" --wait --timeout 10m
helm upgrade --install loki grafana/loki -n monitoring -f "$M/loki-values.yaml" --wait --timeout 10m
helm upgrade --install alloy grafana/alloy -n monitoring -f "$M/alloy-values.yaml" --wait
helm upgrade --install mysql-exporter prometheus-community/prometheus-mysql-exporter -n "$NS" -f "$M/mysql-exporter-values.yaml" --wait

kubectl apply -f "$M/app-monitoring.yaml"
kubectl -n monitoring create configmap hostel-guests-dashboard --from-file="$M/dashboards/hostel-guests.json" \
  --dry-run=client -o yaml | kubectl label --local -f - grafana_dashboard=1 -o yaml | kubectl apply -f -
echo "Grafana: http://<server-ip>/grafana  (user admin, password in Secrets Manager $PREFIX/grafana-admin-password)"
