import os
import json
import boto3

from datetime import datetime, timezone
from botocore.exceptions import ClientError

REGION = os.environ["DR_REGION"]
SOURCE_DB_ID = os.environ["SOURCE_DB_RESOURCE_ID"]
BACKUP_ARN = os.environ["REPLICATED_BACKUP_ARN"]
NAMESPACE = "ProductionV2/DR"

rds = boto3.client("rds", region_name=REGION)
cloudwatch = boto3.client("cloudwatch", region_name=REGION)


def lambda_handler(event, context):

    healthy = 0
    recovery_age = None
    candidates = []

    try:
        response = rds.describe_db_instance_automated_backups(
            DBInstanceAutomatedBackupsArn=BACKUP_ARN
        )
    except ClientError as error:
        if error.response["Error"]["Code"] != "DBInstanceAutomatedBackupNotFound":
            raise

        print("Replicated backup not found")
        response = {"DBInstanceAutomatedBackups": []}

    for backup in response.get("DBInstanceAutomatedBackups", []):

        if backup.get("DbiResourceId") != SOURCE_DB_ID:
            continue

        status = backup.get("Status", "").lower()
        restore_window = backup.get("RestoreWindow", {})
        latest_time = restore_window.get("LatestTime")

        if status in ("active", "replicating") and latest_time:
            candidates.append(latest_time)

    if candidates:
        latest_time = max(candidates)

        recovery_age = max(
            0,
            (
                datetime.now(timezone.utc) - latest_time
            ).total_seconds() / 60
        )

        healthy = 1

    dimensions = [
        {
            "Name": "SourceDBResourceId",
            "Value": SOURCE_DB_ID
        }
    ]

    metrics = [
        {
            "MetricName": "BackupHealthy",
            "Dimensions": dimensions,
            "Value": healthy,
            "Unit": "Count"
        }
    ]

    if recovery_age is not None:
        metrics.append(
            {
                "MetricName": "RecoveryPointAgeMinutes",
                "Dimensions": dimensions,
                "Value": recovery_age,
                "Unit": "None"
            }
        )

    cloudwatch.put_metric_data(
        Namespace=NAMESPACE,
        MetricData=metrics
    )

    result = {
        "source_db_resource_id": SOURCE_DB_ID,
        "backup_healthy": healthy,
        "recovery_point_age_minutes": recovery_age
    }

    print(json.dumps(result))

    return result
