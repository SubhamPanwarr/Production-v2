# Linux Fault Drill 02 — Memory Pressure, OOM and Cgroups

## 1. Overview

| Parameter | Details |
|---|---|
| Date | 2027-01-02 |
| Project | Production-v2 |
| Category | Linux / Docker / SRE |
| Environment | Ubuntu 24.04 on WSL2 |
| Fault type | Controlled cgroup-level memory exhaustion |
| Severity | Simulated incident |
| Outcome | Successfully reproduced, diagnosed and recovered |
| AWS resources created or modified | None |

## 2. Objectives

- Understand Linux virtual and physical memory allocation.
- Distinguish free memory from available memory.
- Identify memory pressure using multiple diagnostic signals.
- Investigate process memory consumption and OOM scores.
- Understand cgroup v2 memory accounting and enforcement.
- Demonstrate normal container memory allocation.
- Reproduce an isolated cgroup-level OOM kill.
- Correlate Docker metadata with Linux kernel evidence.
- Verify cleanup and existing service availability.
- Apply troubleshooting concepts to EC2 and EKS scenarios.

## 3. Environment

| Component | Observed value |
|---|---|
| Operating system | Ubuntu 24.04 |
| Kernel | 6.18.58.1-microsoft-standard-WSL2 |
| Logical CPUs | 4 |
| Total RAM | 7.6 GiB |
| Configured swap | 4.0 GiB |
| Swap device | /dev/sdc |
| Cgroup filesystem | cgroup2fs |
| Existing services | Jenkins and Docker |
| Docker image reused | voting-app-vote:latest |

All experiments were performed locally. No production or AWS
infrastructure was involved.

## 4. Baseline Memory Investigation

### Commands

```bash
date
free -h
swapon --show
vmstat 1 5
cat /proc/pressure/memory
```

### Observed baseline

| Metric | Value |
|---|---|
| Total RAM | 7.6 GiB |
| Used RAM | 1.0 GiB |
| Free RAM | 6.3 GiB |
| Buffers/cache | 342 MiB |
| Available RAM | 6.5 GiB |
| Configured swap | 4.0 GiB |
| Used swap | 0 B |
| Swap-in | 0 |
| Swap-out | 0 |

Memory PSI:

```text
some avg10=0.00 avg60=0.00 avg300=0.00 total=0
full avg10=0.00 avg60=0.00 avg300=0.00 total=0
```

### Interpretation

The WSL2 environment had adequate available memory,
no active swapping and no recorded memory pressure.

The baseline supported proceeding with a conservatively
limited Docker experiment.

## 5. Detailed Memory Analysis

### Commands

```bash
cat /proc/meminfo

ps aux --sort=-%mem | head -n 8

ps -eo pid,ppid,user,rss,vsz,pmem,comm \
  --sort=-rss | head -n 8

pidstat -r 1 5
```

### Selected observed memory fields

```text
MemTotal:        7918128 kB
MemFree:         6633736 kB
MemAvailable:    6820632 kB
Buffers:           11748 kB
Cached:           322092 kB
AnonPages:        671744 kB
Slab:              63752 kB
SReclaimable:      19820 kB
SUnreclaim:        43932 kB
SwapTotal:       4194304 kB
SwapFree:        4194304 kB
Dirty:                96 kB
Writeback:             0 kB
CommitLimit:     8153368 kB
Committed_AS:    2286692 kB
```

### Highest memory-consuming processes

| Process | PID | RSS (KiB) | Memory percentage |
|---|---:|---:|---:|
| Jenkins Java | 1482 | 541048 | 6.8% |
| dockerd | 704 | 86120 | 1.0% |
| buildkitd | 1384 | 49256 | 0.6% |
| snapd | 371 | 42244 | 0.5% |
| containerd | 531 | 38908 | 0.4% |

Jenkins VSZ was 5785196 KiB.

A large virtual address space does not establish equivalent
physical RAM consumption or a memory leak.

No major page faults were reported by the sampled pidstat output.

## 6. OOM Score Investigation

### Commands

```bash
for pid in 1482 704 1; do
    ps -p "$pid" -o pid,user,rss,comm
    cat "/proc/$pid/oom_score"
    cat "/proc/$pid/oom_score_adj"
done
```

### Observed values

| Process | PID | oom_score | oom_score_adj |
|---|---:|---:|---:|
| Jenkins Java | 1482 | 696 | 0 |
| dockerd | 704 | 338 | -500 |
| systemd | 1 | 667 | 0 |

