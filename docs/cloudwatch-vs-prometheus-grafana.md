# AWS CloudWatch vs Prometheus and Grafana — Production-v2

**Comparison date:** 25 December 2026
**Lab runs:** 23 December (Prometheus/Grafana) and 24 December 2026 (CloudWatch)
**Scope:** AWS infrastructure, Kubernetes, NGINX application, cross-region backup observability and cost.

## 1. Executive summary

Two monitoring approaches were implemented and validated in separate feature branches of Production-v2:

- The Prometheus/Grafana experiment used a self-managed Kubernetes monitoring stack and YACE (Yet Another CloudWatch Exporter) to consume AWS-native metrics.
- The CloudWatch experiment used AWS-managed monitoring services, Enhanced Container Insights and Fluent Bit to collect infrastructure, Kubernetes and application telemetry.
- CloudWatch provided centralized NGINX logs in the tested scope; the Prometheus/Grafana implementation provided flexible metrics, PromQL and dashboards, but Loki and external Alertmanager receivers were not implemented.
- The Cost Explorer results show different cost drivers, not a controlled proof that either stack is cheaper.

The recommended next design for a Kubernetes-heavy AWS estate is to evaluate a hybrid model: native CloudWatch for managed AWS services and security/audit telemetry, Prometheus for Kubernetes and instrumented applications, and Grafana as an optional unified dashboard interface. This is a proposed architecture, not an additional deployed experiment.

## 2. Environment and experiment design

| Item | Prometheus and Grafana | CloudWatch |
|---|---|---|
| Branch | [feature/india-regions-prometheus-grafana](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-prometheus-grafana) | [feature/india-regions-cloudwatch-full](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-cloudwatch-full) |
| Run date | 23 Dec 2026 | 24 Dec 2026 |
| Primary region | Mumbai (ap-south-1) | Mumbai (ap-south-1) |
| DR region | Hyderabad (ap-south-2) | Hyderabad (ap-south-2) |
| EKS and NGINX | Primary region | Primary region |
| DR strategy | Cross-region automated RDS backup replication, not an active DR replica | Same |
| Provisioning | Terraform, Helm, Kubernetes workloads | Terraform, EKS add-on, Kubernetes workloads |
| State | Separate sequential experiments; previously deployed resources destroyed before reusing the backend | Same |

The common platform included a multi-AZ VPC, EC2/bastion, NAT Gateway, EKS, ALB, EBS, RDS MySQL and S3. No Transit Gateway was used. The CloudWatch branch also retained the global IAM security-event notification infrastructure in us-east-1. Both runs were torn down after testing; billing and retained state storage are separate considerations. These are lab deployments, not production readiness or performance certifications. Do not apply the two feature branches concurrently against the same live Terraform state or resource names.

## 3. Monitoring architectures

### 3.1 Prometheus and Grafana

```mermaid
flowchart LR
    AWS["AWS managed resources"] --> CW["CloudWatch native metrics"]
    EC2["Standalone EC2 guest metrics"] --> AG["CloudWatch Agent"]
    AG --> CW
    DR["Hyderabad backup health / Lambda"] --> CW
    CW --> YACE["YACE: poll AWS every 300s"]
    YACE -->|"Scrape cache every 60s"| PROM["Prometheus TSDB"]
    K8S["Kubelet / cAdvisor, node exporter, kube-state-metrics"] --> PROM
    NGINX["NGINX exporter / ServiceMonitor"] --> PROM
    PROM --> GRAF["Grafana dashboards"]
    PROM --> RULES["Prometheus alerting rules"]
    RULES --> AM["Alertmanager"]
```

Terraform-managed Helm deployments install kube-prometheus-stack (Prometheus, Grafana, Alertmanager, Prometheus Operator, node exporter and kube-state-metrics) and YACE. A ServiceMonitor exposes the exporter to Prometheus. YACE authenticates with a dedicated read-only IRSA role and targets the Mumbai and Hyderabad regions. The exporter reads CloudWatch metrics; it does not replace CloudWatch as the source of AWS-native service data.

