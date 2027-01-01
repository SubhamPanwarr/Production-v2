# Linux Fault Drill 01 — CPU Saturation and Scheduling

## 1. Overview

| Parameter | Details |
|---|---|
| Date | 2027-01-01 |
| Project | Production-v2 |
| Category | Linux / SRE / Incident Response |
| Environment | Local Ubuntu WSL2 |
| Fault type | Controlled CPU-intensive workload |
| Severity | Simulated incident |
| Outcome | Successfully mitigated and recovered |
| AWS resources created | None |

## 2. Objectives

- Understand Linux process states and CPU scheduling.
- Establish baseline CPU and load measurements.
- Simulate a bounded CPU-intensive workload.
- Differentiate CPU contention from storage I/O contention.
- Identify the responsible process and logical CPU.
- Perform targeted mitigation using SIGTERM.
- Verify resource recovery and service availability.
- Demonstrate relative CPU scheduling using nice and renice.

## 3. Environment

| Component | Configuration |
|---|---|
| Operating system | Ubuntu 24.04.4 LTS |
| Kernel | 6.18.58.1-microsoft-standard-WSL2 |
| Virtualization | WSL2 |
| Logical CPUs | 4 |
| Shell CPU affinity | 0-3 |
| Memory | Approximately 7.55 GiB |
| Swap | 4 GiB |
| Inspected cgroup cpu.max | max 100000 |

### Environment verification commands

```bash
cat /etc/os-release
uname -r
systemd-detect-virt
nproc
nproc --all
taskset -pc $$
cat /sys/fs/cgroup/cpu.max
```

The required Linux monitoring utilities were already available.
No additional packages were installed.

The stress-ng and stress utilities were not installed.
Native Bash was used for controlled fault injection.

## 4. Safety Boundaries

- Execute only in the local learning environment.
- Do not execute against production EC2 or EKS workloads.
- Restrict the workload to one logical CPU.
- Use automatic timeout and forced termination fallback.
- Identify exact process IDs before sending signals.
- Avoid indiscriminate killall or pkill commands.
- Verify that all injected workloads terminate.
- Verify existing services after mitigation.

## 5. Baseline Measurements

Baseline recorded at approximately 11:52:00 UTC.

```bash
date
uptime
mpstat -P ALL 1 3
```

| Metric | Baseline |
|---|---:|
| Load average (1 minute) | 0.16 |
| Load average (5 minutes) | 0.24 |
| Load average (15 minutes) | 0.18 |
| Overall user CPU | 0.42% |
| Overall system CPU | 0.58% |
| Overall I/O wait | 0.92% |
| Overall CPU idle | 97.75% |
| CPU 0 idle | 95.99% |

Interpretation:

The environment had substantial available CPU capacity.
There was no evidence of sustained CPU saturation.

## 6. Fault Injection

A CPU-intensive Bash loop was pinned to logical CPU 0.

```bash
timeout --kill-after=5s 180s taskset -c 0 \
  bash -c 'while :; do :; done' &

LAB_PID=$!
```

The timeout limited the workload duration to 180 seconds,
with a five-second forced termination fallback.

### Observed process hierarchy

```text
Interactive Bash shell (PID 393)
  |
  +-- timeout supervisor (PID 2551)
        |
        +-- CPU-intensive Bash worker (PID 2553)
```

| Parameter | Observed value |
|---|---|
| Supervisor PID | 2551 |
| Worker PID | 2553 |
| Worker state | R |
| Worker logical CPU | 0 |
| Worker CPU utilization | 99.9% |

These process IDs are historical evidence and must not be
reused in future fault drills.

## 7. Fault Diagnosis

Fault-state measurements began at approximately 11:52:28 UTC.

```bash
uptime
mpstat -P ALL 1 5
vmstat 1 5

ps -eo pid,ppid,psr,stat,pcpu,pmem,comm \
  --sort=-pcpu | head -n 8
```

### Observed metrics

| Metric | Fault state |
|---|---:|
| Load average (1 minute) | 0.39 |
| Load average (5 minutes) | 0.28 |
| Load average (15 minutes) | 0.20 |
| CPU 0 user utilization | 100% |
| CPU 0 idle | 0% |
| Overall user CPU | 25.01% |
| Overall CPU idle | 74.74% |
| Overall I/O wait | 0% |
| Worker CPU utilization | 99.9% |
| Runnable tasks during interval samples | 1 |
| Blocked tasks during interval samples | 0 |

