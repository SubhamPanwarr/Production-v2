# Production-v2 — Availability and performance

- Date: 2027-01-02
- Status: Draft; calculations are hypothetical
- Baseline: feature/india-regions-cloudwatch @ b7f9ca1fd2f6070f43a53b0176cca6cedd48367c

## Performance fundamentals

Latency is time per operation; throughput is completed work per time. Report workload, success rate, measurement boundaries and percentiles. Example: a hypothetical increase from 300 to 600 successful requests/s at the same mean latency of 200 ms demonstrates increased observed throughput, not proof of doubled maximum capacity. Check p95/p99, errors, offered load, saturation and dependencies before drawing conclusions.

## Time-based availability

Availability (%) = (total expected minutes - unavailable minutes) / total expected minutes × 100.

Downtime allowance = total expected minutes × (1 - target / 100).

| Target | 30-day allowance | 365-day allowance |
|---|---:|---:|
| 99% | 432 min | 87.6 h |
| 99.9% | 43.2 min | 8.76 h |
| 99.99% | 4.32 min | 52.56 min |
| 99.999% | 25.92 s | 5.256 min |

For a 30-day month (43,200 minutes), 10 minutes of downtime gives 99.97685185% availability; the 99.99% target is missed by 5.68 minutes of excess downtime. Compare unrounded values. A request-based availability metric is a separate measurement model.

## Configured resilience and risks

| Evidence | Implication | Proposed next check / improvement |
|---|---|---|
| EKS node groups span two private subnets; general group desired 3, min 2, max 4; frontend group desired/min 1, max 2 | Multi-AZ placement is possible, not guaranteed; frontend deployment requires frontend nodes | Check actual pod and node AZ distribution, sufficient surviving capacity; consider approved zone spread and frontend capacity. |
| NGINX initial 3 replicas; HPA min 3/max 6 at 60% average CPU utilization; preferred hostname anti-affinity | Multiple replicas may share the same node and zone; HPA does not guarantee extra nodes | Verify metrics, scheduling feasibility and realistic scaling cost. |
| Readiness/liveness probes; PDB minAvailable 2; rolling update maxUnavailable 1 | Helps health handling and voluntary disruptions; PDB does not protect against involuntary AZ/node failure | Validate graceful rollout and recovery in controlled lab later. |
| RDS db.t3.micro, private, encrypted, multi_az=false | DB-dependent future application has a single-AZ database dependency | Consider Multi-AZ after cost review. |
| Backup retention 1 day; deletion protection false; skip final snapshot true; delete automated backups true | Limited retention and destructive-operation exposure | Review retention, deletion safeguards and restore testing before real data use. |
| One NAT gateway shared by private route table | Shared outbound dependency and possible inter-AZ transfer cost | Assess dependency on egress and cost before considering AZ-local NAT or endpoints. |
| Secondary VPC/subnets and conditional RDS DR options; flags false by default | No proven cross-region database recovery or full application failover | Agree RTO/RPO later; check actual overrides and restore evidence before claiming DR. |
| ALB monitoring is optional and false by default | Alarm definitions do not prove monitoring is active | Check enabled state, actual metrics and alert route. |

## Proposed measurement approach

| Signal | Measurement |
|---|---|
| End-to-end availability | External authorized synthetic endpoint probe with documented expected service window and sampling interval. Report missing data; do not assume success. |
| Latency | Client-side duration, p50/p95/p99; ALB TargetResponseTime as a separate target-side indicator. |
| Throughput | Successful responses per second during an explicitly defined measurement window; distinguish requests attempted and errors. |
| Errors | HTTP status counts and timeouts; distinguish load balancer and target failures. |
| Capacity | Pod CPU/memory, replicas, node utilization and scheduling failures; database metrics only if relevant to the workload. |

The current optional ALB alarms include 5xx, average target response time, healthy hosts and connection errors. They are operational signals, not an availability guarantee or a complete end-to-end SLO.

## No live test performed

No live measurements, load tests, fault injections, failovers, or AWS costs were verified in this exercise. Historical verification log (2026-12-31) recorded no deployed EKS, RDS or ALBs during that inventory. Do not extrapolate it to current status.

## Evidence

- [EKS sizing](../../terraform/environments/prod/infra/eks.tf), [NGINX deployment](../../kubernetes/prod/03-application/deployment.yaml), [HPA](../../kubernetes/prod/03-application/hpa.yaml), [PDB](../../kubernetes/prod/03-application/pdb.yaml)
- [DB configuration](../../terraform/environments/prod/infra/data-services.tf), [RDS module](../../terraform/modules/rds/main.tf), [network](../../terraform/environments/prod/infra/network.tf), [DR configuration](../../terraform/environments/prod/infra/dr.tf), [DR defaults](../../terraform/environments/prod/infra/variables.tf)
- [ALB monitoring root](../../terraform/environments/prod/monitoring/main.tf), [monitoring defaults](../../terraform/environments/prod/monitoring/variables.tf), [alarms](../../terraform/modules/alb-monitoring/alarms.tf)
- [Verification log](../verification-log.md)