The 60-second scrape interval does not improve the underlying AWS metric publication interval or the five-minute exporter polling interval. Resource discovery and metric dimensions must be scoped appropriately; a successful exporter scrape alone does not prove the presence or freshness of source metrics.

The lab also configured EKS managed scheduler/controller-manager metrics scraping. Native AWS logs, audit/security and baseline alarms remained separate from the Prometheus/Grafana pipeline.

### 3.2 AWS CloudWatch

```mermaid
flowchart LR
    AWS["AWS managed resources"] --> CW["CloudWatch Metrics"]
    EC2["Standalone EC2"] --> AG["CloudWatch Agent"]
    AG --> CW
    EKS["EKS node / pod / container"] --> CI["Enhanced Container Insights"]
    CI --> CW
    APP["NGINX stdout / stderr"] --> FB["Fluent Bit"]
    FB --> LOGS["CloudWatch Logs"]
    LOGS --> FILTER["Log metric filters"]
    FILTER --> CW
    LOGS --> LI["Logs Insights"]
    DR["Hyderabad backup monitor Lambda"] --> CW
    CW --> DASH["CloudWatch dashboards"]
    LI --> DASH
    CW --> ALARM["CloudWatch Alarms"]
    ALARM --> SNS["SNS"]
    EV["Security events / EventBridge"] --> SNS
    CT["CloudTrail audit"] --> S3["Audit S3 bucket"]
```

The EKS managed amazon-cloudwatch-observability add-on (v8.0.1-eksbuild.1 in the validated run) installed CloudWatch Agent and Fluent Bit. The add-on was ACTIVE with no health issues, and five agent pods and five Fluent Bit pods were ready across five Linux nodes. IRSA grants publishing permissions; no static AWS credentials are required inside the monitoring pods.

Four Container Insights log groups were verified with seven-day retention: application, dataplane, host and performance. Other infrastructure logs included EKS control-plane logs, VPC Flow Logs, RDS error/slow-query logs and the DR monitor Lambda log group.

The NGINX application emitted structured access logs, for example:

```text
cw_access method=GET status=200 request_time=0.000
cw_access method=GET status=404 request_time=0.000
```

Three log metric filters publish RequestCount, HTTP4xxCount and HTTP5xxCount in the custom application namespace. Logs Insights computes p95 request latency from request_time. Probe traffic and sensitive request fields are excluded from the custom access log format. Logs and request/error metrics were validated with normal requests and intentional 404s, not a deliberate 5xx outage or sustained load test.

## 4. Coverage comparison

| Resource / signal | CloudWatch experiment | Prometheus/Grafana experiment |
|---|---|---|
| EC2 | CPU and status checks; guest memory and root filesystem via agent | CPU, status, network and guest metrics via CloudWatch/YACE |
| EBS | Read/write operations and bytes, queue length, stalled I/O | Read/write operations and bytes, queue length |
| RDS MySQL | CPU, connections, free storage, freeable memory | CPU, connections, free storage, freeable memory, read/write latency |
| NAT Gateway | Port allocation errors and packet drops | Traffic, active connections, packet drops, port errors |
| ALB | Requests, connections, processed bytes, latency, healthy/unhealthy targets, ELB/target errors | Requests, latency, target health, ELB/target errors via YACE |
| S3 | Daily bucket size and object count configured; datapoints not yet verified in CloudWatch validation | Daily bucket size and object count configured |
| EKS | Container Insights node/pod/container resources and health; control-plane logs | Node exporter, kubelet metrics, kube-state-metrics, scheduler/controller-manager metrics |
| Kubernetes workloads | Pod health/status, replicas and resource metrics | Pod/deployment state, HPA, restarts, storage and resource metrics |
| NGINX | Running pods, CPU/memory, request and HTTP error counts, log-derived p95 latency | Availability, request counts/rates and connections |
| Application logs | Fluent Bit to CloudWatch Logs; Logs Insights | No centralized application logging stack deployed; Loki is a possible extension |
| DR | BackupHealthy, RecoveryPointAgeMinutes, Lambda invocations/errors | Same DR metrics imported via YACE |
| Security/audit | EventBridge/SNS, CloudTrail to S3, security and infrastructure logs | Existing native AWS security/audit pipeline retained |
| Distributed traces / business metrics | Not implemented | Not implemented |

