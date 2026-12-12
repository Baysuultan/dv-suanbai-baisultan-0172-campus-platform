# 0002. Central logging with Grafana Loki + Grafana Alloy

- Status: accepted
- Date: 2026-12-12

## Context
Variant `logging_stack: loki-alloy`. The app writes one JSON line per request with a `request_id`.
We already run Grafana for metrics.

## Decision
Loki in single-binary mode with filesystem storage (5 Gi PVC) and **7-day retention**
(`limits_config.retention_period: 168h`, compactor retention on). Grafana Alloy runs as a DaemonSet,
discovers pods through the Kubernetes API, keeps only pods of its own node, parses the JSON and stores
`request_id` as structured metadata.

## Consequences
- One UI (Grafana) for metrics and logs; `{app="hostel-guests"} | request_id="<id>"` follows a request.
- 7 days covers "what happened last week" while fitting the 30 GB node disk; longer retention would need S3 storage.
- Alternative: Fluent Bit → CloudWatch Logs (other variant; extra cost and IAM in Learner Lab).
