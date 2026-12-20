# India CloudWatch-only infrastructure and application monitoring

This branch is based on `feature/india-regions-cloudwatch`. Use it for a **fresh infrastructure build**, not an in-place conversion of a running Prometheus/Grafana stack. The two experiments must not share a live Terraform state or run concurrently with the same resource names. Destroy and verify the first experiment before switching, or use independently isolated accounts/names and state.

## Architecture

- Mumbai (`ap-south-1`): existing AWS native infrastructure metrics and CloudWatch Agent on EC2/bastion, infrastructure dashboard and SNS; VPC Flow Logs, CloudTrail, security EventBridge notifications, RDS and EKS control-plane logs remain unchanged. EKS now uses the AWS-managed `amazon-cloudwatch-observability` add-on (Enhanced Container Insights, Classic) and Fluent Bit for node/workload telemetry and centralized logs.
- Hyderabad (`ap-south-2`): existing DR VPC and security event monitoring; existing cross-region automated database backup health/age dashboard, Lambda and notifications **only when** `enable_cross_region_backups=true`. Check region/service support, permissions and costs before enabling backup replication. There is no Hyderabad EKS cluster in the baseline. Optional replicas and non-created resources will not emit metrics.
- NGINX: a new access log format records HTTP status and request duration without query strings, headers, or client addresses. Fluent Bit sends stdout/stderr to CloudWatch Logs. Three log metric filters publish request, 4xx and 5xx counts for the production NGINX container. The dashboard also queries p95 request duration from logs.
- ALB: after the Ingress controller creates the ALB and target group, the separate monitoring root creates the existing native ALB dashboard and alarms. The single target group is discovered by cluster/Ingress ownership tags; supply `target_group_arn` if the lookup is ambiguous.
- No Prometheus server, Grafana, Prometheus exporter or Alertmanager in this branch. The existing encrypted EBS StorageClass and all other platform add-ons remain. Application Signals tracing is intentionally disabled (NGINX static app). Distributed tracing/business-level metrics would require application instrumentation.

## Fresh build tomorrow

Only perform the following when actually ready to create AWS resources. Today commit and push the code only.

1. Before applying, choose the India AWS profile, verify account and both regions, and set real ignored local backend/tfvars files in each root based on its example. Existing remote state is Mumbai; **do not run against a live Prometheus experiment's state**. Set `cloudwatch_alert_email` in infra and confirm SNS subscriptions after creation. If a previous run retained Container Insights log groups, import them into the addons state before apply, or use a deliberately new isolated cluster name. Do not delete logs merely to resolve an import conflict.
2. `terraform/environments/prod/infra`: initialize, validate, plan, inspect and apply. Keep Mumbai/Hyderabad default regions, no Transit Gateway. Wait for EKS nodes to be Ready. The existing infra root owns the regional infrastructure/security/DR alarms and topics.
3. `terraform/environments/prod/addons`: set `state_bucket` and `infra_state_key` to the actual infra backend settings. Remove any obsolete Grafana password entry from local tfvars. Initialize, validate, plan, inspect and apply. The add-on selects the AWS default compatible version for the cluster unless an explicit version is supplied; record the resolved version and pin it in tfvars if repeatability is required. CloudWatchAgentServerPolicy is attached via IRSA; the log group retention is 7 days by default. Verify agent/Fluent Bit pods are running on both ordinary and tainted frontend nodes before deploying workloads.
4. From repository root, build a **new immutable image tag** using `bash scripts/build-push-production-app.sh "nginx-cloudwatch-1"` (set AWS_PROFILE to the India account profile first). The new NGINX config must be in the image. Do not reuse the old Prometheus image tag.
5. `terraform/environments/prod/workloads`: set the local allowed ALB admin IPv4 CIDR, cluster name and image tag. Initialize, validate, plan, inspect and apply. Wait for rollout and the ALB to become healthy. Follow the repository's existing application/security provisioning instructions for namespace, IAM/RBAC and secrets.
6. `terraform/environments/prod/monitoring`: set the actual state bucket, infra state key and backend configuration. Run this root only after the ALB and target group exist. `enable_alb_monitoring=true` is the default here. If an existing local tfvars file sets false, change it. With multiple target groups, set the correct target group ARN explicitly. Initialize, validate, plan and apply.
7. Verify the CloudWatch dashboards and alarms in Mumbai and, when backup monitoring is enabled, Hyderabad. Confirm SNS email subscriptions (including regional topics).

