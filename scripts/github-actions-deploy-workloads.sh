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
: "${SSM_TARGET_ID:?Set SSM_TARGET_ID in production-deploy}"
[[ "$SSM_TARGET_ID" =~ ^i-[0-9a-f]+$ ]]
for tool in aws terraform kubectl jq session-manager-plugin setsid; do command -v "$tool" >/dev/null; done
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
tunnel_pid=""

cleanup() {
  rc=$?
  trap - EXIT

  session_id="$(sed -nE 's/.*Starting session with SessionId: ([A-Za-z0-9_-]+).*/\1/p' "$private_dir/ssm.log" 2>/dev/null | head -n 1 || true)"

  if [[ -n "$session_id" ]]; then
    if ! timeout 20s aws ssm terminate-session --session-id "$session_id" >/dev/null 2>&1; then
      echo "Warning: SSM session cleanup could not be confirmed."
      rc=1
    fi
  fi

  if [[ -n "$tunnel_pid" ]]; then
    kill -- "-$tunnel_pid" 2>/dev/null || true
    wait "$tunnel_pid" 2>/dev/null || true
  fi

  rm -rf "$private_dir"
  exit "$rc"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

export KUBECONFIG="$private_dir/kubeconfig"

aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER" --alias production-mumbai-github-actions

eks_host="$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')"
eks_host="${eks_host#https://}"
[[ "$eks_host" =~ ^[A-Za-z0-9.-]+$ ]]

# Verify the approved SSM document has the exact intended destination.
aws ssm get-document --name prod-eks-deploy-port-forward \
  --query Content --output text > "$private_dir/document.json"

jq -e --arg host "$eks_host" '
  .sessionType == "Port" and
  ((.parameters // {}) | length) == 0 and
  .properties == {
    host: $host, portNumber: "443",
    localPortNumber: "8443", type: "LocalPortForwarding"
  }
' "$private_dir/document.json" >/dev/null

setsid aws ssm start-session --target "$SSM_TARGET_ID" \
  --document-name prod-eks-deploy-port-forward \
  > "$private_dir/ssm.log" 2>&1 </dev/null &

tunnel_pid=$!

for ((attempt=1; attempt<=60; attempt++)); do
  if grep -q 'Port 8443 opened' "$private_dir/ssm.log"; then
    break
  fi

  if ! kill -0 "$tunnel_pid" 2>/dev/null; then
    echo "SSM tunnel process exited before opening port 8443."
    exit 1
  fi

  if ((attempt == 60)); then
    echo "SSM tunnel startup timed out."
    exit 1
  fi

  sleep 2
done

cluster_key="$(kubectl config view --minify -o jsonpath='{.clusters[0].name}')"

kubectl config set-cluster "$cluster_key" \
  --server=https://127.0.0.1:8443 \
  --tls-server-name="$eks_host" >/dev/null

export TF_VAR_use_ssm_eks_tunnel=true

echo "Restricted SSM EKS tunnel opened."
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
