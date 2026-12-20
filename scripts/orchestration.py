import argparse
import hashlib
import json
import os
import re
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from pathlib import Path

import boto3
from botocore.exceptions import ClientError


TABLE_NAME = os.environ.get(
    "ORCHESTRATION_TABLE", "linkly-orchestration"
)

table = boto3.resource("dynamodb").Table(TABLE_NAME)

COMPONENTS = {
    "infrastructure",
    "repository",
    "image",
}

STATUSES = {
    "pending",
    "ready",
    "failed",
}

CLAIM_DURATION_MINUTES = 15


def timestamp():
    return datetime.now(timezone.utc).isoformat()


def load_config(path):
    return json.loads(Path(path).read_text())


def config_revision(config):
    canonical = json.dumps(
        config,
        sort_keys=True,
        separators=(",", ":"),
    )

    return hashlib.sha256(canonical.encode()).hexdigest()


def request_id(config):
    return f"{config['request']['issue']}-{config['environment']}"


def json_default(value):
    if isinstance(value, Decimal):
        return int(value)

    raise TypeError(f"Unsupported type: {type(value)}")


def get_record(config):
    return table.get_item(
        Key={"request_id": request_id(config)},
        ConsistentRead=True,
    ).get("Item")


def require_record(config):
    record = get_record(config)

    if not record:
        raise RuntimeError("Orchestration record does not exist.")

    if record["config_revision"] != config_revision(config):
        raise RuntimeError("Configuration revision mismatch.")

    return record


def initialise(config):
    identifier = request_id(config)
    revision = config_revision(config)
    now = timestamp()

    item = {
        "request_id": identifier,
        "service": config["service"],
        "environment": config["environment"],
        "team": config["team"],
        "config_revision": revision,
        "infra_generation": 1,
        "infrastructure_status": "pending",
        "repository_status": "pending",
        "image_status": "pending",
        "deployment_status": "pending",
        "verification_status": "pending",
        "deployment_attempt": 0,
        "created_at": now,
        "updated_at": now,
    }

    try:
        table.put_item(
            Item=item,
            ConditionExpression="attribute_not_exists(request_id)",
        )

        print(f"Created orchestration record: {identifier}")

    except ClientError as error:
        if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise

        require_record(config)

        print(f"Orchestration record already exists: {identifier}")


def update_status(
    config,
    component,
    status,
    generation=None,
    repository_url=None,
    image_digest=None,
):
    identifier = request_id(config)

    names = {
        "#status": f"{component}_status",
    }

    values = {
        ":status": status,
        ":revision": config_revision(config),
        ":updated": timestamp(),
        ":ready": "ready",
    }

    updates = [
        "#status = :status",
        "updated_at = :updated",
    ]

    condition = (
        "attribute_exists(request_id) "
        "AND config_revision = :revision "
        "AND (#status <> :ready OR #status = :status)"
    )

    if component == "infrastructure":
        if generation is None:
            raise ValueError(
                "Infrastructure updates require a generation."
            )

        condition += (
            " AND infra_generation = :generation "
            "AND infrastructure_status <> :destroying"
        )

        values[":generation"] = generation
        values[":destroying"] = "destroying"

    if component == "repository" and status == "ready":
        expected_url = (
            "https://github.com/team-delta-golden-path/"
            f"{config['service']}"
        )

        if repository_url != expected_url:
            raise ValueError("Unexpected repository URL.")

        updates.append("repository_url = :repository_url")
        values[":repository_url"] = repository_url

        condition += (
            " AND (attribute_not_exists(repository_url) "
            "OR repository_url = :repository_url)"
        )

    if component == "image" and status == "ready":
        if not image_digest or not re.fullmatch(
            r"sha256:[a-f0-9]{64}",
            image_digest,
        ):
            raise ValueError("Invalid image digest.")

        updates.append("image_digest = :image_digest")
        values[":image_digest"] = image_digest

        condition += (
            " AND (attribute_not_exists(image_digest) "
            "OR image_digest = :image_digest)"
        )

    try:
        table.update_item(
            Key={"request_id": identifier},
            UpdateExpression="SET " + ", ".join(updates),
            ConditionExpression=condition,
            ExpressionAttributeNames=names,
            ExpressionAttributeValues=values,
        )

        print(f"{identifier}: {component} -> {status}")

    except ClientError as error:
        if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise

        raise RuntimeError(
            f"Rejected status update for {identifier}."
        ) from error


