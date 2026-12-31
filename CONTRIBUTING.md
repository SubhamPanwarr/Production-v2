# Contributing to Production-v2

## 1. Repository Purpose

Production-v2 is the flagship DevOps and SRE portfolio
repository for infrastructure, Kubernetes, CI/CD,
observability, disaster recovery and operational evidence.

Keep experimental code separate from reviewed implementations.

## 2. Learning Repository Boundaries

### Production-v2

- Terraform infrastructure and AWS architecture
- Kubernetes workloads and platform engineering
- Jenkins and GitHub Actions
- Observability and disaster recovery
- Architecture Decision Records (ADRs)
- Operational verification and troubleshooting evidence

### Python and SRE Automation Repository

- Python automation assignments P1-P10
- AWS and Linux automation
- API integrations and operational scripts
- Pytest tests, fixtures and Ruff checks
- Applied algorithm exercises D1-D4

### DSA Practice Repository

- Data structures and algorithms
- Problem-solving exercises
- Time and space complexity analysis
- Interview preparation and revision notes

## 3. Branch Management

Use short-lived branches for focused changes.

- feat/<description>
- fix/<description>
- docs/<description>
- refactor/<description>
- test/<description>

Preserve existing architecture and experimental branches
until their dependencies and unique changes are reviewed.

Do not merge US and India infrastructure configurations
without reviewing account, region and state boundaries.

Never rewrite shared branch history.
Use git revert for shared commits when rollback is required.
Force-with-lease is restricted to private branches.

## 4. Infrastructure Guardrails

- Verify the intended AWS account before cloud operations.
- Verify primary and disaster recovery regions.
- Maintain independent Terraform state boundaries.
- Review Terraform plans before applying changes.
- Assess blast radius, dependencies and cost.
- Do not introduce undocumented manual infrastructure drift.
- Obtain explicit approval before destructive operations.

## 5. Security

Never commit:

- AWS credentials or access tokens
- SSH private keys
- Terraform state or sensitive plans
- Real backend.hcl or sensitive tfvars files
- Kubernetes credentials or kubeconfig files
- Personal information or unredacted operational logs

Use sanitized configuration examples.
Prefer temporary credentials and OIDC federation.

See SECURITY.md for credential exposure procedures.

## 6. Commit Standards

Keep commits atomic and focused on one concern.

Examples:

- feat(eks): add workload autoscaling
- fix(terraform): correct subnet association
- docs(governance): add verification standards
- test(python): validate retry logic
- refactor(ci): simplify pipeline stages

## 7. Validation Standards

Run checks applicable to the proposed change:

- Terraform formatting and validation
- YAML and JSON syntax validation
- Kubernetes manifest validation
- Python linting and automated tests
- CI/CD workflow validation
- Security and secret scanning

Record unavailable checks as pending.
Never report unexecuted checks as successful.

## 8. Pull Request Requirements

Every pull request should include:

- Purpose and scope
- Target branch and environment
- Security review
- Applicable validation results
- Blast radius and cost assessment
- Rollback procedure
- Redacted verification evidence

Use .github/PULL_REQUEST_TEMPLATE.md.

## 9. Verification and Architecture Decisions

Record operational evidence in docs/verification-log.md.

Document significant architectural decisions using
docs/adr/0000-template.md.

Distinguish historical results from current verification.

## 10. Definition of Done

A change is complete when applicable checks have passed,
documentation is updated, risks are understood and the
rollback procedure is documented.

Blocked checks must remain explicitly identified.