This compares the scope configured in the actual branches. Configuration does not guarantee live data for every metric. S3 metrics are daily, ALB error metrics may be absent without errors, and optional replica metrics are not applicable to the deployed backup-only DR baseline.

## 5. Dashboard, alert and troubleshooting validation

| Validation | Prometheus/Grafana | CloudWatch |
|---|---|---|
| Custom dashboards | 3 | 4 |
| Alert configuration | 18 custom rules (16 infrastructure/DR and 2 application) | 31 metric alarms (28 Mumbai, 3 Hyderabad) |
| Notification path | Prometheus to Alertmanager verified; external email/Slack receiver pending | SNS topics and subscriptions configured; test publish accepted, email receipt not verified |
| DR backup health | 1 (healthy) | 1 (healthy) |
| Observed recovery point age | Approximately 16.9 minutes | Approximately 15–15.5 minutes |
| Latest observed Lambda errors | 0 | 0 |
| DR restore / failover test | Pending | Pending |

Prometheus/Grafana custom dashboards:

- Production-v2 Application Monitoring
- Production-v2 AWS Infrastructure
- Production-v2 Hyderabad DR

CloudWatch custom dashboards:

- prod-mumbai-infrastructure
- prod-mumbai-eks-application
- prod-production-app-alb-monitoring
- prod-hyderabad-dr

### Practical troubleshooting examples

- EKS scheduling: fixed insufficient pod capacity and the DR backup lookup in the shared infrastructure code.
- Prometheus: investigated missing/NaN AWS metrics, managed control-plane scraping and exporter authentication/configuration. Check both target health and actual metric samples, labels and timestamps.
- CloudWatch: the EBS VolumeStalledIOCheck series used both VolumeId and InstanceId. The old query specified only VolumeId. Updated four Terraform files to pass dynamic instance IDs, align alarm dimensions and correct the dashboard search. Terraform applied three in-place changes without replacing infrastructure. Both root-volume alarms then reported OK and the graph plotted zero values instead of missing data.
- CloudWatch: 30 alarms were OK, one ALARM and zero INSUFFICIENT_DATA at final validation. The RDS low-memory alarm was genuine: roughly 69–74 MiB freeable memory in the last three evaluation samples, below a 128 MiB threshold. The alert was retained. Production remediation requires analyzing memory, connection and query usage and right-sizing the DB rather than suppressing the alarm.
- DR: backup health and recovery-point age indicate backup freshness, not proof of recoverability; no failover/restore test was performed.

Counts differ because the two approaches configured different rules and coverage. Counts alone are not an observability quality score.

## 6. Cost Explorer results

**Source:** Operator-exported AWS Cost Explorer CSVs for 23–24 December 2026, daily granularity, grouped by Usage type; first all services and then filtered to CloudWatch. Values are USD at **public on-demand reference rates**, not net payable invoices. The export was taken on 25 December 2026 and is preliminary; billing data may be updated later. Only aggregated numbers are documented here, not raw account-level exports or identifiers.

### 6.1 All services versus CloudWatch service

| Cost category (USD) | 23 Dec: Prometheus/Grafana day | 24 Dec: CloudWatch day |
|---|---:|---:|
| All AWS services | 1.7258018043 | 1.3450056129 |
| CloudWatch service subtotal | 0.2923195677 | 0.3658597401 |
| All other AWS services (difference) | 1.4334822366 | 0.9791458728 |
| CloudWatch share of all-service reference cost | 16.94% | 27.20% |

