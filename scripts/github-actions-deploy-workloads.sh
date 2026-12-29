#!/usr/bin/env bash
# Run only from the approved production-deploy GitHub Environment.
# The Terraform plan remains private on the ephemeral runner.
set -euo pipefail
umask 077

: "${AWS_ACCOUNT_ID:?}" "${AWS_REGION:?}" "${EKS_CLUSTER:?}" "${ECR_REPOSITORY:?}"
: "${TF_STATE_BUCKET:?}" "${ALB_ADMIN_CIDR:?}" "${IMAGE_TAG:?}" "${EXPECTED_DIGEST:?}"
: "${WORKLOAD_DIR:?}" "${RUNNER_TEMP:?}" "${GITHUB_STEP_SUMMARY:?}"
DEPLOY_MODE="${DEPLOY_MODE:-plan}"
case "$DEPLOY_MODE" in plan|apply) ;; *) echo "Invalid deployment mode"; exit 1 ;; esac
[[ "$IMAGE_TAG" =~ ^nginx-gha-[0-9]+-[0-9]+-[0-9a-f]{7}$ ]]
for tool in aws terraform kubectl jq; do command -v "$tool" >/dev/null; done
test "$AWS_REGION" = "ap-south-1"
test "$AWS_ACCOUNT_ID" = "845315051719"

test "$(aws sts get-caller-identity --query Account --output text)" = "$AWS_ACCOUNT_ID"
actual_role="$(aws sts get-caller-identity --query Arn --output text)"
case "$actual_role" in
  "arn:aws:sts::$AWS_ACCOUNT_ID:assumed-role/production-v2-github-actions-deploy/"*) ;;
  *) echo "Unexpected deployment role"; exit 1 ;;
esac

actual_digest="$(aws ecr describe-images --repository-name "$ECR_REPOSITORY" --image-ids imageTag="$IMAGE_TAG" --query 'imageDetails[0].imageDigest' --output text)"
[[ "$EXPECTED_DIGEST" =~ ^sha256:[0-9a-f]{64}$ ]]
test "$actual_digest" = "$EXPECTED_DIGEST"

# Recheck the exact published image after deployment approval.
SCAN_DIGEST="$actual_digest"
[[ "$SCAN_DIGEST" =~ ^sha256:[0-9a-f]{64}$ ]]

for ((attempt=1; attempt<=60; attempt++)); do
  if scan_result="$(aws ecr describe-image-scan-findings \
    --region "$AWS_REGION" \
    --registry-id "$AWS_ACCOUNT_ID" \
    --repository-name "$ECR_REPOSITORY" \
    --image-id "imageDigest=$SCAN_DIGEST" \
    --no-paginate \
    --query '{status:imageScanStatus.status,counts:imageScanFindings.findingSeverityCounts}' \
    --output json 2>&1)"; then

    scan_status="$(jq -er '.status' <<< "$scan_result")"

    case "$scan_status" in
      COMPLETE)
        break
        ;;
      PENDING|IN_PROGRESS)
        echo "ECR scan $scan_status. Attempt $attempt/60."
        ;;
      *)
        echo "Unexpected scan status: $scan_status"
        exit 1
        ;;
    esac
  else
    case "$scan_result" in
      *ScanNotFoundException*)
        echo "Scan not available yet. Attempt $attempt/60."
        ;;
      *)
        printf '%s\n' "$scan_result" >&2
        exit 1
        ;;
    esac
  fi

  if ((attempt == 60)); then
    echo "ECR scan timed out. Deployment blocked."
    exit 1
  fi

  sleep 5
done

printf '%s\n' "$scan_result"

if ! jq -e '
  .status == "COMPLETE" and
  (.counts | type == "object") and
  ((.counts.CRITICAL // 0) == 0) and
  ((.counts.HIGH // 0) == 0)
' <<< "$scan_result" >/dev/null; then
  echo "ECR security gate failed. Deployment blocked."
  exit 1
fi

echo "ECR security gate passed."

private_dir="$(mktemp -d "$RUNNER_TEMP/production-deploy.XXXXXX")"
trap 'rm -rf "$private_dir"' EXIT
export KUBECONFIG="$private_dir/kubeconfig"
aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER" --alias production-mumbai-github-actions

# An approved runner must have network connectivity to the EKS endpoint.
kubectl --request-timeout=20s auth can-i create deployments.apps -n production
if kubectl --request-timeout=20s auth can-i get secrets -n production; then
  echo "Unexpected permission to read Kubernetes secrets"; exit 1
fi
if kubectl --request-timeout=20s auth can-i create namespaces; then
  echo "Unexpected permission to create namespaces"; exit 1
fi
kubectl --request-timeout=20s auth can-i list customresourcedefinitions

terraform -chdir="$WORKLOAD_DIR" init -input=false -reconfigure -lockfile=readonly \
  -backend-config="bucket=$TF_STATE_BUCKET" \
  -backend-config="key=production-v2-india/workloads/terraform.tfstate" \
  -backend-config="region=$AWS_REGION" \
  -backend-config="encrypt=true" \
  -backend-config="use_lockfile=true" \
  -backend-config="allowed_account_ids=[\"$AWS_ACCOUNT_ID\"]"
terraform -chdir="$WORKLOAD_DIR" validate -no-color

# Do not expose the raw plan or its JSON in logs/artifacts of this public repo.
# If plan/apply fails, diagnose from a trusted local administrator session.
plan="$private_dir/production.tfplan"
if ! terraform -chdir="$WORKLOAD_DIR" plan -input=false -no-color -lock-timeout=2m \
  -var="aws_region=$AWS_REGION" -var="eks_cluster_name=$EKS_CLUSTER" \
  -var="ecr_repository_name=$ECR_REPOSITORY" -var="image_tag=$IMAGE_TAG" \
  -var="alb_admin_cidr=$ALB_ADMIN_CIDR" -out="$plan" >"$private_dir/plan.log" 2>&1; then
  echo "Terraform plan failed. Check the same plan privately in WSL; raw logs are not published."
  exit 1
fi

terraform -chdir="$WORKLOAD_DIR" show -json "$plan" > "$private_dir/plan.json"
# Only resource addresses and action names go into the public job summary.
{
  echo "### Production workload plan ($DEPLOY_MODE)"
  printf 'Image: `%s`\n' "$IMAGE_TAG"
  echo '~~~'
  jq -r '.resource_changes[]? | select(.change.actions != ["no-op"]) | [.address, (.change.actions | join(","))] | @tsv' "$private_dir/plan.json"
  echo '~~~'
} >> "$GITHUB_STEP_SUMMARY"

# Match the existing Jenkins guard: block deletes and replacements.
jq -e '[.resource_changes[]? | select(.change.actions | index("delete"))] | length == 0' "$private_dir/plan.json" >/dev/null || {
  echo "Destructive plan detected. Review locally; deployment blocked."
  exit 1
}

if [[ "$DEPLOY_MODE" == plan ]]; then
  echo "Plan-only mode: no workload changes applied."
  exit 0
fi

# The production-deploy environment approval gates this job before any AWS
# access; apply this exact fresh guarded plan only when apply mode is enabled.
if ! terraform -chdir="$WORKLOAD_DIR" apply -input=false -no-color -lock-timeout=2m "$plan" >"$private_dir/apply.log" 2>&1; then
  echo "Terraform apply failed; inspect the current state and AWS/EKS privately before retrying."
  exit 1
fi
kubectl rollout status deployment/nginx -n production --timeout=5m
kubectl rollout status statefulset/stateful-web -n production --timeout=10m
echo "Workloads deployed and rollout verified." >> "$GITHUB_STEP_SUMMARY"