The OOM killer considers memory consumption, adjustment values,
process eligibility and the scope of the memory constraint.

The highest reported score alone does not guarantee selection.

No matching OOM events were found in the initial kernel log check.

## 7. Cgroup v2 Investigation

### Commands

```bash
stat -fc %T /sys/fs/cgroup

cat /proc/self/cgroup

cat /proc/1482/cgroup

cat /sys/fs/cgroup/memory.current
cat /sys/fs/cgroup/memory.max
cat /sys/fs/cgroup/memory.high
cat /sys/fs/cgroup/memory.events
```

### Observed results

```text
Filesystem: cgroup2fs

Shell cgroup:
0::/non-systemd

Jenkins cgroup:
0::/system.slice/jenkins.service

memory.current: 1018601472
memory.max: max
memory.high: max
```

Baseline memory.events:

```text
low 0
high 0
max 0
oom 0
oom_kill 0
oom_group_kill 0
```

The inspected root cgroup had no configured hard memory
limit at that level. This does not imply unlimited physical
memory or the absence of limits elsewhere in the hierarchy.

## 8. Experiment Safety Controls

Both experiments were explicitly approved before execution.

| Control | Configuration |
|---|---|
| Container memory limit | 128 MiB |
| Container memory plus swap limit | 128 MiB |
| Effective cgroup swap allowance | 0 |
| CPU limit | 0.5 vCPU |
| PID limit | 32 |
| Network | none |
| Filesystem | Read-only |
| Automatic workload timeout | 60 seconds |
| Image pull policy | never |
| OOM experiment restart policy | no |

Only existing local Docker images were used.

The workload did not deliberately exhaust host memory.

## 9. Experiment A — Normal Memory Allocation

Container name:

```text
day02-memory-lab-normal
```

The Python workload allocated a 48 MiB bytearray,
touched its pages and retained the allocation for 30 seconds.

### Observed output

```text
memory.current: 17342464
memory.max: 134217728
memory.swap.max: 0

Allocating 48 MiB
Allocated MiB: 48.0
memory.current: 67936256

Experiment completed normally
```

Docker statistics:

```text
Memory usage: 55.42 MiB / 128 MiB
Memory percentage: 43.30%
PIDs: 1
```

Container termination:

```text
Status=exited
ExitCode=0
OOMKilled=false
```

### Memory accounting

| Metric | Value |
|---|---:|
| Initial cgroup memory | 16.54 MiB |
| Requested allocation | 48 MiB |
| Final sampled cgroup memory | 64.79 MiB |
| Cgroup memory increase | 48.25 MiB |
| Increment beyond requested allocation | 256 KiB |

The additional incremental charge may include allocator,
page table and other memory-accounting overhead.

Docker CLI memory usage and memory.current differ because
Docker's displayed usage can exclude certain cache charges.

Host available memory remained at 6.4 GiB during observation.
Swap usage and memory PSI remained zero.

The container was removed successfully after evidence collection.

## 10. Experiment B — Controlled Cgroup OOM

Container name:

```text
day02-memory-lab-oom
```

Container ID:

```text
dd0aa52139bfe324b53bbcc5634989d6d1c6aa5738da81a623c5c52ff5cee428
```

The workload attempted 24 allocations of 8 MiB each,
for a maximum requested allocation of 192 MiB.

Allocated pages were touched and retained.

The Python code was inspected and syntax-validated
before starting the container.

### Workload allocation logic

```python
blocks = []

for i in range(24):
    print("Attempting allocation:", (i + 1) * 8, "MiB")
    block = bytearray(8 * 1024 * 1024)

    for page in range(0, len(block), 4096):
        block[page] = 1

    blocks.append(block)

    print("memory.current:",
          (cg / "memory.current").read_text().strip())

    time.sleep(0.5)
```

The complete executed script also installed a 60-second alarm
and verified the effective memory and swap limits before allocation.

### Execution and inspection commands

```bash
docker start day02-memory-lab-oom

docker wait day02-memory-lab-oom

docker logs day02-memory-lab-oom

docker inspect day02-memory-lab-oom \
  --format 'Status={{.State.Status}} ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}}'
```

### Observed allocation progress

