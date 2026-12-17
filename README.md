# Production-v2 | v3 — AWS EKS, Terraform and CI/CD

A production-style DevOps reference project for deploying a containerized NGINX application on Amazon EKS, with independent Terraform states, automated container delivery, Kubernetes security controls and application observability.

**Primary application:** [app/](app) — a static NGINX website. The historical voting app and Java login app are separate learning projects and are not deployed by the v3 production pipeline.

> Updated 17 December 2026. This README documents the code on GitHub's `v3` branch, with a separate status section for the local India-region migration. This is not a claim that either environment is currently running.

## Architecture

### Published v3 baseline — US regions

```mermaid
flowchart TB
    User[Browser] --> ALB[Public ALB · HTTP 80]
    Git[GitHub · v3] --> Jenkins[Jenkins · WSL]
    Jenkins --> ECR[(Amazon ECR)]
    Jenkins --> Workloads[Terraform workloads · approval]
    subgraph AWS["AWS · us-east-1"]
        ECR --> Nginx
        subgraph VPC["VPC-A · 10.10.0.0/16 · two AZs"]
            ALB
            subgraph Private["Private subnets"]
                subgraph EKS["Amazon EKS"]
                    subgraph Frontend["Dedicated frontend nodes"]
                        Nginx[NGINX pods · port 80]
                        Exporter[NGINX exporter · port 9113]
                        Nginx -. localhost 8080 .-> Exporter
                    end
                    subgraph General["General nodes"]
                        Stateful[StatefulSet and CronJob]
                        Prom[Prometheus]
                        Grafana[Grafana]
                        Alert[Alertmanager]
                    end
                    EBS[(Encrypted gp3 EBS PVCs)]
                    Stateful --> EBS
                    Prom --> EBS
                    Grafana --> EBS
                    Alert --> EBS
                    Exporter --> Prom
                    Prom --> Grafana
                    Prom --> Alert
                end
                EC2A[Private EC2-A]
                RDS[(Private RDS MySQL)]
            end
            Bastion[Public bastion] --> EC2A
            NAT[Shared NAT Gateway]
            Private --> NAT
        end
        ALB --> Nginx
        Workloads --> EKS
        SM[Secrets Manager] -->|CSI and IRSA| Nginx
        EC2A --> Endpoint[S3 gateway endpoint]
        Endpoint --> S3[(S3)]
        RDS --> SM
        VPC --- TGW[Transit Gateway]
        TGW --- VPCB[VPC-B · 10.20.0.0/16 · EC2-B]
    end
    subgraph DR["us-west-2"]
        DRNET[DR VPC · 10.30.0.0/16]
        Backup[Optional encrypted RDS DR resources]
        KMS[KMS] --> Backup
    end
    RDS -. optional backup replication .-> Backup
```

The ALB controller watches Ingress and Service objects and registers pod IPs directly. Requests are sent by the ALB to healthy pod targets, not through the Kubernetes Ingress object as a network hop. The NGINX website is static: CSI demonstrates access to an RDS-managed secret but the page itself does not query MySQL.

### Network and compute

| Component | Published configuration |
| --- | --- |
| VPC-A | `10.10.0.0/16` |
| Public subnets | `10.10.1.0/24`, `10.10.3.0/24` |
| Private subnets | `10.10.2.0/24`, `10.10.4.0/24` |
| VPC-B | `10.20.0.0/16`, connected using Transit Gateway |
| Primary region | `us-east-1` (AZs a/b) |
| DR | `us-west-2`, private subnets in VPC `10.30.0.0/16` |
| General EKS node group | t3.small · minimum 2, desired 3, maximum 4 |
| Frontend EKS node group | t3.small · minimum 1, desired 1, maximum 2 |
| EKS cluster | `production-eks-cluster` |
| RDS | `prod-mysql`, db.t3.micro, 20 GiB initial storage, single-AZ, one-day backup retention |
| ECR | Immutable tags, scan on push, lifecycle retains latest 20 images |

A shared NAT Gateway, one desired frontend node and single-AZ RDS are cost-conscious lab settings. Multiple pods on one frontend node do not provide node-level fault tolerance. The HPA scales pods, not EC2 nodes; node capacity and pod density must be checked separately.

## Repository layout and ownership

