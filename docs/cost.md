# Cost estimate (us-east-1, on-demand)

| Item | Qty | $/month |
|---|---|---|
| EC2 t3.medium (k3s server, agent) | 2 | ~60.7 |
| EBS gp3 30 GB | 2 | ~4.8 |
| NAT gateway (hourly, low traffic) | 1 | ~32.9 |
| Elastic IPs (public IPv4) | 2 | ~7.3 |
| ECR storage (< 1 GB) | 1 | ~0.1 |
| S3 backups (< 1 GB) | 1 | ~0.1 |
| Secrets Manager | 6 | ~2.4 |
| **Total if left running 24/7** | | **~108** |

Actual use: about one day of running ≈ **$3.6** of Learner Lab credits, then `terraform destroy`.
Pricing Calculator link: <add link>. Teardown proof: <add `terraform destroy` output>.