| Completed allocation | memory.current (bytes) |
|---|---:|
| 0 MiB | 17203200 |
| 8 MiB | 25436160 |
| 16 MiB | 33824768 |
| 24 MiB | 42151936 |
| 32 MiB | 50540544 |
| 40 MiB | 59191296 |
| 48 MiB | 67579904 |
| 56 MiB | 75968512 |
| 64 MiB | 84357120 |
| 72 MiB | 92745728 |
| 80 MiB | 101134336 |
| 88 MiB | 109522944 |
| 96 MiB | 117911552 |
| 104 MiB | 126189568 |
| 112 MiB | 134201344 |
| 120 MiB | Allocation attempt interrupted by OOM kill |

The last successful memory.current sample was approximately
127.98 MiB, not necessarily the exact peak usage.

Remaining headroom at that sample:

```text
134217728 - 134201344 = 16384 bytes
```

### Observed termination

```text
Status=exited
ExitCode=137
OOMKilled=true
```

Docker timestamps:

```text
StartedAt=2027-01-02T09:22:05.53786287Z
FinishedAt=2027-01-02T09:22:14.992271978Z
```

Calculated container runtime: approximately 9.45 seconds.

## 11. Kernel-Level OOM Evidence

### Command

```bash
dmesg -T | grep -Ei \
'out of memory|oom-kill|killed process|memory cgroup out of memory' \
| tail -n 20
```

### Selected evidence from actual kernel output

```text
python invoked oom-killer

oom-kill:constraint=CONSTRAINT_MEMCG

Memory cgroup out of memory:
Killed process 12609 (python)
total-vm:136732kB
anon-rss:127488kB
file-rss:12kB
shmem-rss:0kB
pgtables:308kB
oom_score_adj:0
```

The kernel log identified the same Docker container ID
through its cgroup scope.

The kernel timestamp was 09:18:16, whereas Docker reported
termination at 09:22:14 UTC. Both values are retained as
observed; the discrepancy was not independently investigated.

### Root cgroup counter comparison

| Counter | Before | After |
|---|---:|---:|
| low | 0 | 0 |
| high | 0 | 0 |
| max | 0 | 587 |
| oom | 0 | 1 |
| oom_kill | 0 | 1 |
| oom_group_kill | 0 | 0 |

These counters were observed at the inspected root cgroup
and include hierarchical events.

The value max=587 does not mean 587 OOM kills.

The kernel log and Docker metadata corroborate a
container-level OOM kill.

## 12. Root Cause Analysis

The workload progressively allocated and retained anonymous
memory within a cgroup limited to 128 MiB.

The Python runtime and other memory charges consumed part
of the container's memory capacity before test allocations began.

After successfully allocating 112 MiB, the next allocation
attempt could not be satisfied within the effective limits.

The Linux kernel invoked the memory-cgroup OOM killer
and terminated Python PID 12609.

The host still had substantial available memory.

### Confirmed root cause

Container-level memory exhaustion caused by a deliberately
bounded allocation workload exceeding its cgroup capacity.

### Excluded conditions

The observed evidence did not support:

- Host-wide memory exhaustion.
- Sustained swap thrashing.
- CPU saturation.
- A pre-existing uncontrolled application memory leak.
- Jenkins or Docker service termination.

Exit code 137 alone would not have established the root cause.
Kernel logs and Docker OOM metadata confirmed the diagnosis.

## 13. Host Impact and Recovery

### Post-fault observations

```text
Available RAM: 6.5 GiB
Swap used: 0 B

some avg10=0.29 avg60=0.11 avg300=0.02 total=101699
full avg10=0.29 avg60=0.11 avg300=0.02 total=99929
```

A brief increase in memory PSI was observed.

No sustained host swap activity was recorded.

### Cleanup commands

```bash
docker rm day02-memory-lab-oom

docker ps -a --filter name=day02-memory-lab

free -h

vmstat 1 5

cat /proc/pressure/memory

systemctl is-active jenkins docker

curl -sS --max-time 5 -o /dev/null \
  -w 'Jenkins HTTP status: %{http_code}\n' \
  http://localhost:8080/login

cat /sys/fs/cgroup/memory.events
```

### Final observed recovery

Recorded at 2027-01-02 09:28:14 UTC.

| Metric | Baseline | Recovery |
|---|---:|---:|
| Available RAM | 6.5 GiB | 6.5 GiB |
| Used RAM | 1.0 GiB | 1.0 GiB |
| Swap used | 0 B | 0 B |
| Swap-in/out | 0 | 0 |
| PSI some avg10 | 0.00 | 0.00 |
| PSI full avg10 | 0.00 | 0.00 |
| Jenkins | Active | Active, HTTP 200 |
| Docker | Active | Active |

