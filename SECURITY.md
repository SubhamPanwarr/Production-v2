# Security Policy

## Reporting Vulnerabilities
Do not open public issues with exploit details, credentials, account IDs, or raw logs. Report privately to the repository maintainers.

## Hard Guardrails
- Never commit AWS keys, tokens, `.pem`/`.ppk` keys, `terraform.tfstate*`, `*.tfplan`, real `backend.hcl`, or `kubeconfig` files.
- Prefer short-lived OIDC federation over long-lived static credentials in CI/CD.
- Redact account IDs, internal IPs, and PII in docs and verification logs.

## Credential Management

- Prefer IAM roles and temporary credentials.
- Use GitHub Actions OIDC for AWS authentication where applicable.
- Never use root account access keys for automation.
- Verify the intended AWS account before cloud operations.
- Never publish raw Terraform state or sensitive plan output.

## Accidental Credential Exposure

If a credential is accidentally committed:

1. Revoke or rotate the exposed credential immediately.
2. Assess potential unauthorized access.
3. Remove the sensitive material from the repository.
4. Coordinate any required Git history remediation.
5. Document the incident using redacted evidence.

Adding a file to .gitignore does not remove previously tracked
files or sensitive information from Git history.