### Root cause

The injected Bash loop continuously consumed CPU time on
logical CPU 0.

Because the environment contained four logical CPUs, one
fully utilized logical CPU represented approximately 25%
of aggregate CPU capacity.

The remaining CPUs retained substantial available capacity.

This demonstrated localized CPU utilization rather than
host-wide CPU saturation.

The single-worker experiment did not establish a sustained
runnable-task backlog. The subsequent two-worker experiment
demonstrated actual scheduling contention.

No evidence established that Jenkins, Docker or other
existing services experienced performance degradation.

## 8. Mitigation

The fault workload supervisor was terminated using SIGTERM.

```bash
kill -TERM "$LAB_PID"
```

SIGTERM was preferred over SIGKILL to allow normal signal
handling before considering forced termination.

The timeout supervisor and CPU-intensive worker were
subsequently confirmed absent.

Exact signal-delivery and process-exit timestamps were
not recorded. Precise MTTR cannot be calculated.

## 9. Recovery Verification

Recovery measurements began at approximately 11:55:34 UTC.

```bash
jobs -l

ps -p 2551,2553 -o pid,ppid,stat,pcpu,comm

date
uptime
mpstat -P ALL 1 5
vmstat 1 5
```

| Metric | Baseline | Fault | Recovery |
|---|---:|---:|---:|
| CPU 0 idle | 95.99% | 0% | 100% |
| Overall CPU idle | 97.75% | 74.74% | 99.95% |
| Overall user CPU | 0.42% | 25.01% | 0.05% |
| Overall I/O wait | 0.92% | 0% | 0% |
| Load average (1 minute) | 0.16 | 0.39 | 0.18 |

The recovery vmstat samples showed no sustained runnable
or blocked-task backlog.

A transient I/O wait sample was observed, but subsequent
samples returned to normal.

Load average decayed gradually because it represents
historical exponentially weighted activity.

### Service verification

```bash
systemctl is-active jenkins docker

pgrep -a -u jenkins java

curl -s -o /dev/null -w '%{http_code}\n' \
  http://localhost:8080/login
```

| Service check | Observed result |
|---|---|
| Jenkins systemd service | active |
| Docker systemd service | active |
| Jenkins Java process | PID 1482 present |
| Jenkins login endpoint | HTTP 200 |
| Fault supervisor | Absent |
| Fault worker | Absent |

These checks establish basic service availability.
They do not establish complete application functionality
or the health of every Docker container.

## 10. CPU Scheduling Experiment

Two CPU-intensive workers were pinned to the same logical
CPU with different nice values.

```bash
timeout --kill-after=5s 90s taskset -c 0 \
  nice -n 0 bash -c 'while :; do :; done' &
LAB_A=$!

timeout --kill-after=5s 90s taskset -c 0 \
  nice -n 10 bash -c 'while :; do :; done' &
LAB_B=$!

sleep 1

PID_A=$(pgrep -P "$LAB_A" -x bash)
PID_B=$(pgrep -P "$LAB_B" -x bash)

ps -p "$PID_A,$PID_B" \
  -o pid,ppid,psr,ni,stat,pcpu,comm

pidstat -u -p "$PID_A,$PID_B" 1 5
```

### Reported initial CPU distribution

| Worker | PID | Nice | CPU share |
|---|---:|---:|---:|
| A | 2678 | 0 | 90.80% |
| B | 2677 | 10 | 9.60% |

### Priority adjustment

```bash
renice -n 0 -p "$PID_B"

pidstat -u -p "$PID_A,$PID_B" 1 5
```

### Reported CPU distribution after renice

| Worker | Nice | CPU share |
|---|---:|---:|
| A | 0 | 49.80% |
| B | 0 | 50.00% |

### Scheduling interpretation

Linux nice values influence relative scheduling weights.

For normal fair-scheduled workloads:

- Nice 0 has a scheduling weight of 1024.
- Nice 10 has a scheduling weight of 110.
- The approximate theoretical CPU distribution is 90:10.
- Equal nice values produce approximately equal CPU shares
  under comparable scheduling conditions.

Nice is not a fixed CPU utilization limit.

Actual CPU distribution also depends on scheduling groups,
cgroups, CPU affinity and other runnable workloads.

The scheduling percentages were reported during the
learning session. Raw pidstat output was not retained.

## 11. Final Cleanup

Cleanup verification was performed twice, at approximately
12:02:12 UTC and 12:03:08 UTC.