def claim_deployment(config):
    identifier = request_id(config)
    now = datetime.now(timezone.utc)
    expires = now + timedelta(minutes=CLAIM_DURATION_MINUTES)

    try:
        response = table.update_item(
            Key={"request_id": identifier},
            UpdateExpression=(
                "SET deployment_status = :claimed, "
                "deployment_attempt = deployment_attempt + :one, "
                "claim_expires_at = :expires, "
                "updated_at = :updated"
            ),
            ConditionExpression=(
                "attribute_exists(request_id) "
                "AND config_revision = :revision "
                "AND infrastructure_status = :ready "
                "AND repository_status = :ready "
                "AND image_status = :ready "
                "AND attribute_exists(image_digest) "
                "AND attribute_exists(repository_url) "
                "AND deployment_status = :pending"
            ),
            ExpressionAttributeValues={
                ":revision": config_revision(config),
                ":ready": "ready",
                ":pending": "pending",
                ":claimed": "claimed",
                ":one": 1,
                ":expires": int(expires.timestamp()),
                ":updated": now.isoformat(),
            },
            ReturnValues="ALL_NEW",
        )

        record = response["Attributes"]

        return {
            "claimed": True,
            "request_id": identifier,
            "deployment_attempt": int(record["deployment_attempt"]),
            "infra_generation": int(record["infra_generation"]),
            "config_revision": record["config_revision"],
            "image_digest": record["image_digest"],
            "repository_url": record["repository_url"],
        }

    except ClientError as error:
        if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise

        require_record(config)

        return {
            "claimed": False,
            "request_id": identifier,
        }


def invalidate_infrastructure(config, generation):
    response = table.update_item(
        Key={"request_id": request_id(config)},
        UpdateExpression=(
            "SET infrastructure_status = :destroying, "
            "infra_generation = infra_generation + :one, "
            "deployment_status = :pending, "
            "verification_status = :pending, "
            "updated_at = :updated "
            "REMOVE claim_expires_at"
        ),
        ConditionExpression=(
            "attribute_exists(request_id) "
            "AND config_revision = :revision "
            "AND infra_generation = :generation "
            "AND infrastructure_status <> :destroying "
            "AND deployment_status <> :running"
        ),
        ExpressionAttributeValues={
            ":revision": config_revision(config),
            ":generation": generation,
            ":destroying": "destroying",
            ":pending": "pending",
            ":running": "running",
            ":one": 1,
            ":updated": timestamp(),
        },
        ReturnValues="ALL_NEW",
    )

    return response["Attributes"]


def reset_infrastructure(config, generation):
    table.update_item(
        Key={"request_id": request_id(config)},
        UpdateExpression=(
            "SET infrastructure_status = :pending, "
            "updated_at = :updated"
        ),
        ConditionExpression=(
            "attribute_exists(request_id) "
            "AND config_revision = :revision "
            "AND infra_generation = :generation "
            "AND infrastructure_status = :destroying"
        ),
        ExpressionAttributeValues={
            ":revision": config_revision(config),
            ":generation": generation,
            ":destroying": "destroying",
            ":pending": "pending",
            ":updated": timestamp(),
        },
    )


def start_deployment(config, generation, attempt):
    table.update_item(
        Key={"request_id": request_id(config)},
        UpdateExpression=(
            "SET deployment_status = :running, "
            "updated_at = :updated "
            "REMOVE claim_expires_at"
        ),
        ConditionExpression=(
            "attribute_exists(request_id) "
            "AND config_revision = :revision "
            "AND infra_generation = :generation "
            "AND deployment_attempt = :attempt "
            "AND infrastructure_status = :ready "
            "AND deployment_status = :claimed "
            "AND claim_expires_at > :now"
        ),
        ExpressionAttributeValues={
            ":revision": config_revision(config),
            ":generation": generation,
            ":attempt": attempt,
            ":ready": "ready",
            ":claimed": "claimed",
            ":running": "running",
            ":now": int(datetime.now(timezone.utc).timestamp()),
            ":updated": timestamp(),
        },
    )