```text
Production-v2/
├── app/
│   ├── Dockerfile                  # NGINX image
│   ├── index.html                  # Static site
│   └── nginx.conf                  # HTTP + restricted stub_status
├── terraform/
│   ├── modules/                    # VPC, EC2, EKS, RDS, DR, ECR, IAM, etc.
│   └── environments/prod/
│       ├── infra/                  # AWS infrastructure and EKS access
│       ├── addons/                 # IAM/IRSA, add-ons, storage, monitoring Helm
│       └── workloads/              # Terraform-rendered Kubernetes manifests
├── kubernetes/prod/                # Namespace, security, app, stateful, CronJob, policy
├── scripts/build-push-production-app.sh
├── scripts/install-alb-controller.sh
├── jenkins/Jenkinsfile.production-app
├── docs/rebuild-from-zero.md
└── application/                    # Historical voting and java-login projects
```

| Terraform root | Responsibilities | State key on published v3 |
| --- | --- | --- |
| [infra](terraform/environments/prod/infra) | AWS networking, EC2, EKS, ECR, S3, RDS, DR infrastructure and EKS access | `production-v2/infra/terraform.tfstate` |
| [addons](terraform/environments/prod/addons) | EKS add-ons, IRSA, controller IAM, `ebs-gp3` StorageClass, Grafana Secret and Helm monitoring stack | `production-v2/addons/terraform.tfstate` |
| [workloads](terraform/environments/prod/workloads) | Templated Kubernetes YAML, ECR image tag and NetworkPolicy | `production-v2/workloads/terraform.tfstate` |

Infrastructure outputs feed add-ons; infra and add-ons outputs feed workloads. The published v3 installs the ALB controller via Helm script outside the Terraform Helm monitoring release. Do not apply the same resources again with the old `deploy-kubernetes.sh` once they are Terraform-managed.

## Kubernetes workloads

| Resource | Configuration |
| --- | --- |
| Namespace | `production` |
| Deployment | `nginx`, 3 replicas, RollingUpdate (maxSurge 1, maxUnavailable 1), readiness and liveness probes |
| Scheduling | Required `workload=frontend` affinity, matching `dedicated=frontend:NoSchedule` toleration, preferred hostname anti-affinity |
| Service | `nginx-service`, ClusterIP with HTTP 80 and metrics 9113 |
| Ingress | `production-app-ingress`, ALB class, internet-facing, IP targets, health path `/` |
| HPA | 3–6 replicas, CPU target 60%, Metrics Server |
| PDB | `minAvailable: 2` for voluntary disruptions |
| StatefulSet | `stateful-web`, 2 replicas with 2 GiB PVC each, headless Service |
| CronJob | Periodic service connectivity check |
| NetworkPolicy | Port 80 from VPC CIDR; port 9113 from monitoring namespace; enabled after first validation |

NGINX and the exporter request a combined 125m CPU and 160 MiB memory per pod. The StatefulSet and monitoring PVCs use the encrypted `ebs-gp3` StorageClass with WaitForFirstConsumer. EBS volumes are AZ-specific, and a pod must be scheduled in the correct AZ. The StorageClass has reclaim policy Delete; treat persistent data and destroy operations accordingly.

## Observability

The [monitoring Terraform and values](terraform/environments/prod/addons/monitoring.tf) install `kube-prometheus-stack` chart 93.10.1 with the [versioned configuration](terraform/environments/prod/addons/monitoring-values.yaml), inside the `monitoring` namespace.

| Component | Purpose and storage |
| --- | --- |
| Prometheus | Kubernetes and NGINX metrics; 7-day / 8 GB retention limits; 20 GiB PVC |
| Grafana | Private ClusterIP dashboards; 2 GiB PVC; credentials from Kubernetes Secret |
| Alertmanager | Alert routing component; 2 GiB PVC |
| kube-state-metrics | Kubernetes object state and workload health |
| node exporter | Node CPU, memory and filesystem metrics |
| NGINX exporter | Reads localhost `/stub_status` on port 8080 and exposes `/metrics` on 9113 |
| ServiceMonitor | Scrapes the production nginx Service every 30 seconds |
| PrometheusRule | Target down and repeated container restart alerts |

The metrics endpoint is internal; the NGINX status handler allows loopback requests only. The monitoring stack provisions 24 GiB of requested persistent storage (not including application PVCs). Alert rules exist in code; external notification delivery is not assumed tested.

For the India migration, **CloudWatch monitors AWS resources, logs and DR health; Prometheus monitors Kubernetes and application metrics; Grafana visualizes Prometheus data.** This avoids treating either monitoring stack as a substitute for the other. Keep dashboards private and set retention deliberately.

## Jenkins CI/CD

Use [jenkins/Jenkinsfile.production-app](jenkins/Jenkinsfile.production-app) for the NGINX application, rather than the root voting-app Jenkinsfile or the Java CI pipeline.

