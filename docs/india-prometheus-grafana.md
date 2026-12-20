# India AWS and application monitoring (Prometheus + Grafana)

This feature branch is based on `feature/india-regions-cloudwatch`. Mumbai is the primary EKS region (`ap-south-1`); Hyderabad (`ap-south-2`) is the DR region. Transit Gateway remains removed. The existing CloudWatch alarms, logs, dashboards and DR backup monitoring are preserved for comparison.

## Monitoring design

- Existing `kube-prometheus-stack` provides Prometheus, Grafana, Alertmanager, node exporter, kube-state-metrics, Kubernetes dashboards and NGINX ServiceMonitor. The existing application dashboard remains provisioned from a ConfigMap.
- A Terraform-managed Helm release installs YACE (Yet Another CloudWatch Exporter), chart version 0.52.0 (YACE v0.69.0), in the private `monitoring` namespace. It depends on the existing stack so its ServiceMonitor CRD is installed before the exporter.
- The exporter uses IRSA with a dedicated ServiceAccount and narrowly scoped read-only metric permissions in the two regions. No static AWS credentials or public ingress. It polls AWS in the background every 300 seconds; Prometheus scrapes the cached endpoint every 60 seconds.
- Resource discovery is automatic in this dedicated lab account. EC2, NAT and RDS use tagged-resource discovery; EBS, ALB, S3 and custom metrics use CloudWatch ListMetrics with exact dimension combinations, including untagged and dynamically created resources. This covers matching resources across the account in the selected regions, not only resources with Terraform tags. Narrow metrics or scope before using a shared production account.
- CloudWatch is still the source of AWS infrastructure data. Prometheus stores the exported metric samples; Grafana queries Prometheus (not a direct CloudWatch datasource). Retain node exporter, kube-state-metrics and NGINX metrics for application/Kubernetes monitoring.

| Service | Baseline metrics |
|---|---|
| EC2 | CPU, status check failure, network bytes; existing CWAgent guest memory and root filesystem metrics for bastion/private EC2 |
| EBS | Read/write ops and bytes, queue length, including EKS PVs with published metrics |
| RDS | CPU, freeable memory, free storage, connections, read/write latency, optional replica lag |
| NAT | Outbound bytes, active connections, drops, port errors |
| ALB | Requests, response time, healthy/unhealthy hosts, ELB 5xx and target 5xx |
| S3 | Daily BucketSizeBytes and NumberOfObjects |
| Hyderabad DR | Existing custom BackupHealthy and RecoveryPointAgeMinutes metrics; Lambda invocation/error metrics and optional RDS replica lag |
| Kubernetes and app | Existing nodes, pods, container CPU/memory, replicas, HPA, restarts, NGINX availability, requests and connections |

Two new dashboards (AWS Infrastructure and Hyderabad DR) and representative infrastructure alerts are created automatically with the addons root. Alerts evaluate in Prometheus and route to the existing Alertmanager; an external notification receiver (email/Slack/etc.) is **not** configured by this feature. Existing native AWS security/audit alarms and logs continue separately; this is a metrics baseline, not exhaustive IAM, VPC flow log, CloudTrail, ECR, Secrets Manager, or application log/tracing coverage.

## Tomorrow: fresh build only after reviewing the plans

No AWS infrastructure was applied as part of this code change. The following commands are for the operator, not a CI auto-deploy.

### 1. Checkout and prerequisites

Run from WSL. Ensure Terraform (>=1.10), AWS CLI, kubectl, Helm, Docker, Git and envsubst (gettext) are installed. Use the intended account and a versioned, encrypted Mumbai state bucket with public access blocked. Ensure Hyderabad is opted in and the Mumbai EC2 key pair and AMI are valid. Keep all real backend.hcl and terraform.tfvars files local, never commit credentials or plan files.

```bash
cd ~/Production-v2
git status --short
git fetch origin
git switch --track origin/feature/india-regions-prometheus-grafana
export AWS_PROFILE=production-v2
export AWS_REGION=ap-south-1
export AWS_DEFAULT_REGION=ap-south-1
aws sts get-caller-identity
aws ec2 describe-regions --all-regions --query "Regions[?RegionName=='ap-south-2'].{Region:RegionName,Status:OptInStatus}"
```

