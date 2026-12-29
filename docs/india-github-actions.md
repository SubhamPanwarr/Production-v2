# India CI/CD migration: Jenkins to GitHub Actions

**Implementation status — 29 December 2026 (IST): first approved end-to-end NGINX workload deployment succeeded.**

- Branch: `feature/india-regions-github-actions`, based on the India CloudWatch baseline derived from the v3 project.
- Primary region: Mumbai (`ap-south-1`); disaster recovery: Hyderabad (`ap-south-2`).
- Application: `app/` (NGINX), ECR repository `production-app`, EKS cluster `production-eks-cluster`, namespace `production`.
- Workflow: [Mumbai production application CI/CD](../.github/workflows/production-cicd.yml).
- Successful plan-only test: [run #10](https://github.com/SubhamPanwarr/Production-v2/actions/runs/52532480013), commit `cf482d2`.
- Successful apply: [run #11](https://github.com/SubhamPanwarr/Production-v2/actions/runs/52537116745), commit `86a1528` (4m 24s).
- Scope: migration of the NGINX application pipeline, not the Java or voting application pipelines. No branch merge or repository cleanup was performed. Jenkins configuration is retained until a separately reviewed retirement.

## 1. Architecture and ownership

```mermaid
flowchart LR
    Git[Reviewed GitHub push] --> CI[Validate Terraform and build NGINX]
    CI --> Trivy[Trivy HIGH / CRITICAL gate]
    Trivy --> Pub[production-publish approval]
    Pub --> OIDC1[AWS OIDC publish role]
    OIDC1 --> ECR[Private immutable ECR image]
    ECR --> Scan[ECR scan gate]
    Scan --> Dep[production-deploy approval]
    Dep --> OIDC2[AWS OIDC deploy role]
    OIDC2 --> Gate[Verify image digest and scan]
    Gate --> SSM[Restricted SSM tunnel]
    SSM --> Bastion[Existing Mumbai bastion]
    Bastion --> EKS[Private EKS API]
    Gate --> State[S3 workload state and lock]
    EKS --> Plan[Terraform plan and destroy guard]
    Plan --> Mode{Deployment mode}
    Mode -->|plan| Summary[Sanitized action summary]
    Mode -->|apply| Deploy[Apply saved fresh plan and verify rollout]
    Deploy --> App[NGINX and StatefulSet]
    User[Authorized application client] --> ALB[Application Load Balancer]
    ALB --> App
```

GitHub-hosted ephemeral Ubuntu 24.04 runners perform all three jobs. Infrastructure provisioning remains an administrator-operated Terraform process; the CI/CD deploy role applies **only the workloads root**, not the infrastructure, addons, bootstrap or monitoring roots.

| Terraform root | Responsibility | Result on 29 Dec |
| --- | --- | --- |
| `infra` | Mumbai networking, EC2, EKS, RDS, ECR, IAM, S3, CloudWatch/security monitoring and Hyderabad DR backup resources | 148 added, 0 changed, 0 destroyed in initial apply; later IAM updates and SSM additions |
| `addons` | Managed EKS addons, IAM integrations, ALB controller, kube-prometheus-stack | 21 added; Helm releases deployed, monitoring pods running and three PVCs bound |
| `bootstrap` | Production namespace, service accounts, RBAC, SecretProviderClass, CRD discovery | 10 added |
| `workloads` | Application, autoscaling, ingress and stateful/operations manifests | First GitHub Actions apply created 8 managed manifests |
| `monitoring` | Additional monitoring configuration | Separate root not validated/applied in this session |

Mumbai hosts the application and primary database; Hyderabad hosts DR networking, KMS, replicated automated RDS backups and DR monitoring. Global IAM/security alerting in us-east-1 is not another application deployment region. CloudWatch infrastructure/DR resources and baseline Prometheus/Grafana/Alertmanager were provisioned; full application observability and DR restore testing are separate tasks.

## 2. Changes and implementation history

| Commit | Change / evidence |
| --- | --- |
| `c80da8f` | Rename reserved GitHub variable `GITHUB_ACTIONS_DEPLOY_MODE` to `GHA_DEPLOY_MODE`. |
| `08da6c5` | Incorporate EKS capacity (four general nodes desired) and Hyderabad replicated RDS backup monitoring fixes. |
| `4d9e876` | Correct CloudWatch EBS metric dimensions. |
| `bcccce8` | Run #6: first successful OIDC-authenticated ECR publish. ECR subsequently reported one CRITICAL finding; deployment was disabled. |
| `a590411` | Patch the scanner-reported zlib finding; build and nginx configuration test passed. Run #7 image ECR scan completed with empty severity counts. |
| `1914016` | Enforce ECR HIGH/CRITICAL gate at publish and deploy; update IAM policies for scan reads (2 in-place infrastructure changes). Run #8 failed when the scan was not yet available. |
| `3e76cf2` | Retry scan-not-found and pending/in-progress with bounded polling; run #9 succeeded. |
| `cf482d2` | Secure CD via restricted SSM tunnel, enable hosted runner deployment. Run #10 initially failed before planning due to missing `ALB_ADMIN_CIDR`; successful retry produced an eight-create plan. |
| `86a1528` | Run #11: first approved workload apply, rollout and live application verification successful. |

ECR initially reported `CVE-2026-4738` against installed `zlib` version `1.3.2-r1` (the vulnerability description referenced GDAL). The Dockerfile retains the digest-pinned NGINX Alpine base and BusyBox updates, and adds `apk add --no-cache 'zlib>=1.4-r0'`. The patched image `nginx-gha-52505556244-1-a590411` returned `COMPLETE` with an empty finding-count object. This is the scanner's reported result, not independent CVE applicability analysis or a guarantee that the image is vulnerability-free.

## 3. Workflow security and promotion

- **CI:** no AWS credentials or ID-token permission. Validate infra and workload roots with `terraform init -backend=false -lockfile=readonly` and `validate`; build Linux amd64 from `app/`; test `nginx -t`; fail Trivy on HIGH/CRITICAL, including unfixed findings. Third-party actions are pinned by commit. The exact scanned image tar and SHA-256 checksum are retained for one day only when publishing is enabled for the trusted branch.
- **Publish:** runs only after successful CI, from the trusted repository/branch and push or manual dispatch, with the publish gate enabled and the `production-publish` environment. Uses short-lived AWS OIDC credentials for `production-v2-github-actions-publish`, checks the account and assumed role, verifies the artifact checksum, pushes to private ECR with immutable tag `nginx-gha-<run-id>-<attempt>-<short-sha>`, captures the registry digest and waits for ECR scan completion. No static AWS access keys are needed by GitHub Actions.
- **ECR security gate:** query by exact immutable digest; up to 60 attempts with five-second sleeps for `ScanNotFoundException`, `PENDING` or `IN_PROGRESS`. Only `COMPLETE` with a valid counts object and zero HIGH/CRITICAL passes. Unexpected errors/statuses or timeout fail closed. The deploy job repeats the gate after its approval and independently matches the tag to the published digest.
- **Deploy:** assumes separate `production-v2-github-actions-deploy` role after `production-deploy` approval. Verifies AWS identity, image digest, ECR findings, SSM and Kubernetes RBAC. Uses locked, encrypted S3 workload state key `production-v2-india/workloads/terraform.tfstate` (`use_lockfile=true`). Workflow concurrency serializes deployment jobs; do not run Jenkins or local Terraform concurrently against this state.
- **Guard:** a fresh plan is produced on the ephemeral runner, only addresses/action names are shown in the job summary, delete/replacement actions are rejected, and in apply mode that exact saved plan is applied on the same runner. The environment approval is **before the fresh plan**, not a separate approval of its exact binary contents. Review a plan-only run first; if exact-plan approval is required, use an appropriately controlled private process.
- **Sensitive data:** no Terraform state, saved plans, raw plan/apply logs, secrets or credentials are uploaded. Temporary files and SSM sessions are cleaned up on exit. The image artifact contains only the public NGINX application; the Trivy/ECR image gates do not independently attest the exporter sidecar or every other cluster image.

## 4. Private EKS access through AWS Systems Manager

The EKS public endpoint remains restricted to the administrator's IPv4 /32, and private endpoint access is enabled. Standard hosted runner IP ranges were not added; `github_actions_runner_ipv4_cidrs` remained empty. No personal WSL runner, new persistent self-hosted runner or new CodeBuild project was required.

```text
GitHub-hosted runner
  OIDC -> STS deploy role -> SSM StartSession
  localhost:8443 (TLS server name = actual EKS hostname)
       -> Session Manager -> existing Mumbai bastion -> private EKS API:443
```

Changes made in the infra root:

- `github-actions-ssm.tf`: attach `AmazonSSMManagedInstanceCore` to the existing bastion's role; allow TCP 443 from its security group to the EKS cluster security group; create session document `prod-eks-deploy-port-forward` with fixed cluster hostname, remote port 443, local port 8443 and no caller-supplied host/port parameters. Three resources added.
- `github-actions-ssm-iam.tf`: add dedicated `restricted-eks-ssm-tunnel` inline policy allowing the deploy role to start sessions for the approved instance and document, explicitly denying other session targets/documents, reading this document and managing its own tagged session. One resource added.
- The runner verifies exact session document properties against the cluster endpoint before opening the tunnel. `kubectl` and the workloads Terraform provider preserve certificate authority verification and use the original EKS TLS server name while connecting to `https://127.0.0.1:8443`. The provider opt-in `TF_VAR_use_ssm_eks_tunnel=true` is set only for the deployment job.
- The Session Manager plugin install is pinned to version `1.2.936.0` and SHA-256 of the locally downloaded AWS package. The workflow uses AWS's latest package URL but rejects a checksum/version mismatch; future upstream changes require a deliberate pin review.
- The bastion tunnel was tested from WSL with `kubectl get nodes` and `kubectl get namespace production`, and subsequently from the actual OIDC deployment role in the GitHub-hosted runner. This does not constitute a comprehensive IAM/SSM security audit.

EKS access entry reuses the existing Kubernetes group `production-jenkins-deployers`, but the AWS roles for Jenkins and GitHub Actions remain separate. Bootstrap creates the namespace-scoped role binding and list-only CRD discovery binding. Direct secret reads and cluster namespace creation are not granted.

| Runner RBAC test | Expected / observed |
| --- | --- |
| Create deployments in `production` | yes |
| Get Secrets in `production` | no |
| Create namespaces | no |
| List CustomResourceDefinitions | yes |

An administrator impersonation check also denied deployment creation in `kube-system`. Namespace-scoped deployment permissions are powerful (e.g., they can change workloads); these checks alone do not guarantee full secret isolation.

## 5. Configuration and reproducible setup

The repository is public. Configure GitHub **Settings > Environments** and use deployment branch restrictions for exactly `feature/india-regions-github-actions`. Configure required reviewers on both environments and disable administrator bypass; protect the branch and workflow changes. The solo lab may allow self-review, but a real production process should require an independent reviewer. Environment-based OIDC subject trust is not by itself a branch condition. Verify the trust matches the repository's immutable owner/repository IDs and exact environment subject; do not broaden trust to a wildcard or print tokens.

| Environment | Type | Name | Value source |
| --- | --- | --- | --- |
| `production-publish` | Variable | `AWS_PUBLISH_ROLE_ARN` | infra output `github_actions_publish_role_arn` |
| `production-deploy` | Variable | `AWS_DEPLOY_ROLE_ARN` | infra output `github_actions_deploy_role_arn` |
| `production-deploy` | Variable | `TF_STATE_BUCKET` | Existing Mumbai state bucket |
| `production-deploy` | Variable | `SSM_TARGET_ID` | infra output `github_actions_ssm_target` |
| `production-deploy` | Secret | `ALB_ADMIN_CIDR` | Actual approved administrator IPv4 /32; keep private |

Required repository variables (Settings > Secrets and variables > Actions > Variables):

| Variable | Safe initial/idle value | Usage |
| --- | --- | --- |
| `ENABLE_GITHUB_ACTIONS_PUBLISH` | `false` | Set true to test OIDC/ECR publish. |
| `ENABLE_GITHUB_ACTIONS_DEPLOY` | `false` | Set true only after infra, addons, bootstrap and SSM setup are ready. |
| `GHA_DEPLOY_MODE` | `plan` | Default dry run; use `apply` only for a reviewed deployment. |

`PRODUCTION_DEPLOY_RUNNER` is no longer required. Role ARNs and bucket names are configuration values, not AWS credentials. Never store AWS_ACCESS_KEY_ID or AWS_SECRET_ACCESS_KEY in GitHub for this pipeline.

### Fresh environment runbook

1. Check the correct branch, AWS account/profile, regions and existing Mumbai S3 backend/state keys before provisioning. Never create a duplicate environment against an incorrect empty state. Do not manage a single installation concurrently from multiple feature branches.
2. Protect both GitHub environments before provisioning OIDC roles or enabling publishing. In the ignored infra `terraform.tfvars`, set `enable_github_actions = true`, keep `github_actions_runner_ipv4_cidrs = []`, and point `jenkins_state_bucket_name` at the existing state bucket. When a shared GitHub OIDC provider already exists, supply its exact ARN in `github_actions_existing_oidc_provider_arn` rather than creating or claiming a duplicate. The EKS IRSA OIDC provider is separate.
3. Initialize, validate and privately review saved plans for `infra`, then `addons`, then `bootstrap`; apply only the approved plans. Ensure the bastion SSM agent is installed, running and managed, and check that the custom session document targets the current EKS endpoint. Do not deploy workloads until the platform and production namespace/RBAC are ready.
4. Populate environment variables using these outputs and set the secret (do not paste the secret or full state into public logs):

~~~bash
cd ~/Production-v2
export AWS_PROFILE=production-v2
export AWS_REGION=ap-south-1
export AWS_PAGER=""
export TF_ROOT="$HOME/Production-v2/terraform/environments/prod"

aws sts get-caller-identity
terraform -chdir="$TF_ROOT/infra" output -raw github_actions_publish_role_arn; echo
terraform -chdir="$TF_ROOT/infra" output -raw github_actions_deploy_role_arn; echo
terraform -chdir="$TF_ROOT/infra" output -raw github_actions_ssm_target; echo
terraform -chdir="$TF_ROOT/infra" output -raw github_actions_ssm_document; echo
aws eks describe-cluster --name production-eks-cluster --query 'cluster.status' --output text
~~~

5. Enable publishing only; trigger a reviewed push, open that specific Actions run, choose Review deployments and approve `production-publish`. Verify ECR immutable tag/digest and scan status. Changing a repository variable alone does not trigger a run. A reviewed empty commit can trigger a branch test; the Run workflow button requires workflow dispatch availability from the default branch.
6. Disable Jenkins deployment triggers for the shared state. Enable deployment with mode `plan`, trigger a reviewed push, approve publish/deploy environments and examine the sanitized action summary. After successful plan-only testing and review, set mode `apply` and trigger another reviewed push. Approve the environments when the correct run is waiting; inspect the resulting deployment summary and live health.
7. After the test, return `GHA_DEPLOY_MODE` to `plan`. Disable the publish/deploy flags while the lab is idle or before teardown. A recreated bastion requires refreshing `SSM_TARGET_ID`; revalidate the session document following cluster recreation. Do not widen EKS public endpoint access to fix runner connectivity.

## 6. First deployment verification (29 Dec)

Run #10 plan-only created no resources. Its summary contained exactly the following proposed actions (8 create, 0 change, 0 destroy). Run #11 applied the workloads and completed both rollout checks; the following resource addresses were subsequently present in the S3-backed workload state:

| Manifest group | Managed files |
| --- | --- |
| Application | `deployment.yaml`, `hpa.yaml`, `ingress.yaml`, `pdb.yaml`, `service.yaml` |
| Operations | `cronjob.yaml` |
| Stateful | `headless-service.yaml`, `statefulset.yaml` |

| Check | Observed result |
| --- | --- |
| EKS | ACTIVE; 5 Ready worker nodes |
| NGINX Deployment | 3/3 replicas available; all 3 pods 2/2 Running, 0 restarts |
| StatefulSet | 2/2 replicas, both pods Running; rollout successful |
| HPA | CPU 1% of 60% target at validation; 3 minimum, 6 maximum, 3 replicas |
| PDB | 2 minimum available, 1 disruption allowed |
| Services / ALB | ClusterIP NGINX service, headless StatefulSet service; Ingress ALB hostname assigned |
| HTTP smoke test | Successful request to the ALB; body displayed **Production App v2** and **Rolling update successful.** |
| Deployed NGINX image | `nginx-gha-52537116745-1-86a1528` |
| Monitoring | kube-prometheus-stack deployed; Prometheus, Grafana, Alertmanager and related pods Running, three monitoring PVCs Bound |
| Health check | `nginx-health-check` configured every 15 minutes; manual Job completed successfully on 29 Dec at 14:16:54 UTC (19:46:54 IST), then was deleted. Automatic scheduled execution has not yet been observed. |
| Workload state | 8 managed resources and 2 data sources; state list verified from WSL |

The NGINX template also uses `nginx/nginx-prometheus-exporter:1.5.3`. All three NGINX replicas were on one frontend node at verification; availability across nodes/AZs needs further improvement. A healthy first deployment is not evidence that HPA scaling, node failover, rollback, backup restore or every alert has been tested.

### Manual CronJob validation

A one-off Job named `nginx-health-check-manual-1798553806` was created from the existing CronJob by the WSL administrator. `kubectl wait --for=condition=complete` succeeded and logs included `Health check completed successfully`. After verification the Job was deleted; Terraform continues to manage the CronJob itself. This validates execution of its job template, not the automatic scheduling controller or a new GitHub Actions deployment.

~~~bash
JOB_NAME="nginx-health-check-manual-$(date +%s)"
kubectl create job "$JOB_NAME" --from=cronjob/nginx-health-check -n production
kubectl wait --for=condition=complete "job/$JOB_NAME" -n production --timeout=180s
kubectl logs "job/$JOB_NAME" -n production
# Remove the one-off Job after reviewing the successful result.
kubectl delete job "$JOB_NAME" -n production
~~~

### Useful verification commands

~~~bash
kubectl get nodes
kubectl get pods -n production -o wide
kubectl get deployment,statefulset,svc,ingress,hpa,pdb,cronjob -n production
kubectl get jobs -n production
kubectl rollout status deployment/nginx -n production --timeout=300s
kubectl rollout status statefulset/stateful-web -n production --timeout=300s

ALB_DNS=$(kubectl get ingress production-app-ingress -n production \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -fsS --connect-timeout 10 --max-time 20 "http://$ALB_DNS/"

kubectl get deployment nginx -n production \
  -o jsonpath='{.spec.template.spec.containers[*].image}'
echo
terraform -chdir="$TF_ROOT/workloads" state list

aws ecr describe-image-scan-findings --region ap-south-1 \
  --repository-name production-app \
  --image-id imageTag=nginx-gha-52537116745-1-86a1528 \
  --query '{Status:imageScanStatus.status,Findings:imageScanFindings.findingSeverityCounts}' \
  --output json

kubectl get pods,pvc -n monitoring
helm list -A
~~~

## 7. Troubleshooting and operational guardrails

| Symptom | Resolution / next check |
| --- | --- |
| No Review deployments button; run green in about a minute | Open the run's job graph. A disabled publish flag skips publish; deploy also depends on publish. Enable only the intended stage and trigger a new reviewed run. |
| GitHub rejects variable name | Use `GHA_DEPLOY_MODE`, not a reserved `GITHUB_*` name. |
| Trivy or ECR HIGH/CRITICAL finding | Identify installed package, review applicability and remediation, rebuild/rescan. Do not bypass security gates. |
| ECR scan not immediately available | Wait using bounded polling; do not treat unavailable findings as zero vulnerabilities. |
| SSM target not managed or offline | Check agent status, instance role, network egress and managed instance registration. Verify approved document and target; do not grant unrestricted shell/port forwarding. |
| Missing `ALB_ADMIN_CIDR` | Set the environment secret in `production-deploy`; confirm exact name and approved /32. |
| TLS or EKS connection failure | Check SSM session, private endpoint DNS, bastion-to-cluster TCP 443 and correct TLS server name/CA. Never disable TLS verification. |
| Immutable ECR tag retry collision | A reviewed full rerun/new run produces another attempt-specific tag; keep digest identity checks. |
| Plan/apply fails or contains delete/replacement | Diagnose privately using trusted WSL/admin access and review current state. No force-unlock without confirming the holder; no concurrent workload runs. |
| Rollout fails | Inspect events, readiness, scheduling, registry pull and ALB target health. Use a previously verified immutable image through a reviewed Terraform plan; do not bypass state using untracked live image changes. |

For teardown, first disable publication/deployment and wait for or cancel active runs; confirm any tunnel is closed and retain the S3 backend. Review destroy plans in dependency order (workloads and dependent monitoring before bootstrap/addons and infra); decide backup retention separately. No destroy was performed as part of the migration validation.

## 8. Remaining work and cutover

- Confirm automatic scheduled CronJob execution (manual Job already passed) and review app metrics, alerts and logs; verify full monitoring separately.
- Exercise a controlled subsequent update and rollback, HPA scaling and node/AZ spreading, ALB target health/HTTPS, and Hyderabad backup recovery. Review permissions and SSM negative tests before treating this lab as production-ready.
- Make a controlled branch consolidation plan. Preserve v3 lineage, Mumbai and Hyderabad scope; repository/Java/voting-app cleanup is deferred. Merge only through a reviewed PR and deliberately update branch guards, triggers, environment allowlists and OIDC trust if required.
- Retire Jenkins triggers, credentials and legacy RBAC naming in a separate reviewed change after functional cutover acceptance. Do not allow two automation systems to modify the same workload state.
- Infrastructure Terraform remains separate from application CI/CD; no GitHub Actions infrastructure-apply pipeline was implemented.

## References

- [GitHub Actions OIDC in AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)
- [GitHub OIDC reference](https://docs.github.com/en/actions/reference/security/oidc)
- [Manually running workflows](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)
- [Skipping push/PR workflow runs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/skip-workflow-runs)
- [AWS Systems Manager Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html)
