# Terraform: hostel-guests platform (AWS, Learner Lab)

Creates everything with prefix `dv-suanbai-baisultan-0172`:

| Resource | Variant value |
|---|---|
| VPC `…-vpc` | `10.183.0.0/16`, public `10.183.1.0/24`, private `10.183.2.0/24` |
| k3s server EC2 (public subnet, Elastic IP) | runs Traefik ingress, only 80/443 open to the internet |
| k3s agent EC2 (private subnet, NAT out only) | MySQL is pinned here, no public IP |
| ECR `…-hostel-guests` | immutable tags (git SHA + semver), scan on push |
| S3 `…-backups-<account>` | lifecycle: `mysql/` expires after **30** days |
| Secrets Manager `…/*` | placeholders; values set by `ops/secrets-init.sh` |

No SSH keys, no SSH port: nodes are reached with SSM Session Manager. Nodes use
`LabInstanceProfile` (Learner Lab cannot create IAM roles), so no cloud keys live on any VM.

## Deploy from zero

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars   # set admin_cidr to your IP/32
terraform init
terraform apply
../../ops/get-kubeconfig.sh                    # writes ~/.kube/hostel-guests.yaml
```

## Destroy

```bash
terraform destroy
```

State is local and gitignored (`*.tfstate`, `*.tfvars`).
