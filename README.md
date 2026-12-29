# Production-v2

A hands-on, production-style AWS and Kubernetes DevOps project demonstrating infrastructure as code, container delivery, security, networking, storage, observability and disaster recovery.

**Start with [v3](https://github.com/SubhamPanwarr/Production-v2/tree/v3)** for the original NGINX application and Terraform-managed Kubernetes workloads. For the current India lab, select one of the India feature branches below. The default `main` branch remains the earlier infrastructure and CI/CD learning baseline and provides the project documentation.

> Documentation updated **20 December 2026**. All three new feature branches have been pushed to GitHub. The current update is code and validation progress, not a claim that the India AWS environment has been deployed.

## Branch guide

| Branch | Purpose |
| --- | --- |
| [main](https://github.com/SubhamPanwarr/Production-v2/tree/main) | Original infrastructure and CI/CD learning baseline; central project documentation |
| [v3](https://github.com/SubhamPanwarr/Production-v2/tree/v3) | Original NGINX production-style application: separate Terraform workload state, ECR, Jenkins approval, Prometheus/Grafana |
| [feature/india-regions-cloudwatch](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-cloudwatch) | Shared India infrastructure baseline: Mumbai primary, Hyderabad DR, no Transit Gateway, native CloudWatch monitoring and restricted Jenkins deployment |
| [feature/india-regions-prometheus-grafana](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-prometheus-grafana) | Prometheus/Grafana AWS infrastructure and Kubernetes/application monitoring |
| [feature/india-regions-cloudwatch-full](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-cloudwatch-full) | AWS-native infrastructure and application monitoring using CloudWatch, Container Insights and Fluent Bit |
| [feature/india-regions-github-actions](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-github-actions) | GitHub Actions CI/CD migration with AWS OIDC, scoped ECR and EKS roles, plan and deployment safeguards |

The original voting application and Java login experiments are **not** the target production application. For new India-region lab work, use the NGINX application in `app/` and manifests in `kubernetes/prod/` from the selected India feature branch.

## Development update — 20 December 2026

### Summary

Today's work introduced three independent feature branches from the same published India baseline, commit [`c5bc031`](https://github.com/SubhamPanwarr/Production-v2/commit/c5bc031cfd83b912b2b4b87045dac34ca12a7563). The objective is to compare two end-to-end monitoring implementations and independently migrate the production-style Jenkins CI/CD pipeline to GitHub Actions without duplicating the AWS infrastructure code.

| Feature branch | Code changes | Latest verified commit | Status on 20 Dec 2026 |
| --- | ---: | --- | --- |
| `feature/india-regions-prometheus-grafana` | 12 files | [`e43811d`](https://github.com/SubhamPanwarr/Production-v2/commit/e43811d4b900b550aa407bbf8b39a3201aa698af) | Pushed; live monitoring validation pending |
| `feature/india-regions-cloudwatch-full` | 17 files | [`ae86d6a`](https://github.com/SubhamPanwarr/Production-v2/commit/ae86d6afa80b907149af9355b8b5857f377053ba) | Pushed; live monitoring validation pending |
| `feature/india-regions-github-actions` | 6 files | [`d87cc06`](https://github.com/SubhamPanwarr/Production-v2/commit/d87cc0626eefd7ad0e1456fc970b364aedae5875) | Pushed; GitHub-hosted CI passed; ECR publication and EKS CD pending |

```mermaid
flowchart TB
    V3["v3: original NGINX application and CI/CD"] --> India["India baseline: feature/india-regions-cloudwatch"]
    India --> PG["Prometheus + Grafana"]
    India --> CW["CloudWatch Full"]
    India --> GHA["GitHub Actions CI/CD"]
```

Each feature is intentionally separate. The two monitoring branches do not currently include the new GitHub Actions migration; the GitHub Actions branch inherits the baseline monitoring configuration, not either new complete monitoring implementation. No feature code has been merged into `main` as part of this document.

### 1. Prometheus and Grafana — infrastructure and application monitoring

**Branch:** [feature/india-regions-prometheus-grafana](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-prometheus-grafana)  
**Runbook:** [India Prometheus/Grafana setup](https://github.com/SubhamPanwarr/Production-v2/blob/feature/india-regions-prometheus-grafana/docs/india-prometheus-grafana.md)

**Implementation**

- Retained the existing kube-prometheus-stack, Prometheus, Grafana, Alertmanager, node exporter, kube-state-metrics and NGINX exporter.
- Added YACE (Yet Another CloudWatch Exporter) through a pinned Helm chart, with a dedicated IRSA role restricted to reading metrics in Mumbai and Hyderabad. Prometheus scrapes the private exporter endpoint through a ServiceMonitor.
- Configured 10 CloudWatch metric collection jobs for EC2, EBS, RDS, NAT Gateway, ALB, S3, guest OS metrics and optional DR monitoring.
- Added 16 representative AWS infrastructure alerting rules and two provisioned Grafana dashboards (AWS Infrastructure and Hyderabad DR); retained the application dashboard.
- AWS-managed service metrics still originate from CloudWatch. YACE makes them available to Prometheus for querying and visualization in Grafana. Existing native AWS alarms, logs and security telemetry are retained from the shared baseline.

**Files changed** (paths relative to the repository root):

| Path | Change |
| --- | --- |
| `terraform/environments/prod/addons/cloudwatch-exporter-config.yaml.tftpl` | Regional AWS metrics and discovery configuration |
| `terraform/environments/prod/addons/cloudwatch-exporter-iam.tf` | IRSA trust and read-only AWS permissions |
| `terraform/environments/prod/addons/cloudwatch-exporter.tf` | YACE Helm release and ServiceMonitor |
| `terraform/environments/prod/addons/dashboards/aws-infrastructure.json` | AWS infrastructure dashboard |
| `terraform/environments/prod/addons/dashboards/hyderabad-dr.json` | DR health dashboard |
| `terraform/environments/prod/addons/grafana-dashboard.tf` | Provision new dashboards |
| `terraform/environments/prod/addons/monitoring-values.yaml` | Infrastructure Prometheus alert rules |
| `terraform/environments/prod/addons/outputs.tf` | Exporter deployment outputs |
| `terraform/environments/prod/addons/variables.tf` and `terraform.tfvars.example` | DR-region configuration |
| `README.md`, `docs/india-prometheus-grafana.md` | Branch documentation and deployment/verification runbook |

**Pending validation:** Terraform plan on the actual account, Helm installation, EKS readiness, exporter IAM access, actual AWS metric labels/values, Grafana panels and live Prometheus alerts. An external Alertmanager receiver (email/Slack) and centralized application logging with Loki are not included in this baseline.

### 2. AWS CloudWatch Full — infrastructure and application monitoring

**Branch:** [feature/india-regions-cloudwatch-full](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-cloudwatch-full)  
**Runbook:** [India CloudWatch full setup](https://github.com/SubhamPanwarr/Production-v2/blob/feature/india-regions-cloudwatch-full/docs/india-cloudwatch-full.md)

**Implementation**

- Retained native CloudWatch infrastructure metrics, existing regional alarms/dashboards, SNS, security telemetry and conditional Hyderabad RDS backup monitoring.
- Added the AWS-managed `amazon-cloudwatch-observability` EKS add-on (enhanced Container Insights/classic), Fluent Bit application log collection, IRSA and 7-day default Container Insights log retention.
- Added NGINX access-log formatting and CloudWatch log metric filters for HTTP request counts, application 4xx and 5xx responses; queries show request latency and recent logs.
- Added a dedicated EKS/application dashboard and six additional CloudWatch alarms for node/NGINX health and application 5xx errors.
- Enabled the separate ALB monitoring root by default on this branch. Target group discovery uses ownership tags; apply the monitoring root after the Ingress-created ALB and target group exist.
- Removed the Prometheus/Grafana/Alertmanager Helm deployment, Grafana dashboard resources and NGINX Prometheus sidecar/service port from this feature. The encrypted EBS storage class and other application infrastructure remain.

**Files changed**:

| Path | Change |
| --- | --- |
| `terraform/environments/prod/addons/cloudwatch-observability.tf` | EKS observability add-on, role, log groups |
| `terraform/environments/prod/addons/cloudwatch-application.tf` | NGINX custom metrics, dashboard and alarms |
| `terraform/environments/prod/addons/monitoring.tf` | Retain storage configuration; remove Prometheus/Grafana deployment |
| `terraform/environments/prod/addons/monitoring-values.yaml`, `grafana-dashboard.tf`, `dashboards/production-app.json` | Removed Prometheus/Grafana configuration from this branch |
| `terraform/environments/prod/addons/variables.tf`, `terraform.tfvars.example` | Log retention and monitoring configuration; no Grafana password |
| `app/nginx.conf` | Structured access logging |
| `kubernetes/prod/03-application/deployment.yaml`, `service.yaml` | Remove Prometheus exporter sidecar and port |
| `kubernetes/prod/06-network-policy/network-policy.yaml` | Remove exporter-specific ingress rule |
| `terraform/environments/prod/monitoring/data.tf`, `variables.tf`, `terraform.tfvars.example` | Enable native ALB alarms and dashboard, discover the controller-created target group |
| `README.md`, `docs/india-cloudwatch-full.md` | Branch documentation and validation runbook |

**Pending validation:** EKS add-on compatibility and IAM authentication, CloudWatch log shape/metric filters, dashboard data and alarm/SNS delivery. Application Signals/distributed tracing and exhaustive coverage of every AWS resource or custom metric are outside this initial baseline. Hyderabad backup health metrics exist only if backup replication is enabled and working.

### 3. GitHub Actions — Jenkins CI/CD migration

**Branch:** [feature/india-regions-github-actions](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-github-actions)  
**Runbook:** [India GitHub Actions setup](https://github.com/SubhamPanwarr/Production-v2/blob/feature/india-regions-github-actions/docs/india-github-actions.md)

**Implementation**

- Added a GitHub Actions workflow for the current NGINX application: Terraform validation without a backend/AWS credentials, Docker build, NGINX configuration test, Trivy HIGH/CRITICAL severity gate, optional immutable ECR image publication, and optional EKS workload deployment.
- Added the GitHub IAM OIDC provider configuration (or reuse an existing provider), exact repository/environment trust, separate ECR-publisher and EKS-deployer roles, and EKS access entry that reuses the baseline's restricted production deployment RBAC. Long-lived AWS access keys are not required.
- Restricted deployer state access to the production workloads S3 state and its lockfile. The deployment script verifies AWS role/account and ECR digest, creates a fresh Terraform plan, blocks delete/replacement actions, applies only in explicit apply mode, and checks Kubernetes rollout.
- Configured production approval environments and opt-in repo-variable gates in the workflow. The protected GitHub environments, their branch rules, reviewers and approved runner must be configured by the operator.
- IAM creation and optional static runner CIDRs default to disabled/empty. Image publishing and deployment are disabled until explicitly configured; deployment mode defaults to plan. Raw Terraform state/plans are not uploaded to the public repository.
- Jenkins infrastructure and pipelines have been retained during migration. The older voting and Java pipelines are not migrated by this feature.

**Files changed**:

| Path | Change |
| --- | --- |
| `.github/workflows/production-cicd.yml` | CI build/security gates, opt-in publish and deploy workflow |
| `terraform/environments/prod/infra/github-actions-iam.tf` | OIDC, publisher/deployer IAM policies and roles, EKS access entry and outputs |
| `terraform/environments/prod/infra/eks.tf` | Optional approved runner IPv4 /32 access; preserve administrator CIDR |
| `terraform/environments/prod/infra/terraform.tfvars.example` | Opt-in IAM and runner settings |
| `scripts/github-actions-deploy-workloads.sh` | Guarded plan/apply and rollout verification |
| `docs/india-github-actions.md` | Configuration, approval, deployment and rollback runbook |

**Verified CI result:** [GitHub Actions run #50618463780](https://github.com/SubhamPanwarr/Production-v2/actions/runs/50618463780) completed successfully for commit `d87cc06`. Terraform validation (infra and workloads), NGINX Docker build/config test and Trivy security gate passed. The ECR publishing job and EKS deployment job were skipped as intended. This is a **CI success**, not end-to-end AWS deployment success.

**Pending validation:** Configure protected GitHub environments and approved branches; test OIDC in AWS and ECR publication; establish secure runner reachability to the restricted EKS API; test plan-only CD and approved apply; disable Jenkins deployment triggers before allowing GitHub Actions to manage the same state. Do not expose the Kubernetes API to unrestricted internet access or register a personal persistent runner on the public repository.

### Monitoring comparison

| Area | Prometheus + Grafana branch | CloudWatch Full branch |
| --- | --- | --- |
| AWS-managed services | CloudWatch metrics via YACE into Prometheus | Native CloudWatch metrics |
| Kubernetes | kube-state-metrics, node exporter and Prometheus | CloudWatch Container Insights |
| NGINX | Prometheus exporter and application dashboard | Fluent Bit logs and custom metrics |
| Dashboards | Grafana | CloudWatch dashboards |
| Alerts | Prometheus rules/Alertmanager; native baseline AWS alarms retained | CloudWatch alarms/SNS |
| Application log aggregation | Not included (Loki is a later enhancement) | CloudWatch Logs / Logs Insights |
| DR | YACE queries existing conditional Hyderabad metrics | Native regional health dashboard/alarms |
| Live AWS verification | Pending | Pending |

### India lab deployment and integration plan

1. Select **one** monitoring branch. Confirm the intended AWS profile/account, Mumbai and Hyderabad regions, key pair, allowed admin CIDR, remote backend and regional quotas.
2. Review the infrastructure Terraform plan; provision only when ready. Verify EKS nodes and existing AWS resources.
3. Initialize/apply add-ons and the existing security/bootstrap layer using the matching state configuration. Build and publish the branch-specific NGINX image with a unique tag, then deploy workloads.
4. For CloudWatch Full, apply the separate ALB monitoring root after the controller has created the ALB and target group. For Prometheus/Grafana, verify YACE and application scrape targets.
5. Generate comparable application traffic and record metric availability, dashboards, alarm behavior, operational effort and cost. Some metrics (S3 storage and DR backup) are delayed or conditional.
6. Destroy the lab using the same branch and its state in the order defined in its runbook (monitoring, workloads/bootstrap, addons, infra, as applicable). Verify both regions are clean. Preserve the state bucket. Test the other monitoring branch sequentially.
7. Independently test GitHub Actions with publishing/deploying explicitly enabled only after IAM, protected environments and runner connectivity are configured. CI success has already been verified. Once full CD succeeds, review and merge the migration into the common India baseline, then deliberately integrate it into each monitoring feature branch.

**Important:** All three current feature branches share the infrastructure baseline, resource names and India Terraform backend key structure. A Git branch does not isolate AWS resources/state. Do not apply competing branch implementations to the same live Terraform state or run Jenkins and GitHub Actions deployment against the same state concurrently. The current documentation update does not merge any implementation code.

---

## AWS architecture (main branch baseline)

```mermaid
flowchart TB
    Client[Internet client] --> ALB[Public Application Load Balancer]
    subgraph Primary["us-east-1"]
        subgraph A["VPC-A · 10.10.0.0/16 · two AZs"]
            ALB --> Pods[NGINX pods on private EKS nodes]
            Bastion[Public bastion] --> EC2A[Private EC2-A]
            Pods --> NAT[Shared NAT Gateway]
            EC2A --> NAT
            NAT --> IGW[Internet Gateway]
            EC2A --> EndpointA[S3 gateway endpoint]
            RDS[(Private RDS MySQL)]
        end
        A --- TGW[Transit Gateway]
        TGW --- B
        subgraph B["VPC-B · 10.20.0.0/16"]
            EC2B[Private EC2-B] --> EndpointB[S3 gateway endpoint]
        end
        EndpointA --> S3[(S3 application data)]
        EndpointB --> S3
        ECR[(ECR)] --> Pods
        Secrets[Secrets Manager] --> Pods
    end
    subgraph DR["us-west-2"]
        DRVPC[DR VPC · 10.30.0.0/16]
        KMS[KMS]
        Backup[Optional RDS DR resources]
    end
    RDS -. optional replication .-> Backup
    KMS --> Backup
```

- VPC-A has public and private subnets across two AZs; a shared NAT Gateway provides outbound access for private resources.
- VPC-B and Transit Gateway demonstrate inter-VPC routing in the older design.
- EKS managed nodes run in private subnets. An internet-facing ALB routes directly to healthy pod IPs using the AWS Load Balancer Controller.
- RDS MySQL, S3, ECR, security groups, IAM, IRSA, EBS CSI and Secrets Manager illustrate data and security services. The static NGINX page does not execute database queries.
- The secondary region contains a DR network and optional RDS DR resources, disabled by default.

## Technology stack

| Domain | Tools / services |
| --- | --- |
| Cloud infrastructure | AWS VPC, EC2, NAT Gateway, Transit Gateway, EKS, RDS MySQL, S3, ECR, KMS |
| Infrastructure as code | Terraform reusable modules, S3 remote state and state lockfiles |
| Container delivery | Docker, Jenkins, ECR; separate GitHub Actions migration feature |
| Kubernetes | Deployments, Services, Ingress, HPA, PDB, StatefulSet, RBAC, NetworkPolicy, Jobs, CronJobs, DaemonSets |
| Platform integration | Helm, VPC CNI, CoreDNS, kube-proxy, EBS CSI, Secrets Store CSI, Metrics Server, IRSA |
| DevSecOps experiments | SonarQube Cloud, Trivy, Jenkins CI/CD, rollback |
| Observability | Prometheus/Grafana in `v3`; India CloudWatch baseline, two separate complete-monitoring feature branches |

## Repository layout

```text
Production-v2/
├── app/                            # NGINX static page and Dockerfile
├── application/voting-app/         # Historical multi-container training app
├── Jenkinsfile                     # Historical voting-app CI
├── jenkins/Jenkinsfile.integrated  # Historical voting-app preview CI/CD
├── kubernetes/
│   ├── prod/                       # NGINX application and Kubernetes exercises
│   ├── addons/                     # ALB controller service-account manifest
│   └── voting-app/                 # Separate rolling / blue-green / canary lab
├── scripts/                        # ALB setup, manifest deployment, verification
├── terraform/
│   ├── modules/                    # Reusable AWS resource modules
│   └── environments/prod/
│       ├── infra/                  # AWS resources and EKS
│       └── addons/                 # EKS add-ons and IAM/IRSA
└── SETUP.md
```

## Deployment ownership and order

The `main` baseline is split into [infra](terraform/environments/prod/infra), [addons](terraform/environments/prod/addons) and [native YAML](kubernetes/prod). The Terraform roots maintain independent state; add-ons consume infra outputs. Unlike v3, application resources on main are applied by the deployment script, not a Terraform workloads root.

1. Configure AWS authentication, confirm the intended account and region, and prepare a dedicated versioned, encrypted and private S3 state bucket.
2. Copy the backend and variable **examples** into local configuration for the infrastructure root; validate the backend, plan and approve before applying.
3. Configure kubectl for the correct EKS cluster. Confirm worker nodes are Ready.
4. Initialize and apply the add-ons root with the correct infrastructure state reference.
5. Install the AWS Load Balancer Controller using the [legacy Helm script](scripts/install-alb-controller.sh) and verify its pods.
6. Build the NGINX image from [app/](app), publish it to ECR with a unique immutable tag, then use [deploy-kubernetes.sh](scripts/deploy-kubernetes.sh).
7. Verify workloads, storage and ALB health before enabling NetworkPolicy; retest afterwards.

For historical commands and troubleshooting details, see the [archived main README](https://github.com/SubhamPanwarr/Production-v2/blob/085034c25c39507ca29ac8226901f54f3fd178c4/README.md). For the original current-generation application, use the [v3 documentation](https://github.com/SubhamPanwarr/Production-v2/tree/v3); for the India lab, select the feature-specific runbook in the 20 December development update above.

**Do not deploy both branch implementations into the same cluster or against the same unmanaged state.** Confirm that the target AWS account has no conflicting resources, and use the branch-specific backend, region and identity.

## Historical learning milestones

The older voting application demonstrates Python syntax checks, Docker builds and smoke tests, SonarQube Cloud analysis, Trivy scanning, ECR publishing, rolling updates and Blue/Green and weighted Canary routing. In the October 2026 lab, Jenkins preview deployment and an intentionally failed-image rollback were verified; the canary test observed 91 stable and 9 canary responses out of 100 requests. These are historical lab results, not current deployment or security guarantees.

The voting pipelines and manifests are retained for reference; the current NGINX application does not depend on Redis, PostgreSQL, a Java build, Maven or SonarQube. The [original October documentation](https://github.com/SubhamPanwarr/Production-v2/blob/085034c25c39507ca29ac8226901f54f3fd178c4/README.md) preserves detailed historical milestones and failure analysis.

## India-region migration — published feature baseline

The shared [India branch](https://github.com/SubhamPanwarr/Production-v2/tree/feature/india-regions-cloudwatch) is published on GitHub. **The default `main` branch still contains the older US-region implementation.** Select an India feature branch for India lab deployments.

| Area | Historical main baseline | India feature baseline |
| --- | --- | --- |
| Primary / DR | `us-east-1` / `us-west-2` | Mumbai `ap-south-1` / Hyderabad `ap-south-2` |
| Network | VPC-A + VPC-B and Transit Gateway | One primary application VPC across two AZs; no VPC-B, EC2-B or Transit Gateway |
| Compute | Bastion, EC2-A, EC2-B, EKS | Bastion, EC2-A, EKS |
| RDS DR | Optional replica, snapshot or backup replication | Optional encrypted cross-region automated backups; no continuously running DR database by default |
| Terraform state | Existing US roots | India encrypted/versioned S3 remote state and lockfiles; distinct infra, addons, bootstrap, workloads and monitoring keys |
| AWS observability | Limited AWS-native monitoring | Native CloudWatch alarms and dashboards, EC2 Agent metrics, log retention and SNS, conditional Hyderabad backup-health monitoring |
| Kubernetes/application | Prometheus/Grafana in v3 | Two separate monitoring feature branches documented above |
| Security and delivery | Existing access entries, IRSA and CI/CD | Account guards, explicit EKS access, CloudTrail, VPC Flow Logs, Terraform-managed ALB controller, scoped Jenkins deployment; separate GitHub Actions migration |

A backup-only DR design protects database recovery points but does not provide automatic application failover. Hyderabad EKS/application capacity is not part of this lab. NGINX is the target application, not the historical voting or Java applications. Static checks and the GitHub-hosted CI run do not establish that a new India AWS deployment is healthy; live metric, workload, alarm and DR restore tests remain pending.

## Security, cost and production readiness

- Keep AWS credentials, private keys, real `terraform.tfvars`, `backend.hcl`, state files, plans and kubeconfig out of Git. Treat state and plans as sensitive.
- Verify account, region, kube context, capacity and remaining cost before deploying. Never reuse a plan from a different account or branch.
- The baseline deliberately uses small node groups, one shared NAT Gateway, single-AZ RDS with disposable-lab deletion settings, and HTTP. These are cost-saving lab choices rather than full production resilience.
- Before real production use: add TLS/ACM, DNS and appropriate WAF controls, stronger data retention/deletion protection, multi-AZ availability, tested backups, node autoscaling and sufficient capacity, workload isolation, least-privilege automation and operational alerting.
- Delete Kubernetes load balancers/workloads while the EKS controller is still running, then add-ons and AWS infrastructure, reviewing every destroy plan. Keep the state bucket and any data that must survive.

## Author

Subham Panwar — AWS / DevOps engineering practice and reference project.