```mermaid
flowchart LR
    A[Checkout v3] --> B[Validate tools]
    B --> C[Docker build]
    C --> D[Push unique tag to ECR]
    D --> E[Terraform workload plan]
    E --> F{Manual approval}
    F -->|Approve| G[Apply reviewed plan]
    G --> H[NGINX rollout status]
    H --> I[NetworkPolicy reconciliation]
```

The existing pipeline uses `nginx-BUILD_NUMBER-GIT_SHA` tags, AWS credential ID `aws-production-deployer` and secret text ID `terraform-state-bucket`. It manages **workloads**, not AWS infrastructure provisioning, and uses the US-region backend keys shown above. It polls SCM on an approximately five-minute schedule.

The published pipeline does not yet run Trivy or an external HTTP/ALB smoke test. It also runs a second plan/apply after rollout. The India migration is intended to add a dedicated deployment identity, restricted Kubernetes RBAC, explicit account and cluster checks, image scanning, one reviewed plan/apply and post-deployment verification. Keep jobs disabled until their AWS identity, backend, Git ref and deployment permissions have been checked. Documentation commits can also trigger SCM polling.

## Build and deployment runbook

Read [rebuild-from-zero.md](docs/rebuild-from-zero.md) for the published **US-region** procedure. The India migration requires an updated runbook and configuration. Do not execute any apply until the selected branch matches the target account and state.

### Prerequisites

- AWS CLI, Terraform (configuration requires at least 1.10), kubectl, Helm, Docker, Git and jq; Jenkins only for pipeline-based releases.
- An authorized AWS identity, verified account/region, regional EC2 key pair and AMI, available EKS/add-on versions, current SSH admin CIDR and sufficient EC2 vCPU quota.
- Dedicated versioned/encrypted S3 state bucket with public access blocked, separate keys per root, restricted IAM permissions and S3 state locking.
- Grafana admin password supplied securely with `TF_VAR_grafana_admin_password` when required. Terraform state can contain the Secret value.

### Deployment sequence

1. Select the intended Git ref. Inspect local backend and variable settings; do not overwrite existing configuration with examples.
2. Prepare the infrastructure plan, check the account, region, state and all creates/changes/deletes, then approve and apply the reviewed plan.
3. Authenticate kubectl against the intended EKS cluster and confirm nodes become Ready.
4. Initialize the add-ons root with matching remote-state references. Apply the reviewed plan; check the EBS CSI driver, monitoring release and PVC binding. Install the ALB controller using the branch's Helm script if not already managed by Terraform.
5. Build/push a unique image tag from `app/` to the infrastructure ECR repository with [build-push-production-app.sh](scripts/build-push-production-app.sh).
6. Plan the workloads root with that exact image tag. Apply after review. Validate the application and metrics target, then ensure NetworkPolicy is enabled in Terraform and verify them again. Do not turn off a working policy during subsequent releases.
7. Enable Jenkins only after the manual deployment, service health, credentials and least-privilege authorization checks are successful.

Example read-only checks, from the repository root after configuring the correct account and cluster:

```bash
git branch --show-current
aws sts get-caller-identity
kubectl config current-context
kubectl get nodes -L topology.kubernetes.io/zone,workload
kubectl get pods -A
kubectl get deploy,svc,ingress,hpa,pdb,pvc,networkpolicy -n production
kubectl rollout status deployment/nginx -n production --timeout=5m
kubectl get pvc -n monitoring
helm list -n monitoring
```

Verify the public ALB once its hostname and healthy targets are available:

```bash
ALB_DNS="$(kubectl get ingress production-app-ingress -n production \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
test -n "$ALB_DNS" && curl -fsS --max-time 15 "http://$ALB_DNS/"
```

For private monitoring access (run each port-forward in its own terminal):

```bash
kubectl port-forward -n production svc/nginx-service 9113:9113
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
```

In a separate terminal, inspect `curl -fsS http://127.0.0.1:9113/metrics`, open Prometheus at `http://127.0.0.1:9090/targets` and confirm the production target is UP, and access Grafana at `http://127.0.0.1:3000` with the configured credentials. Do not expose the monitoring services through a public Ingress.

## India-region migration — in progress (17 December 2026)

An independent local feature branch, `feature/india-regions-cloudwatch`, is being prepared from `v3` for the next deployment. **The GitHub branch you are reading still contains the US-region configuration. The changes below have not been merged or deployed.** Do not run a US-region runbook against the new account or reuse an unrelated Terraform state.

