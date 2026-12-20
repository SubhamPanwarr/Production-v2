# India CI/CD migration: Jenkins to GitHub Actions

This feature targets the production NGINX pipeline in `jenkins/Jenkinsfile.production-app` on the India infrastructure baseline `feature/india-regions-cloudwatch` (c5bc031). It does not migrate the separate Java/voting application pipelines or modify either monitoring implementation. Jenkins remains available until a controlled cutover.

## What is in the code

- `.github/workflows/production-cicd.yml`: unprivileged CI, opt-in scanned-image publishing, opt-in approved workload deployment. Third-party action references are pinned to exact release commits.
- `terraform/environments/prod/infra/github-actions-iam.tf`: optional GitHub OIDC provider, dedicated ECR publisher and EKS/workloads-state deployer roles, EKS access entry and role outputs. No access keys. The trust uses the immutable owner/repository IDs of this repository and an exact GitHub Environment subject.
- `scripts/github-actions-deploy-workloads.sh`: verifies AWS identity and ECR digest, checks restricted Kubernetes permissions, plans against the existing workload state, blocks delete/replacement actions, optionally applies, verifies rollout. No plan/state or raw sensitive logs are uploaded.
- `infra/eks.tf`: optional explicitly approved static egress IPv4 /32s without removing the existing administrator CIDR. No change by default.

The EKS access entry reuses the existing `production-jenkins-deployers` Kubernetes group because it already has namespace-scoped deployment and CRD discovery permissions; IAM identities remain separate. The bootstrap root manages the RoleBinding and the list-only CRD discovery binding. Jenkins's existing IAM configuration is unchanged. No new DR EKS cluster is created.

## Today: code only

Commit this change on `feature/india-regions-github-actions`. The first push runs offline Terraform validation, Docker build, nginx -t and Trivy HIGH/CRITICAL gating on a GitHub-hosted runner; it receives no AWS credentials. The publish and deploy jobs are skipped unless explicitly enabled. The IAM and runner CIDR changes are disabled by default. Do not apply AWS infrastructure today.

Review the Actions run. If Terraform init fails because a provider checksum for the runner platform is missing, regenerate/verify the lock file on a trusted workstation; do not disable checksum verification. If Trivy detects a vulnerability, remediate the base image/dependency and repeat, rather than bypassing the gate.

## Before activating the AWS workflow

The repository is public. Create two GitHub Environments under Settings > Environments:

| Environment | Deployment branch | Environment variables / secret |
| --- | --- | --- |
| production-publish | Restrict to exactly feature/india-regions-github-actions | AWS_PUBLISH_ROLE_ARN (after Terraform apply) |
| production-deploy | Restrict to exactly feature/india-regions-github-actions | AWS_DEPLOY_ROLE_ARN, TF_STATE_BUCKET; secret ALB_ADMIN_CIDR |

Configure required reviewers on both environments (particularly deployment). Protect the migration branch and restrict who can modify the workflow/approval settings. The OIDC subject when using an environment is not a branch condition: the environment's deployment branch protection is essential. Do not create the IAM roles or enable publishing before the branch restrictions are set. Never use untrusted pull-request workflows with a privileged environment.

At repository level under Settings > Secrets and variables > Actions > Variables, initially leave all of these absent or false:

- ENABLE_GITHUB_ACTIONS_PUBLISH = false
- ENABLE_GITHUB_ACTIONS_DEPLOY = false
- PRODUCTION_DEPLOY_RUNNER = unset
- GITHUB_ACTIONS_DEPLOY_MODE = plan

AWS role ARNs and state bucket name are configuration variables, not AWS credentials. Store the actual ALB administrator IPv4 /32 as an environment secret. Do not put AWS_ACCESS_KEY_ID or AWS_SECRET_ACCESS_KEY in the repository.

## Fresh infrastructure on the migration branch (future run)

Use only an empty/destroyed India environment, or intentionally review a plan against the existing matching baseline. Both monitoring experiments and this branch use the same resource names and state keys; never manage a single live installation concurrently from multiple branches.

1. Configure the existing Mumbai AWS CLI profile and S3 backend. Ensure the `jenkins_state_bucket_name` variable equals the actual state bucket; it is reused for the GitHub Actions workloads state permission.
2. Set `enable_github_actions = true` in the ignored infra terraform.tfvars **after** protecting the environments. If a GitHub OIDC provider already exists in the account, provide its exact ARN using `github_actions_existing_oidc_provider_arn` rather than creating a duplicate or claiming ownership of a shared provider. If CD is not ready, leave runner CIDRs empty. Continue the existing infrastructure, addons and bootstrap sequence; initialize/validate/plan and inspect every plan before apply. Bootstrap must actually apply the production namespace, security RBAC, secrets configuration and CRD discovery binding. The EKS workloads provider needs a running cluster for planning.
3. Read the new output values:

```bash
terraform -chdir=terraform/environments/prod/infra output -raw github_actions_publish_role_arn
terraform -chdir=terraform/environments/prod/infra output -raw github_actions_deploy_role_arn
```

Use those values as the corresponding environment variables. The repository was created after July 15, 2026, and the trust uses the immutable default OIDC subject format documented by GitHub. If OIDC authentication fails, verify the actual subject claims safely (never print the JWT) and the environment case, not a wildcard trust.
4. Set the publish toggle true and keep the deploy toggle false; use a reviewed push to the migration branch to trigger CI + ECR publishing. After the publish environment approval, the exact scanned public NGINX image is downloaded from the run's one-day artifact and pushed with an immutable unique tag. No Terraform artifacts, secrets or credentials are uploaded. Verify image tag, digest and ECR scan. A failed immutable-tag retry may require rerunning all jobs to produce a new tag.
5. For branch-only testing, use a reviewed push (an empty commit is sufficient after setup). GitHub's Run workflow / workflow_dispatch requires the workflow file to exist on the default branch first. Do not merge this branch into main merely to trigger it.

## CD networking: intentional prerequisite

This EKS API currently allows the administrator IP only at the public endpoint, and also has private endpoint access. Standard GitHub-hosted runners do not have a dedicated fixed address. Do not allow 0.0.0.0/0, all GitHub IP ranges, or dynamically widen the EKS API from CI. GitHub recommends against persistent self-hosted runners on public repositories.

Before enabling CD, provision an approved Linux x64 runner with secure connectivity to the Kubernetes API (e.g. a GitHub-hosted runner with eligible static/private connectivity, or a dedicated ephemeral runner in an appropriately restricted private repository design). Larger runners may require an eligible organization plan. Verify AWS CLI, jq, kubectl compatible with the cluster version, current Actions runner software and network egress to AWS/GitHub. If the approved solution uses fixed public egress, explicitly add only the confirmed /32(s) via `github_actions_runner_ipv4_cidrs`. If it uses a private route, leave the list empty.

There is no suitable secure deployment runner configured by this patch. Until a runner is selected, leave deployment disabled and continue local workloads Terraform from WSL using the published ECR image tag. Do not register your personal WSL machine as a public-repository runner.

## Test workload CD

Disable Jenkins deployment triggers for this same state before enabling GitHub Actions deployment. Do not run WSL or Jenkins plans/applies concurrently against the workload state. The existing S3 lock remains enabled.

Set PRODUCTION_DEPLOY_RUNNER to the exact approved runner label/name, ENABLE_GITHUB_ACTIONS_DEPLOY=true and GITHUB_ACTIONS_DEPLOY_MODE=plan. Trigger a reviewed push; approve production-publish and production-deploy. Confirm the deployment role can reach EKS and has its restricted RBAC, the ECR digest matches, and the sanitized resource actions in the plan summary are expected. The default plan mode never applies resources.

For an actual approved lab deployment, set GITHUB_ACTIONS_DEPLOY_MODE=apply and trigger another reviewed run. The environment reviewer approves the deployment job **before** a fresh plan is generated. The job rejects deletes/replacements and applies that exact fresh plan on the same runner. This is not post-plan human approval of the exact binary plan: perform the plan-mode dry run first or use a privately reviewed local plan if that approval model is required. Public GitHub job artifacts must not contain sensitive Terraform state or saved plans.

Check the NGINX Deployment and stateful workload rollouts, pods, ALB health and monitoring dashboards. If a job fails, inspect AWS/EKS and state privately in WSL; no raw plan/apply logs are exposed in the public workflow. Never force-unlock without confirming the lock holder. For rollback, use a previously verified immutable ECR tag through a reviewed local workloads Terraform plan (do not bypass state by editing live resources); investigate the failure before restarting deployment.

## Cutover and merge

After CI and CD are tested and accepted, merge the migration through PR into the India infrastructure baseline and then merge that common baseline into each monitoring branch separately. The workflow currently restricts execution to the migration branch; change the triggers, workflow branch guards and GitHub Environment branch allowlists deliberately for whichever monitoring branch is approved to deploy. Never allow both branches to deploy concurrently with the same backend. Preserve the Jenkins IAM and runner until the cutover succeeds; retire the Jenkins IAM access/key and automation in a separately reviewed change.

Reference:
- https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws
- https://docs.github.com/en/actions/reference/security/oidc
- https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow
- https://docs.github.com/en/actions/concepts/runners/larger-runners
- https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/add-runners