If the feature branch exists locally, use `git switch feature/india-regions-prometheus-grafana`. Do not discard local modifications. Confirm the account is the intended one, the state keys are correct, and there are no residual resources that would conflict with a fresh state. The branch retains your existing India state keys (not new keys for every feature branch).

### 2. Apply infrastructure

The infrastructure root provisions AWS resources, including existing CloudWatch configuration. Edit the real local .tfvars and .hcl only after copying examples if missing. Confirm `aws_region=ap-south-1`, `dr_region=ap-south-2` and the actual state bucket, key pair, AMI, CIDR, Jenkins state bucket and access principal. Do not enable optional DR features simply to test monitoring; enable cross-region backups only if desired (and supported in the account).

```bash
cd ~/Production-v2/terraform/environments/prod/infra
test -f backend.hcl || cp backend.hcl.example backend.hcl
test -f terraform.tfvars || cp terraform.tfvars.example terraform.tfvars
# Edit backend.hcl and terraform.tfvars with your actual settings first.
terraform init -reconfigure -backend-config=backend.hcl
terraform validate
terraform plan -out=infra.tfplan
# Review the plan carefully before running:
terraform apply infra.tfplan
export CLUSTER_NAME="$(terraform output -raw eks_cluster_name)"
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region ap-south-1
kubectl get nodes -o wide
```

Wait for nodes to be Ready and verify adequate CPU/memory and EBS CSI support. Do not proceed if the plan targets the wrong account/region or destructive/unexpected changes.

### 3. Apply addons (includes all monitoring configuration)

Use the same state bucket and the infra state's exact key in addons terraform.tfvars. The new variable `dr_region` defaults to Hyderabad; match the infra setting.

```bash
cd ~/Production-v2/terraform/environments/prod/addons
test -f backend.hcl || cp backend.hcl.example backend.hcl
test -f terraform.tfvars || cp terraform.tfvars.example terraform.tfvars
# Edit backend.hcl and terraform.tfvars (state bucket / state key).
read -rsp 'Grafana admin password (16+ chars): ' TF_VAR_grafana_admin_password
echo
export TF_VAR_grafana_admin_password
terraform init -reconfigure -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out=addons.tfplan
# Review the plan carefully before running:
terraform apply addons.tfplan
unset TF_VAR_grafana_admin_password
kubectl -n monitoring get deploy,pods,svc,pvc,servicemonitors,prometheusrules
kubectl -n monitoring rollout status deployment/aws-cloudwatch-exporter --timeout=5m
```

The state and saved plan contain sensitive values, including the Grafana Secret. Store securely and remove local saved plans when no longer needed.

### 4. Bootstrap and deploy the existing application

The India branch intentionally manages production namespace and security bootstrap separately from the Jenkins-scoped workloads Terraform root. As the cluster provisioning admin, apply the existing namespace/security YAML after addons, substituting only the two ARN placeholders.

```bash
cd ~/Production-v2
export RDS_SECRET_ARN="$(terraform -chdir=terraform/environments/prod/infra output -raw rds_secret_arn)"
export APP_SECRETS_ROLE_ARN="$(terraform -chdir=terraform/environments/prod/addons output -raw app_secrets_role_arn)"
kubectl apply -f kubernetes/prod/00-namespace/namespace.yaml
for file in kubernetes/prod/01-security/*.yaml; do
  envsubst '${RDS_SECRET_ARN} ${APP_SECRETS_ROLE_ARN}' < "$file" | kubectl apply -f -
done
unset RDS_SECRET_ARN APP_SECRETS_ROLE_ARN

IMAGE_TAG="nginx-metrics-$(date +%Y%m%d%H%M%S)"
bash scripts/build-push-production-app.sh "$IMAGE_TAG"
cd terraform/environments/prod/workloads
test -f backend.hcl || cp backend.hcl.example backend.hcl
test -f terraform.tfvars || cp terraform.tfvars.example terraform.tfvars
# Edit backend.hcl and set alb_admin_cidr to your current public IPv4 /32.
terraform init -reconfigure -backend-config=backend.hcl
terraform validate
terraform plan -var="image_tag=$IMAGE_TAG" -out=workloads.tfplan
# Review the plan carefully before running:
terraform apply workloads.tfplan

kubectl -n production rollout status deployment/nginx
kubectl -n production get pods,svc,ingress
```