The overall recorded reference cost was about 22.06% lower on the CloudWatch day. The CloudWatch service subtotal was about 25.16% higher (a difference of USD 0.0735401724).

### 6.2 CloudWatch-filtered usage cost breakdown

Regional entries for the same usage type are combined. Values may differ slightly when rounded.

| Usage category | Usage-type suffix | 23 Dec (USD) | 24 Dec (USD) |
|---|---|---:|---:|
| Vended log delivery | VendedLog-Bytes | 0.1779793226 | 0.1156700159 |
| Enhanced EKS Container Insights | CW:ObservationUsage | 0.0000000000 | 0.1950276300 |
| Bulk metric retrieval | CW:GMD-Metrics | 0.0537300000 | 0.0000000000 |
| Dashboards | DashboardsUsageHour-Basic | 0.0241935297 | 0.0201612897 |
| Other CloudWatch API requests | CW:Requests | 0.0195400000 | 0.0030900000 |
| Custom log ingestion | DataProcessing-Bytes | 0.0000035041 | 0.0150566756 |
| Alarms | CW:AlarmMonitorUsage | 0.0088037634 | 0.0077396954 |
| Custom/detailed metrics | CW:MetricMonitorUsage | 0.0080645100 | 0.0088709629 |
| Log query scan | DataScanned-Bytes | 0.0000000000 | 0.0002385327 |
| Log storage | TimedStorage-ByteHrs | 0.0000049379 | 0.0000049379 |
| **Total** | | **0.2923195677** | **0.3658597401** |

### 6.3 Interpretation and limitations

- Container Insights observations represented approximately 53.31% of the CloudWatch service subtotal on 24 December.
- Bulk metric retrieval (GetMetricData) cost USD 0.05373 on the Prometheus/Grafana day. This is consistent with the YACE exporter architecture, but the CSV does not establish which caller generated each request.
- The Prometheus software has no license fee in the tested open-source configuration; compute, persistent storage, networking, AWS API retrieval and operational maintenance still incur costs.
- Existing EKS nodes hosted the Prometheus stack. The aggregate EC2 and EBS line items were not allocated specifically to its pods or volumes.
- The runs did not have identical durations, traffic, retention, collection frequency, notification scope or logging coverage. The EKS control-plane cost alone was USD 0.3566135 on 23 December versus USD 0.226938277 on 24 December, indicating unequal resource usage.
- The CloudWatch-only service subtotal includes baseline native AWS logging, metrics and monitoring on both days. It is not the complete cost of either monitoring solution.
- A public-rate reference cost is not an invoiced charge after credits, discounts, thresholds or other adjustments. Account-wide daily totals can include activity unrelated to the lab. No monthly extrapolation from these short runs is justified.

**Conclusion:** Neither stack has been proven universally cheaper. A fair cost comparison must normalize runtime and scope and allocate monitoring-specific resource overhead. Do not claim CloudWatch is 22% cheaper or Prometheus is 25% cheaper based on this experiment.

### 6.4 Optional fair benchmark (not executed)

If a further test is justified, use identical approved runtimes, node sizes/count, workloads, request rates, metric scope, logging retention and notification requirements. Isolate resources and costs using a dedicated account or attribution tags where supported. Record the common baseline without either optional collector, then measure the incremental monitoring costs, CPU/memory consumption, storage, API requests, ingest volumes, query latency, time to alert and operator effort. Compare per-hour and per-workload units, exclude credits/tax for the reference-rate comparison, and separately compare the actual invoice. Recheck cost data after aggregation completes. No redeployment is needed to document the current results.

## 7. Technical and operational trade-offs

