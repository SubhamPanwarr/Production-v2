# ADR-0001: Availability versus cost for a proposed business-critical workload

- **Status:** Proposed (educational decision; not approved for implementation)
- **Date:** 2027-01-02
- **Owners:** Repository maintainer / DevOps (review pending)
- **Baseline:** feature/india-regions-cloudwatch @ b7f9ca1fd2f6070f43a53b0176cca6cedd48367c

## Context & Problem Statement

The fictional e-commerce scenario requires India-only customer data, 99.99% time-based monthly availability and a INR 15,000/month infrastructure ceiling. The actual lab is a static NGINX workload. Its historical account budget notification target is USD 40/month, not the fictional ceiling or a hard spending cap. The current code specifies two-AZ subnets, frontend desired capacity of one, Single-AZ RDS and a shared NAT gateway. No verified SLO or actual cost estimate is available.

## Options

| Option | Illustrative cost/month | Strength | Limitation |
|---|---:|---|---|
| A: Single AZ, Mumbai | INR 8,000 | Inexpensive; host redundancy may be possible | Cannot tolerate loss of the only AZ for critical AZ-local dependencies. |
| B: Multi-AZ, Mumbai | INR 14,000 | Reduces exposure to one AZ failure | Regional failure exposure; cost and actual availability unverified. |
| C: Multi-AZ Mumbai + Hyderabad DR | INR 25,000 | Potential regional recovery if fully designed and verified | INR 10,000 above fictional budget; more operations and recovery complexity. |

These figures came from the learning scenario and are not AWS pricing or measured expenditure.

## Decision

Select B as the preferred *candidate* for the fictional business-critical workload: INR 1,000 hypothetical budget headroom, eligible geography, and greater resilience than A. Reject A for its AZ-level risk and C for its fictional budget violation. The decision does not establish that B meets 99.99%; validate or escalate unmet availability and cost targets.

No Terraform changes are authorized. Keep the current lab architecture unchanged and record proposals separately. Before a real decision, estimate cost for actual regions, resources and traffic; confirm data-residency handling; establish sufficient surviving application capacity, database failover, and required outbound connectivity; agree on user-facing availability measurement. A multi-region deployment is not automatically required for 99.99%, nor is it a guarantee.

## Consequences

- Higher cost for redundant capacity and database failover.
- More operational complexity and need for controlled recovery validation.
- Regional outage risk remains in option B.
- One frontend node, one NAT and Single-AZ RDS in the current code are gaps relative to the proposed business design, not evidence of an outage.
- Any backup, logging or replication plan must satisfy residency, cost and recovery requirements.

## Rollback / Exit Criteria

Documentation-only: discard draft or revert a future approved documentation commit; no cloud rollback needed.

Before implementation: obtain owner approval, a cost estimate within the real approved budget, change plan and recovery criteria. If the availability/cost requirements cannot both be met, stop and escalate rather than silently changing either. Any future infrastructure rollback requires a separate reviewed plan, especially for a stateful database.

## Related evidence

- [ADR template](0000-template.md)
- [Requirements and constraints](../system-design/01-requirements-and-constraints.md)
- [Request flow](../system-design/02-request-and-data-flow.md)
- [Availability risks](../system-design/03-availability-and-performance.md)