The new ALB metrics are discovered automatically after the controller creates the load balancer and CloudWatch publishes telemetry. The separate existing native CloudWatch ALB monitoring root can still be applied after the ALB and target group exist if desired; it is not required for YACE. No Jenkins changes are required for this feature.

### 5. Verify metrics, dashboards and alerts

Use separate terminals for the port forwards:

```bash
kubectl -n monitoring logs deployment/aws-cloudwatch-exporter --tail=100
kubectl -n monitoring port-forward svc/aws-cloudwatch-exporter 5000:80
# From another terminal: inspect exported metric names.
curl -fsS http://127.0.0.1:5000/metrics | grep -E '^aws_(ec2|ebs|rds|natgateway|applicationelb|s3|cwagent|productionv2_dr)_'
```

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090
```

Open http://localhost:9090/targets. Verify the exporter and production-nginx targets are UP; then use the Prometheus expression browser with `aws_ec2_cpuutilization_average`, `aws_ebs_volume_read_ops_sum`, `aws_rds_cpuutilization_average`, `aws_natgateway_active_connection_count_maximum`, `aws_applicationelb_healthy_host_count_minimum`, `aws_s3_number_of_objects_average`, `aws_productionv2_dr_backup_healthy_minimum` (if DR backup is enabled), and `nginx_up`. Check /rules and /alerts on Prometheus. An UP exporter only proves HTTP scraping; also check that AWS metrics contain real values and expected region/dimension labels.

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
```

Log into http://localhost:3000 as admin using the password selected earlier. Find **Production-v2 AWS Infrastructure**, **Production-v2 Hyderabad DR**, and the existing **Production-v2 Application Monitoring** dashboards. Compare one or two metrics with the native CloudWatch console at the same region, statistic and period. To test alert routing, use a temporary deliberately firing PrometheusRule scoped to the lab, then remove it; do not deliberately break production resources.

### Operational limitations and cost

- CloudWatch may delay data after a fresh resource is created. Exporter selects the latest completed five-minute period with a delay; its samples are not real-time. S3 publishes daily storage metrics and may need 24–48 hours. DR checks only run every 30 minutes when enabled; DR and replica panels can be empty when corresponding resources are disabled. ALB error metrics can be absent without traffic/errors. Never interpret no data as zero or healthy.
- Metrics with CloudWatch Sum statistics are per-period gauges here, not monotonic Prometheus counters; dashboard graphs do not apply rate() or sum_over_time() to those gauges.
- DR alert rules evaluate actual backup metric values; absent DR data is not automatically alarmed because backups are optional. Existing native CloudWatch DR alarms remain authoritative for that check.
- The account/region-specific CloudWatch API requests (particularly GetMetricData metrics requested), custom CWAgent metric charges, existing EKS compute, EBS persistent volumes, and native monitoring can incur AWS charges. Check the exporter API activity panel and AWS Billing; keep collection scope narrow for experiments.
- Full deployment, IAM authentication, metric freshness and alert/dashboards require the live validation above. Static configuration does not prove they will work in this account.

## Cleanup

Destroy the existing optional native ALB monitoring root (if used), workloads, and addons before infra, using their existing state configuration. The separate exporter is removed when destroying the addons root. Leave the state bucket intact. Existing namespace/security bootstrap YAML can be removed after workloads if appropriate; never delete the cluster before destroying its Kubernetes/Helm-managed resources.

Upstream references: [YACE configuration v0.69.0](https://github.com/prometheus-community/yet-another-cloudwatch-exporter/blob/v0.69.0/docs/configuration.md), [YACE chart 0.52.0](https://github.com/prometheus-community/helm-charts/releases/tag/prometheus-yet-another-cloudwatch-exporter-0.52.0).