| Dimension | CloudWatch | Prometheus + Grafana (self-managed lab) |
|---|---|---|
| AWS integration | Native metrics, logs and service integrations | Exporter bridges AWS-native metrics; Grafana can query CloudWatch directly |
| Kubernetes monitoring | Enhanced Container Insights and agents | Kubernetes discovery and exporters, granular metric queries |
| Collection | AWS service publishing/agents; custom telemetry possible | Generally pull-based scrape; direct application instrumentation |
| Data freshness | Depends on metric type, collection and publishing | Configurable scrape interval for direct targets; imported metrics inherit source freshness |
| Query tools | Metric Math, Metrics Insights, Logs Insights in this lab | PromQL, Grafana queries and transformations |
| Metric storage | AWS managed | Self-hosted time-series storage and retention/PVC management |
| Dashboards | AWS dashboards, AWS-native workflows | Flexible panels, variable templates and multiple data sources |
| Centralized logs | Built-in CloudWatch Logs integration | Requires a log backend such as Loki or external data source |
| Alerting | Alarms, SNS and EventBridge integrations | Prometheus rules and Alertmanager routing/grouping/silencing |
| Operational overhead | Manage agents, configuration, permissions and usage; managed backend | Manage collectors, server, storage, upgrade/availability and rules |
| Failure isolation | Backend outside monitored EKS cluster; failed agents may stop publishing | Lab monitoring resides in monitored EKS cluster; plan independent production failure domains |
| Portability | AWS-native integration and service semantics | Cloud-independent exporters and instrumentation; AWS-specific rules may still need changes |
| Costs | Usage-based metrics, observations, logs, alarms, dashboards and API usage | Compute, storage/network, AWS API requests and team effort; managed offerings differ |

Prometheus and Grafana are attractive for cloud-native teams because of their flexible label-based metrics, PromQL, ecosystem, dashboard composition and portability. CloudWatch remains a strong choice for AWS-native operations with lower backend maintenance and managed service visibility. This is a qualitative technical assessment, not a claim about market-share rankings.

## 8. Recommended hybrid design (proposal only)

```mermaid
flowchart LR
    MANAGED["AWS managed services / security"] --> CW["CloudWatch"]
    APPS["Kubernetes / instrumented apps"] --> PROM["Prometheus"]
    CW -->|"CloudWatch data source"| GRAF["Grafana"]
    PROM -->|"Prometheus data source"| GRAF
    CW --> CA["CloudWatch Alarms / SNS"]
    PROM --> PA["Prometheus rules / Alertmanager"]
    CA --> OPS["Operations / incident workflow"]
    PA --> OPS
    LOG["Application log pipeline"] --> CWLOG["CloudWatch Logs or selected log backend"]
    CWLOG --> GRAF
```

Prefer CloudWatch for native AWS service metrics and security/audit telemetry. Prefer directly scraped Prometheus metrics for Kubernetes/application monitoring when detailed controls are valuable. Grafana can query both backends, which may avoid duplicating every AWS metric into Prometheus. API usage costs remain relevant. Select one primary collection path for each signal; do not duplicate logs or metric pipelines without an operational reason. Evaluate managed monitoring options, availability, retention, IAM/RBAC, alert delivery and disaster-recovery requirements before production rollout.

For a small AWS-only workload or a team with limited capacity to manage monitoring infrastructure, CloudWatch alone may be the simpler choice. For Kubernetes-heavy, multi-cloud or highly customized environments, Prometheus/Grafana or a hybrid approach may be better suited.

## 9. Interview-ready explanation

> I implemented two independent monitoring approaches for our Terraform-provisioned AWS and EKS lab, with Mumbai as the primary region and Hyderabad for cross-region RDS backup replication. In the first approach, I deployed Prometheus, Grafana, Alertmanager and Kubernetes exporters through Helm and Terraform. I used YACE with IRSA to import AWS service metrics from CloudWatch. In the second approach, I used native CloudWatch metrics, Enhanced Container Insights, CloudWatch Agent and Fluent Bit, with custom log metric filters, Logs Insights, dashboards, alarms and SNS.
>
> Prometheus/Grafana provides flexible Kubernetes and application monitoring, PromQL, richer dashboard composition and portability, but a self-managed deployment introduces infrastructure, storage and maintenance responsibilities. CloudWatch provides native AWS integration, centralized log collection and a managed backend. We validated both approaches, resolved an EBS metric dimension problem, and detected a genuine RDS memory alarm. Our Cost Explorer data showed different cost drivers, but the runs had different durations and scope, so we cannot equate those costs with a universal price advantage. I would evaluate a hybrid approach based on the application's requirements and the team's operational capacity.

