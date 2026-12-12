# Runbook: demos and evidence for the report

Set once per shell:

```bash
export KUBECONFIG=~/.kube/hostel-guests.yaml
NS=dv-suanbai-baisultan-0172
IP=$(terraform -chdir=infra/terraform output -raw server_public_ip)
```

Take a screenshot (or copy the text output) of every block below into the report section named in brackets.

## Cluster and app [6]
```bash
kubectl get nodes -o wide
kubectl -n $NS get deploy,svc,ingress,hpa,pvc,cronjob
curl -s http://$IP/readyz
curl -s -X POST http://$IP/api/items -H 'content-type: application/json' -d '{"title":"Guest: Aigerim, room 12"}'
```

## HPA at 60 % scaling under load [6]
```bash
kubectl -n $NS get hpa -w &                                   # watch in one terminal
hey -z 3m -c 50 http://$IP/api/items                          # or: while true; do curl -s http://$IP/api/items >/dev/null; done
```
Before/after: REPLICAS goes from 2 up; TARGETS shows `cpu: xx%/60%`.

## Node failure drill [6]
```bash
kubectl drain dv-suanbai-baisultan-0172-agent --ignore-daemonsets --delete-emptydir-data
kubectl -n $NS get pods -o wide                               # app pods moved to the server node
while true; do curl -s -o /dev/null -w '%{http_code}\n' http://$IP/healthz; sleep 1; done   # keeps answering 200
kubectl uncordon dv-suanbai-baisultan-0172-agent
```
(MySQL is pinned to the agent, so /readyz is 503 while it is drained; /healthz and the app stay up. Say so.)

## Rolling update with zero errors, then rollback [6, 12]
```bash
hey -z 90s -c 10 http://$IP/healthz > /tmp/hey.txt &          # load during the update
# merge any small PR -> cd deploys a new :sha     (or: ops/deploy.sh <ecr> <other-sha>)
wait; grep -A5 'Status code distribution' /tmp/hey.txt        # only [200]
kubectl -n $NS rollout history deploy/$NS-app
kubectl -n $NS rollout undo deploy/$NS-app                    # one-command rollback
```

## Database roles and least privilege [7]
```bash
kubectl -n $NS exec -it $NS-mysql-0 -- bash
mysql -uroot -p"$(cat /run/secrets/mysql/root-password)" -e "SHOW GRANTS FOR app_rw; SHOW GRANTS FOR app_ro; SHOW VARIABLES LIKE 'validate_password%';"
mysql -uapp_ro -p"$(cat /run/secrets/mysql/app-ro-password)" campus -e "INSERT INTO items(title) VALUES ('x');"   # ERROR 1142 denied
mysql -uapp_rw -p"$(cat /run/secrets/mysql/app-rw-password)" campus -e "DROP TABLE items;"                         # ERROR 1142 denied
mysql -uroot -p"$(cat /run/secrets/mysql/root-password)" -e "CREATE USER weak@'%' IDENTIFIED BY 'short1';"         # ERROR 1819 policy
```
Endpoint check: `curl -s -X POST http://$IP/api/admin/check-password -H 'content-type: application/json' -d '{"password":"short"}'`

## Backup and restore [2, 7]
```bash
ops/backup.sh                                                 # runs the CronJob once
aws s3 ls s3://$(terraform -chdir=infra/terraform output -raw backup_bucket)/mysql/
aws s3api get-bucket-lifecycle-configuration --bucket $(terraform -chdir=infra/terraform output -raw backup_bucket)
curl -s http://$IP/api/items | head                            # before
kubectl -n $NS exec $NS-mysql-0 -- bash -c 'mysql -uroot -p"$(cat /run/secrets/mysql/root-password)" campus -e "DELETE FROM items;"'
curl -s http://$IP/api/items                                   # empty
ops/restore.sh
curl -s http://$IP/api/items | head                            # data is back
kubectl -n $NS get cronjob $NS-mysql-backup                    # schedule 36 3 * * *
```

## DB not reachable from the internet [4]
```bash
nc -vz -w 5 $IP 3306                                          # times out
nc -vz -w 5 $(terraform -chdir=infra/terraform output -raw agent_private_ip) 3306   # private IP, no route
aws ec2 describe-security-groups --filters Name=group-name,Values=$NS-sg-* --query 'SecurityGroups[].IpPermissions'
```
No keys on VMs: `aws ssm start-session --target <id>` then `curl -s -H "X-aws-ec2-metadata-token: $(curl -sX PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')" http://169.254.169.254/latest/meta-data/iam/info` and `ls ~/.aws` (nothing).

## Secrets and rotation [8]
```bash
aws secretsmanager list-secrets --query "SecretList[?starts_with(Name,'$NS')].Name"
ops/rotate-app-password.sh
curl -s http://$IP/readyz                                     # still ready with the new password
```

## Blocked PR [9]
Open a branch that adds a fake key, e.g. `echo 'aws_secret_access_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"' > leak.txt`, open a PR → `gitleaks` fails → screenshot → delete the file, **close the PR without merging** and delete the branch (keep the history clean). Or: add `PASSWORD_MIN_LENGTH=8` to the CI password job → it fails.

## Alert fired on purpose [10]
```bash
kubectl -n $NS scale statefulset $NS-mysql --replicas=0        # MySQLDown fires in ~1 min, 5xx alert too
# Grafana -> Alerting, or: kubectl -n monitoring port-forward svc/dv-suanbai-baisultan-0172-kps-alertmanager 9093
kubectl -n $NS scale statefulset $NS-mysql --replicas=1
```

## Logs: follow one request_id [11]
```bash
curl -si http://$IP/api/items | grep -i x-request-id
```
Grafana → Explore → Loki: `{namespace="dv-suanbai-baisultan-0172"} | request_id="<id>"`

## Terraform reproducibility [13]
```bash
terraform -chdir=infra/terraform plan            # "No changes."
terraform -chdir=infra/terraform destroy && terraform -chdir=infra/terraform apply   # record it, or show at the defence
```
