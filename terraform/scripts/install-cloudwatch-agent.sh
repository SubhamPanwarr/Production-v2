#!/bin/bash

set -euo pipefail

# Install CloudWatch Agent with retry handling
for attempt in 1 2 3 4 5; do
    if dnf install -y amazon-cloudwatch-agent; then
        break
    fi

    if [ "$attempt" -eq 5 ]; then
        echo "CloudWatch Agent installation failed"
        exit 1
    fi

    sleep 30
done

# Create agent configuration directory
mkdir -p /opt/aws/amazon-cloudwatch-agent/etc

# Configure memory and root filesystem metrics
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'CONFIG'
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root"
  },
  "metrics": {
    "namespace": "CWAgent",
    "append_dimensions": {
      "InstanceId": "${aws:InstanceId}"
    },
    "aggregation_dimensions": [
      ["InstanceId"]
    ],
    "metrics_collected": {
      "mem": {
        "measurement": [
          "mem_used_percent"
        ],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": [
          "used_percent"
        ],
        "metrics_collection_interval": 60,
        "resources": [
          "/"
        ],
        "drop_device": true,
        "drop_original_metrics": [
          "disk_used_percent"
        ]
      }
    }
  }
}
CONFIG

# Load configuration and start the agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config \
    -m ec2 \
    -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

# Enable agent after reboot
systemctl enable amazon-cloudwatch-agent

# Verify service status
systemctl is-active amazon-cloudwatch-agent

echo "CloudWatch Agent installation completed"