For every root the Terraform sequence is:

```bash
terraform init -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out=tfplan
# Review the plan carefully before continuing.
terraform apply tfplan
```

## Validation checklist

Run with the intended AWS profile from the repository root:

```bash
CLUSTER_NAME="$(terraform -chdir=terraform/environments/prod/infra output -raw eks_cluster_name)"
aws eks update-kubeconfig --region ap-south-1 --name "$CLUSTER_NAME"
kubectl get nodes -o wide
kubectl get pods,daemonsets -n amazon-cloudwatch -o wide
aws eks describe-addon --region ap-south-1 --cluster-name "$CLUSTER_NAME" \
  --addon-name amazon-cloudwatch-observability --query 'addon.{Status:status,Version:addonVersion}'
kubectl rollout status deployment/nginx -n production
kubectl logs -n production deployment/nginx --tail=20
aws logs describe-log-groups --region ap-south-1 \
  --log-group-name-prefix "/aws/containerinsights/$CLUSTER_NAME/"
aws cloudwatch list-metrics --region ap-south-1 --namespace ContainerInsights \
  --dimensions Name=ClusterName,Value="$CLUSTER_NAME"
aws cloudwatch list-metrics --region ap-south-1 \
  --namespace "ProductionV2/$CLUSTER_NAME/Application"
aws cloudwatch describe-alarms --region ap-south-1 --alarm-name-prefix prod-eks-
```

Generate a few normal requests and a harmless 404 against your **own** ALB from the configured allowed CIDR. Verify access log samples contain `cw_access method=GET status=200 request_time=...` and status 404. Check the application log group and request/error metrics. Metric filters only evaluate **new** log events. A healthy static NGINX app might never produce a 5xx; do not intentionally break live infrastructure just to create one. CloudWatch can take several minutes to populate data. Use a controlled lab test or test-metric-filter before validating the 5xx alarm.

Check in the CloudWatch console:
- Dashboards: existing Mumbai infrastructure and ALB dashboards, new `prod-mumbai-eks-application`, existing Hyderabad backup dashboard if enabled.
- Container Insights: nodes, namespaces, workloads, pods, container CPU/memory, restarts and health.
- Logs Insights, application log group: filter production/nginx logs; inspect request duration and status. Compare ALB 4xx/5xx with app counts (not necessarily identical; probes excluded, ALB-generated errors can differ).
- Alarms: cluster node CPU/memory/filesystem, failed nodes, low running NGINX pods, five 5xx in five minutes, previous infrastructure/ALB/DR alarms. Baseline thresholds are examples, not measured SLAs. Missing telemetry is not treated as an application failure during setup; explicitly verify data is present.
- DR: verify backup recovery point age/health in Hyderabad only when cross-region backup replication was enabled and has completed.

## Cost and cleanup

Container Insights enhanced observations, logs ingestion/retention, custom metrics, dashboard widgets and alarms, and DR backups may incur charges. Keep the run short and check billing. Logs retention controls storage, not ingestion. Destroy in this order: monitoring (ALB-specific), workloads, addons, infra. Inspect both India regions for leftovers, including CloudWatch log groups and backups; preserve the Terraform state bucket. This branch is a metrics/logs/alerts baseline, not exhaustive coverage of every AWS service or a full distributed tracing/APM implementation.

References:
- https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/install-CloudWatch-Observability-EKS-addon.html
- https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Container-Insights-metrics-enhanced-EKS.html
- https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/
