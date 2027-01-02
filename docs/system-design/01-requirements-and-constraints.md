# Production-v2 — Requirements and constraints

- Date: 2027-01-02
- Status: Draft for review (learning lab; not a production commitment)
- Baseline: feature/india-regions-cloudwatch @ b7f9ca1fd2f6070f43a53b0176cca6cedd48367c
- Scope: production NGINX workload and surrounding AWS infrastructure. Voting and Java login applications are separate examples.

## Evidence convention

- **Configured:** supported by tracked code at the baseline; not proof of deployment.
- **Historical evidence:** dated operational observations, not current runtime evidence.
- **Proposed:** exercise requirements or future improvements, requiring owner approval.
- **Unknown:** requires validation. No AWS or Kubernetes API checks were performed in this review.

## Functional requirements (lab)

| ID | Expected behavior | Evidence / acceptance |
|---|---|---|
| FR-01 | An authorized client can retrieve the demo homepage. | Configured: NGINX static index, ALB ingress; verify HTTP 200 and expected page from authorized client when deployed. |
| FR-02 | An operator can deploy a versioned application image through the workload definitions. | Configured: ECR image/tag substitutions in workloads/main.tf and deployment.yaml; verify image digest and rollout status. |
| FR-03 | Operators can observe application health and request activity. | Configured: readiness/liveness, exporter and optional ALB alarms; verify metrics and health checks once deployed. |

Product search, login, checkout and product database retrieval are **proposed e-commerce exercise features**, not features verified in the scoped NGINX application. No business stakeholder approved them.

## Non-functional requirements (proposed interview scenario)

| ID | Target | Acceptance method |
|---|---|---|
| NFR-01 | 99.99% time-based monthly availability | Define expected service window; measure externally from an authorized monitoring source; calculate downtime. |
| NFR-02 | At least 95% of eligible requests complete within 300 ms at the agreed test load | Measure end-to-end p95, request success and a named workload/test duration. |
| NFR-03 | Sustain 300 successful requests/s at the agreed latency and error criteria | Controlled, authorized load test; stop on resource/cost limit. Target not measured. |
| NFR-04 | Protect stored customer data and limit access to authorized identities | Review storage encryption, access rules, secrets and transport. HTTPS is proposed for production; current ingress is HTTP-only. |

These fictional targets are teaching inputs, not a measured SLA or actual lab SLO. The scoped lab does not hold real customer data.

## Constraints

| ID | Boundary | Evidence / qualification |
|---|---|---|
| C-01 | AWS Mumbai primary and Hyderabad DR | Configured defaults in infra/variables.tf; actual variable overrides unknown. India-only customer-data residency is a proposed business constraint; also validate logs, backups, processing and transfers. |
| C-02 | Account budget notification target USD 40/month | Historical evidence: 2026-12-31 verification log; alerts are not an enforced spend cap. Recheck before deployment. |
| C-03 | INR 15,000/month ceiling | Fictional architecture comparison only; not the actual lab budget. |
| C-04 | Administrator-only ingress access | Configured: workload variable validation requires IPv4 /32; actual CIDR omitted. |
| C-05 | Available compute capacity and quotas | Exact current AWS quota and capacity unknown; check before scaling or provisioning. |
| C-06 | No infrastructure or repository change without owner approval | Applies to this exercise. No apply, destroy, state or cluster mutation. |

## Scope and exclusions

The baseline is a cost-conscious educational environment. It is not a certified high-availability production platform. No live performance, failover or compliance results are claimed. Separate business requirements from architectural choices: for example, availability is a target; Multi-AZ is one implementation option.

## Evidence

All paths are relative to the repository root at the baseline commit:

- [NGINX config](../../app/nginx.conf), [static homepage](../../app/index.html)
- [Workload configuration](../../terraform/environments/prod/workloads/main.tf), [variables](../../terraform/environments/prod/workloads/variables.tf)
- [Application deployment](../../kubernetes/prod/03-application/deployment.yaml), [ingress](../../kubernetes/prod/03-application/ingress.yaml)
- [Region defaults and DR flags](../../terraform/environments/prod/infra/variables.tf)
- [Historical operational evidence](../verification-log.md)
- [Availability and performance](03-availability-and-performance.md)
