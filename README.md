# Production-v2

A hands-on, production-style AWS and Kubernetes DevOps project demonstrating infrastructure as code, container delivery, security, networking, storage, observability and disaster recovery.

**Start with [v3](https://github.com/SubhamPanwarr/Production-v2/tree/v3)** for the current NGINX application and Terraform-managed Kubernetes workloads. The default `main` branch is the earlier infrastructure and CI/CD learning baseline.

> Documentation updated 17 December 2026. This is a lab/reference architecture, not an assertion that a live production service is currently running.

## Branch guide

| Branch | Purpose |
| --- | --- |
| [main](https://github.com/SubhamPanwarr/Production-v2/tree/main) | Original two-layer Terraform infrastructure and add-ons, native Kubernetes deployments, voting-app CI/CD experiments |
| [v3](https://github.com/SubhamPanwarr/Production-v2/tree/v3) | Current production application: static NGINX, separate Terraform workload state, ECR delivery, Jenkins approval, Prometheus/Grafana |
| `feature/india-regions-cloudwatch` (local work in progress) | Mumbai primary, Hyderabad DR, simplified networking, AWS-native monitoring and deployment hardening |

The original voting application and Java login experiments are **not** the target production application. For new production work, use the v3 application in `app/` and manifests in `kubernetes/prod/`.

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
| Container delivery | Docker, Jenkins, ECR |
| Kubernetes | Deployments, Services, Ingress, HPA, PDB, StatefulSet, RBAC, NetworkPolicy, Jobs, CronJobs, DaemonSets |
| Platform integration | Helm, VPC CNI, CoreDNS, kube-proxy, EBS CSI, Secrets Store CSI, Metrics Server, IRSA |
| DevSecOps experiments | SonarQube Cloud, Trivy, Jenkins CI/CD, rollback |
| Observability | Prometheus and Grafana in `v3`; CloudWatch planned in the India migration |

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

For historical commands and troubleshooting details, see the [archived main README](https://github.com/SubhamPanwarr/Production-v2/blob/085034c25c39507ca29ac8226901f54f3fd178c4/README.md). For the current application path, use the [v3 documentation](https://github.com/SubhamPanwarr/Production-v2/tree/v3).

**Do not deploy both branch implementations into the same cluster or against the same unmanaged state.** Confirm that the target AWS account has no conflicting resources, and use the branch-specific backend, region and identity.

## Historical learning milestones

The older voting application demonstrates Python syntax checks, Docker builds and smoke tests, SonarQube Cloud analysis, Trivy scanning, ECR publishing, rolling updates and Blue/Green and weighted Canary routing. In the October 2026 lab, Jenkins preview deployment and an intentionally failed-image rollback were verified; the canary test observed 91 stable and 9 canary responses out of 100 requests. These are historical lab results, not current deployment or security guarantees.

The voting pipelines and manifests are retained for reference; the current NGINX application does not depend on Redis, PostgreSQL, a Java build, Maven or SonarQube. The [original October documentation](https://github.com/SubhamPanwarr/Production-v2/blob/085034c25c39507ca29ac8226901f54f3fd178c4/README.md) preserves detailed historical milestones and failure analysis.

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

## Security, cost and production readiness

- Keep AWS credentials, private keys, real `terraform.tfvars`, `backend.hcl`, state files, plans and kubeconfig out of Git. Treat state and plans as sensitive.
- Verify account, region, kube context, capacity and remaining cost before deploying. Never reuse a plan from a different account or branch.
- The baseline deliberately uses small node groups, one shared NAT Gateway, single-AZ RDS with disposable-lab deletion settings, and HTTP. These are cost-saving lab choices rather than full production resilience.
- Before real production use: add TLS/ACM, DNS and appropriate WAF controls, stronger data retention/deletion protection, multi-AZ availability, tested backups, node autoscaling and sufficient capacity, workload isolation, least-privilege automation and operational alerting.
- Delete Kubernetes load balancers/workloads while the EKS controller is still running, then add-ons and AWS infrastructure, reviewing every destroy plan. Keep the state bucket and any data that must survive.

## Author

Subham Panwar — AWS / DevOps engineering practice and reference project.