Final memory PSI:

```text
some avg10=0.00 avg60=0.00 avg300=0.00 total=101699
full avg10=0.00 avg60=0.00 avg300=0.00 total=99929
```

Final cgroup counters:

```text
low 0
high 0
max 587
oom 1
oom_kill 1
oom_group_kill 0
```

No experimental containers remained.

No additional OOM kills or memory stalls were recorded
between the post-fault and final recovery measurements.

Cumulative counters were correctly preserved rather than
expected to reset after recovery.

## 14. Experiment Comparison

| Metric | Experiment A | Experiment B |
|---|---:|---:|
| Container memory limit | 128 MiB | 128 MiB |
| Requested allocation | 48 MiB | 192 MiB |
| Completed allocation | 48 MiB | 112 MiB |
| Last sampled memory | 64.79 MiB | 127.98 MiB |
| Exit code | 0 | 137 |
| OOMKilled | false | true |
| Host swap usage | 0 B | 0 B |
| Outcome | Normal exit | Expected cgroup OOM |

Both experiments achieved their intended objectives.

## 15. Production Troubleshooting Recommendations

The following are production recommendations derived from
the local experiments and hypothetical interview scenarios.
They are not evidence of incidents on actual AWS infrastructure.

### EC2 memory pressure

- Correlate MemAvailable, swap rates, PSI and application SLOs.
- Identify memory consumers using RSS, PSS and allocation trends.
- Investigate JVM heap, native memory and thread growth.
- Drain traffic before disruptive mitigation when capacity permits.
- Avoid clearing caches or disabling swap as routine remediation.

### EKS container OOM

- Inspect pod termination reason and previous container logs.
- Compare actual memory usage with requests and limits.
- Inspect cgroup memory.events and memory.stat where available.
- Distinguish cgroup OOM, node-wide OOM and kubelet eviction.
- Right-size memory using measured workload requirements.
- Roll back faulty deployments when evidence supports rollback.
- Validate fixes with sustained load and soak tests.

### Application memory growth

- Compare process RSS, PSS and managed-runtime allocation trends.
- Investigate native memory allocations and allocator retention.
- Measure thread counts, caches and anonymous memory growth.
- Use profiling in a controlled environment.
- Treat scheduled restarts as temporary mitigation rather
  than proof of permanent resolution.

## 16. Senior SRE Interview Takeaways

- Low free memory does not necessarily indicate memory pressure.
- MemAvailable is a better starting point for host memory headroom.
- Swap occupancy and active swapping are different conditions.
- Virtual memory reservation is not equivalent to resident RAM.
- Memory pressure can occur without an OOM kill.
- memory.high can introduce reclaim-related latency.
- memory.max constrains cgroup memory consumption.
- A container can be OOMKilled while the host has available RAM.
- Exit code 137 alone does not establish an OOM event.
- Kubernetes scheduling is based on resource requests.
- Memory limits and kubelet eviction are distinct mechanisms.
- Guaranteed QoS does not exempt containers from their limits.
- Recovery should be verified with resources, service health
  and workload-level metrics.

## 17. Limitations

- The experiments were conducted in WSL2, not EC2 or EKS.
- Physical Windows host memory pressure was not directly measured.
- Docker CLI statistics and raw cgroup accounting are not identical.
- The exact peak memory usage immediately before OOM was not captured.
- The kernel and Docker timestamp discrepancy was not resolved.
- The experiments demonstrate memory-limit enforcement,
  not a verified production application memory leak.

## 18. Definition of Done

- [x] Environment verified.
- [x] Baseline metrics collected.
- [x] Memory consumers investigated.
- [x] OOM scores inspected.
- [x] Cgroup v2 verified.
- [x] Safe normal memory allocation completed.
- [x] Controlled cgroup OOM reproduced.
- [x] Docker termination evidence captured.
- [x] Kernel OOM evidence captured.
- [x] Root cause established.
- [x] Experimental containers removed.
- [x] Host resource recovery verified.
- [x] Jenkins and Docker service status verified.
- [x] Production troubleshooting recommendations documented.

## 19. Conclusion

The experiments demonstrated the relationship between
application memory allocation, cgroup resource accounting,
memory limits, OOM termination and recovery verification.

The investigation established an evidence-based troubleshooting
approach applicable to Linux, Docker and Kubernetes environments
without creating a host-wide OOM incident or modifying AWS resources.
