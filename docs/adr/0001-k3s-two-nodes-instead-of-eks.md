# 0001. k3s on two EC2 nodes instead of EKS

- Status: accepted
- Date: 2026-12-12

## Context
The variant says `cluster: managed-k8s-if-credits`: EKS/GKE with ≥ 2 nodes if credits allow,
otherwise fall back to `k3s-2-nodes`. The only cloud available is AWS Academy Learner Lab:
it cannot create the IAM roles EKS needs (cluster role, node role), sessions expire every few
hours, and credits are limited (EKS control plane alone is about $73/month).

## Decision
Fall back to **k3s-2-nodes**: one server VM in the public subnet (ingress) and one agent VM in the
private subnet (database), both created by Terraform and bootstrapped by user data.

## Consequences
- Real multi-node cluster: the node failure drill is possible (drain/stop the agent).
- We operate the control plane ourselves (k3s upgrades, etcd/sqlite backup) — acceptable for a course project.
- Traefik and metrics-server come with k3s, so Ingress and HPA work without extra installs.
- Alternatives: EKS (not possible in Learner Lab, expensive), kind/k3d locally (not "on cloud VMs", half points).