| Area | Published baseline | India migration target |
| --- | --- | --- |
| Primary / DR | `us-east-1` / `us-west-2` | Mumbai `ap-south-1` / Hyderabad `ap-south-2` |
| Network | VPC-A + VPC-B and Transit Gateway | One primary application VPC across two AZs; remove VPC-B, EC2-B and Transit Gateway |
| Compute | Bastion, EC2-A, EC2-B, EKS | Bastion, EC2-A, EKS |
| RDS DR | Optional replica, snapshot or backup replication | Encrypted cross-region automated backups with seven-day retention; no continuously running DR database |
| Terraform state | Separate existing US roots | New account-guarded, encrypted, versioned S3 backend with lockfiles and distinct infra, addons, workloads and monitoring keys |
| AWS observability | Limited AWS-native monitoring | CloudWatch alarms and dashboards for infrastructure, selected log groups and SNS notifications; separate DR backup-health monitoring |
| Kubernetes observability | Prometheus/Grafana in v3 | Retain Prometheus, Grafana and Alertmanager for Kubernetes and NGINX metrics |
| Security and delivery | Existing access entries, IRSA and CI/CD | Account identity guards, explicit EKS access, CloudTrail and VPC Flow Logs, Terraform-managed ALB controller, restricted Jenkins identity and reviewed deployment plan |

The local implementation includes CloudWatch alarms for EC2, RDS, NAT and EBS; EC2 CloudWatch Agent metrics; EKS/RDS log retention; a scheduled Lambda that checks the replicated RDS restore window in Hyderabad; and a separate ALB monitoring layer to enable after the load balancer exists. The next steps are to finish Jenkins IAM/RBAC and pipeline hardening, review the Terraform plans, provision the infrastructure, deploy only the NGINX application and verify both AWS and Kubernetes observability.

Regional availability checks, backend preparation, formatting and static validation have been performed during the migration. A full deployment, DR restore drill and production smoke test have **not** been completed in the new regions. A backup-only DR design protects database recovery points; it is not automatic application failover. No voting or Java application is part of this deployment scope.

## Troubleshooting and operational checks

| Symptom | First checks |
| --- | --- |
| EC2/EKS creation fails | Account verification, region enablement, IAM, regional vCPU quota, AZ capacity and subnet free IPs |
| Pod Pending | `kubectl describe pod`, scheduling events, frontend taints and labels, resource requests, pod density, PVC/node AZ compatibility |
| CrashLoopBackOff / ImagePullBackOff | Describe pod, container logs and previous logs, ECR image/tag, node IAM and network access; check CSI mount errors |
| ALB 502/503 or no address | Controller logs, Ingress events, subnet tags, target health, readiness, security groups and NetworkPolicy |
| HPA metrics unavailable | Metrics Server, `kubectl top pods -n production`, CPU requests and HPA events |
| Prometheus target DOWN | NGINX exporter, Service port name, ServiceMonitor selectors, endpoint slices and network policy |
| Terraform state or access error | STS identity, configured region/bucket/key, backend initialization, lock ownership, upstream state and EKS access entry |
| Rollout failure | Compare deployed image and last known-good immutable tag, inspect events; plan/apply the known-good tag via the same Terraform state |

For a rollback, prefer restoring the previously verified immutable tag through the same workload Terraform root to keep state aligned. An emergency Kubernetes rollout undo might introduce drift; reconcile through Terraform afterwards.

## Security and production readiness

- Use private worker nodes and RDS, security-group-controlled access, IRSA, explicit EKS access and Kubernetes RBAC. Avoid storing application secrets or AWS credentials in Git.
- Keep `backend.hcl`, real `terraform.tfvars`, state, plan artifacts, private keys and kubeconfig private. Use scoped credentials and restrict state readers because outputs alone are not a security boundary.
- Validate account/region/state and Kubernetes context before every mutating command. Do not reuse old saved plans or run an old pipeline after switching AWS accounts.
- The public ALB uses HTTP in this lab. HTTPS with ACM, DNS, WAF where appropriate, more resilient NAT/RDS design, multiple frontend nodes, autoscaling, workload security policies, credential rotation, tested alarms and DR recovery drills remain production-hardening work.
- Review costs for EKS control plane, EC2, NAT, RDS, EBS, ALB, data transfer and logs/metrics. The baseline is not free-tier-only.
- Teardown in reverse dependency order: application and ALB first (while the controller and cluster are still available), add-ons next, infrastructure last. Check for remaining load balancers, EBS volumes and data resources; retain approved backups and state bucket. Review destroy plans and deletion settings before applying.

## Historical material

The previous [README at the v3 baseline commit](https://github.com/SubhamPanwarr/Production-v2/blob/b6a889014fa2cdef1196b0247360c496f3765f53/README.md) preserves the October 2026 voting-app CI, Blue/Green and canary experiments. Those applications are not part of this production rollout.

**Author:** Subham Panwar — AWS / DevOps engineering practice and reference project.

