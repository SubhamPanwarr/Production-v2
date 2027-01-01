# Day 01 - Bash Scripting for DevOps and SRE

## Overview

Four Bash operational utilities developed as part of
hands-on DevOps and SRE interview preparation.

Date: 2027-01-01

## Learning Objectives

- Bash variables, quoting and positional arguments
- Input validation and conditional statements
- Strict mode and pipeline failure handling
- File permissions and process monitoring
- CPU metric collection and parsing
- Exit-code contracts and stderr routing
- Regression testing and controlled fault injection
- ShellCheck static analysis

## Scripts

| Script | Purpose |
|---|---|
| server-info.sh | Demonstrate argument handling and server information |
| file-validation.sh | Validate file existence, type and readability |
| service-health.sh | Check whether a named process is running |
| cpu-monitor.sh | Measure CPU non-idle percentage and evaluate a threshold |

## Usage Examples

    ./server-info.sh app-server production
    ./file-validation.sh /etc/hosts
    ./service-health.sh bash
    ./cpu-monitor.sh 80

## Exit Codes

| Script | Exit code | Meaning |
|---|---:|---|
| server-info.sh | 0 | Success |
| server-info.sh | 1 | Invalid arguments |
| file-validation.sh | 0 | Valid readable file |
| file-validation.sh | 1 | Invalid arguments |
| file-validation.sh | 2 | File does not exist |
| file-validation.sh | 3 | Not a regular file |
| file-validation.sh | 4 | File is not readable |
| service-health.sh | 0 | Process running |
| service-health.sh | 1 | Invalid arguments |
| service-health.sh | 2 | Process not running |
| service-health.sh | 3 | Process check failed |
| cpu-monitor.sh | 0 | Below threshold |
| cpu-monitor.sh | 1 | Invalid threshold |
| cpu-monitor.sh | 2 | Threshold reached or exceeded |
| cpu-monitor.sh | 3 | Measurement or parsing failure |

## Validation Evidence

Environment: Ubuntu 24.04 on WSL2
ShellCheck version: 0.9.0

- Bash syntax validation: 4/4 passed
- ShellCheck static analysis: 4/4 passed
- Argument and permission validation: passed
- Process start and stop verification: passed
- CPU threshold boundary verification: passed
- CPU collection failure simulation: passed
- Missing and malformed CPU metric rejection: passed
- Out-of-range CPU metric rejection: passed
- CPU parser final validation: 11/11 passed

## Defects Identified and Resolved

1. Process names interpreted as command options.
2. CPU parsing failure when idle percentage reached 100.
3. Integer overflow during threshold validation.
4. Masked CPU collection pipeline failures.
5. Malformed CPU metrics silently converted to zero.

## Known Limitations

- Process existence does not guarantee application health.
- pgrep uses regular-expression matching.
- CPU non-idle percentage includes I/O wait.
- Integer rounding can affect threshold precision.
- CPU monitoring depends on the supported top output format.
- Leading-zero threshold arguments are rejected.
- These utilities are educational and diagnostic tools,
  not replacements for production observability platforms.

## Security and Operational Impact

- No AWS resources are created or modified.
- No credentials or sensitive configuration are required.
- No deployment pipelines are modified.
- Scripts are intended for local operational diagnostics.
- Fault injection uses temporary mock commands.

## Rollback

Remove the introduced files through a reviewed Git revert
if the change has already been merged.

## Future Enhancements

- Automated Bash tests using Bats
- CI-based ShellCheck validation
- Structured JSON output
- Decimal threshold comparisons
- Application-level health verification
- Prometheus and CloudWatch integration