```bash
jobs -l

ps -p 2677,2678 -o pid,ppid,stat,ni,pcpu,comm

mpstat -P ALL 1 3
```

| Verification | Result |
|---|---|
| Background jobs | None |
| Worker PID 2677 | Absent |
| Worker PID 2678 | Absent |
| First overall CPU idle measurement | 100% |
| Second overall CPU idle measurement | 98.33% |
| Second CPU 0 idle measurement | 99.33% |
| Second overall I/O wait | 1.17% |

All identified injected workloads were confirmed terminated.

No further cleanup was required.

## 12. Production Troubleshooting Runbook

### Step 1: Establish scope

- Confirm customer impact, latency and error rates.
- Determine affected hosts, containers and services.
- Correlate recent deployments and configuration changes.

### Step 2: Identify resource contention

```bash
uptime
nproc
top
mpstat -P ALL 1 5
vmstat 1 5
pidstat -u 1 5
iostat -xz 1 5
```

Distinguish:

- Host-wide CPU contention.
- Single logical CPU utilization.
- Storage I/O contention.
- Container CPU quota throttling.
- CPU affinity and scheduling constraints.

### Step 3: Identify the responsible workload

```bash
ps aux --sort=-%cpu | head
ps -eo pid,ppid,stat,wchan:24,comm
```

For a verified application PID, inspect individual threads,
CPU affinity and the process's actual cgroup.

For Java applications, correlate hot threads with JVM
thread dumps and garbage collection metrics.

### Step 4: Mitigate safely

- Roll back a faulty deployment when appropriate.
- Shift traffic to healthy capacity.
- Pause or deprioritize non-critical batch workloads.
- Scale workloads after identifying the actual constraint.
- Prefer graceful termination before forced termination.
- Preserve diagnostic evidence when practical.

### Step 5: Verify recovery

- Customer-facing latency and error rates.
- CPU utilization and runnable-task backlog.
- I/O latency and blocked tasks.
- Application readiness and functional health.
- Stability throughout an appropriate observation window.

## 13. AWS and Kubernetes Production Lessons

### AWS EC2

- Correlate CloudWatch CPU metrics with Linux host metrics.
- Investigate per-core utilization and application threads.
- Distinguish EBS volume limits from EC2 instance EBS limits.
- Do not resize an instance solely because load average is high.
- Validate ALB error metrics and application latency.

### AWS EKS

- Node CPU headroom does not eliminate container throttling.
- CPU requests influence scheduling and HPA utilization.
- CPU limits enforce cgroup CPU bandwidth constraints.
- Monitor throttled-period ratios and application latency.
- Verify HPA maximum replicas and scaling conditions.
- Assess node allocatable capacity before scaling workloads.
- Use workload isolation for latency-sensitive applications.

These are production applicability lessons and simulated
interview scenarios, not AWS incidents executed during
this local fault drill.

## 14. Preventive Measures

- Establish baseline resource metrics.
- Alert on sustained CPU contention and application latency.
- Monitor per-core CPU utilization.
- Monitor container CPU throttling.
- Right-size CPU requests and limits.
- Separate batch workloads from latency-sensitive services.
- Use progressive deployments and rollback procedures.
- Maintain documented troubleshooting runbooks.
- Conduct periodic controlled fault drills.

## 15. Evidence Limitations

- Experiments were conducted on WSL2, not production EC2.
- Windows host scheduling and virtualization may influence
  Linux guest measurements.
- No actual customer-facing outage was generated.
- Exact MTTR was not measured.
- Raw scheduling-lab pidstat output was not retained.
- The inspected cgroup configuration does not establish
  every workload's effective CPU limits.
- Basic service checks do not establish complete service health.

## 16. Definition of Done

- [x] Environment verified.
- [x] Baseline metrics collected.
- [x] Controlled CPU workload injected.
- [x] Responsible process identified.
- [x] CPU behavior diagnosed.
- [x] Targeted mitigation performed.
- [x] Resource recovery verified.
- [x] Jenkins and Docker service status verified.
- [x] Nice and renice experiment performed.
- [x] Final workload cleanup verified.
- [x] Production troubleshooting lessons documented.

## 17. Conclusion

The controlled fault drills demonstrated Linux CPU
utilization, process identification, relative scheduling,
targeted mitigation and recovery verification.

The exercises established a repeatable troubleshooting
approach applicable to DevOps and SRE investigations,
while preserving the distinction between local simulation
and production incident evidence.