def complete_deployment(config, generation, attempt, status):
    table.update_item(
        Key={"request_id": request_id(config)},
        UpdateExpression=(
            "SET deployment_status = :status, "
            "updated_at = :updated"
        ),
        ConditionExpression=(
            "attribute_exists(request_id) "
            "AND config_revision = :revision "
            "AND infra_generation = :generation "
            "AND deployment_attempt = :attempt "
            "AND infrastructure_status = :ready "
            "AND deployment_status = :running"
        ),
        ExpressionAttributeValues={
            ":revision": config_revision(config),
            ":generation": generation,
            ":attempt": attempt,
            ":ready": "ready",
            ":running": "running",
            ":status": status,
            ":updated": timestamp(),
        },
    )


def recover_claim(config, generation, attempt):
    table.update_item(
        Key={"request_id": request_id(config)},
        UpdateExpression=(
            "SET deployment_status = :pending, "
            "updated_at = :updated "
            "REMOVE claim_expires_at"
        ),
        ConditionExpression=(
            "attribute_exists(request_id) "
            "AND config_revision = :revision "
            "AND infra_generation = :generation "
            "AND deployment_attempt = :attempt "
            "AND deployment_status = :claimed "
            "AND claim_expires_at <= :now"
        ),
        ExpressionAttributeValues={
            ":revision": config_revision(config),
            ":generation": generation,
            ":attempt": attempt,
            ":claimed": "claimed",
            ":pending": "pending",
            ":now": int(datetime.now(timezone.utc).timestamp()),
            ":updated": timestamp(),
        },
    )


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(
        dest="action",
        required=True,
    )

    for action in ["initialise", "get", "claim"]:
        command = commands.add_parser(action)
        command.add_argument("--config", required=True)

    update_parser = commands.add_parser("update")
    update_parser.add_argument("--config", required=True)
    update_parser.add_argument(
        "--component",
        choices=sorted(COMPONENTS),
        required=True,
    )
    update_parser.add_argument(
        "--status",
        choices=sorted(STATUSES),
        required=True,
    )
    update_parser.add_argument("--generation", type=int)
    update_parser.add_argument("--repository-url")
    update_parser.add_argument("--image-digest")

    for action in ["invalidate", "reset"]:
        command = commands.add_parser(action)
        command.add_argument("--config", required=True)
        command.add_argument(
            "--generation",
            type=int,
            required=True,
        )

    for action in ["start", "complete", "recover"]:
        command = commands.add_parser(action)
        command.add_argument("--config", required=True)
        command.add_argument(
            "--generation",
            type=int,
            required=True,
        )
        command.add_argument(
            "--attempt",
            type=int,
            required=True,
        )

        if action == "complete":
            command.add_argument(
                "--status",
                choices=["deployed", "failed"],
                required=True,
            )

    args = parser.parse_args()
    config = load_config(args.config)

    if args.action == "initialise":
        initialise(config)

    elif args.action == "get":
        print(json.dumps(
            require_record(config),
            default=json_default,
        ))

    elif args.action == "update":
        update_status(
            config,
            args.component,
            args.status,
            args.generation,
            args.repository_url,
            args.image_digest,
        )

    elif args.action == "claim":
        print(json.dumps(claim_deployment(config)))

    elif args.action == "invalidate":
        print(json.dumps(
            invalidate_infrastructure(
                config,
                args.generation,
            ),
            default=json_default,
        ))

    elif args.action == "reset":
        reset_infrastructure(config, args.generation)

    elif args.action == "start":
        start_deployment(
            config,
            args.generation,
            args.attempt,
        )

    elif args.action == "complete":
        complete_deployment(
            config,
            args.generation,
            args.attempt,
            args.status,
        )

    elif args.action == "recover":
        recover_claim(
            config,
            args.generation,
            args.attempt,
        )


if __name__ == "__main__":
    main()