### Sample interview follow-ups

1. **Why did Prometheus incur CloudWatch charges?** YACE queried AWS-native metrics through CloudWatch APIs. Open-source license cost does not include resource consumption or external API costs.
2. **How do you monitor RDS and ALB through Prometheus?** Collect the metrics from CloudWatch with the exporter; validate dimensions, region, metric statistics and freshness; expose a ServiceMonitor; query the resulting Prometheus series in Grafana.
3. **How does Prometheus know whether a workload is down?** Check scrape health and application-specific availability metrics; distinguish a failed target scrape from a valid zero-valued health metric.
4. **What is the difference between node exporter and kube-state-metrics?** Node exporter exposes host operating-system metrics; kube-state-metrics exposes Kubernetes object state.
5. **How would you investigate a blank CloudWatch graph?** Verify namespace, dimensions, period, statistic, region, permissions and source metric publication. Missing data is not automatically zero.
6. **How do you handle application logs?** CloudWatch uses Fluent Bit and CloudWatch Logs in this lab; Prometheus focuses on metrics. Loki or another logging backend can be added and visualized through Grafana.
7. **What if the monitored EKS cluster fails?** A self-hosted monitoring stack inside it may also become unavailable. Use an independent monitoring failure domain or managed backend, and alert on missing telemetry.
8. **Which approach is cheaper?** Explain the billing evidence and its limitations; normalize duration, scope and monitoring overhead before declaring a winner.
9. **How do you know Hyderabad DR is ready?** Check backup health and recovery-point age, but run a real isolated restore and measure RPO/RTO before claiming recovery readiness.
10. **What would you improve next?** Verify end-to-end notification receipt, test sustained traffic/HPA and error alerts safely, evaluate stale-data alarms, complete a restore exercise, and add logs/traces where needed.

## 10. Reproducibility and remaining work

The two implementations remain independent feature branches. This document does not change Terraform, Kubernetes, Helm, monitoring resources or the v3 branch.

- [Prometheus/Grafana lab runbook](https://github.com/SubhamPanwarr/Production-v2/blob/feature/india-regions-prometheus-grafana/docs/india-prometheus-grafana.md)
- [CloudWatch lab runbook](india-cloudwatch-full.md)
- [CloudWatch validation README](../README.md#december-24-2026--aws-cloudwatch-monitoring-validation)
- Prometheus implementation/documentation commits: e43811d, ac19b9e, 4310e62, 41145ad.
- CloudWatch implementation/documentation commits: ae86d6a, 516f6f9, 0ddf41d, 06bd2aa.

Outstanding items: centralized application logs for the Prometheus branch, external notification receipt, equivalent-duration cost benchmark if required, sustained traffic and 5xx validation, S3 datapoint verification, actual DR restore, distributed tracing and business-level instrumentation. The observed test results are not an SLA or production certification.

### Official reference documentation

- [AWS: Analyzing and optimizing CloudWatch costs](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/cloudwatch_billing.html)
- [AWS: Cost Explorer advanced cost options](https://docs.aws.amazon.com/cost-management/latest/userguide/ce-advanced.html)
- [AWS: Cost Explorer data and usage analysis](https://docs.aws.amazon.com/cost-management/latest/userguide/ce-what-is.html)
- [AWS: EKS CloudWatch Observability add-on](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/install-CloudWatch-Observability-EKS-addon.html)
- [Prometheus overview](https://prometheus.io/docs/introduction/overview/)
- [Grafana data sources](https://grafana.com/docs/grafana/latest/datasources/)
- [Grafana Loki data source](https://grafana.com/docs/grafana/latest/datasources/loki/)
