import argparse
import hashlib
import json
import os
import re
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path

import boto3
from botocore.exceptions import ClientError


table = boto3.resource("dynamodb").Table(
    os.getenv("ORCHESTRATION_TABLE", "linkly-orchestration")
)

COMPONENTS = ("infrastructure", "repository", "image")
STATUSES = ("pending", "ready", "failed")
CLAIM_DURATION = 900


def timestamp():
    return datetime.now(timezone.utc).isoformat()


def epoch():
    return int(datetime.now(timezone.utc).timestamp())


def request_id(config):
    return f"{config['request']['issue']}-{config['environment']}"


def revision(config):
    return hashlib.sha256(
        json.dumps(config, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()


def output(value):
    print(json.dumps(value, default=lambda v: int(v) if isinstance(v, Decimal) else str(v)))


def get(config):
    record = table.get_item(
        Key={"request_id": request_id(config)},
        ConsistentRead=True,
    ).get("Item")

    if not record or record["config_revision"] != revision(config):
        raise RuntimeError("Missing record or configuration revision mismatch.")

    return record


def initialise(config):
    item = {
        "request_id": request_id(config),
        "service": config["service"],
        "environment": config["environment"],
        "team": config["team"],
        "config_revision": revision(config),
        "infra_generation": 1,
        "deployment_attempt": 0,
        "created_at": timestamp(),
        "updated_at": timestamp(),
        **{f"{component}_status": "pending" for component in COMPONENTS},
        "deployment_status": "pending",
        "verification_status": "pending",
    }

    try:
        table.put_item(
            Item=item,
            ConditionExpression="attribute_not_exists(request_id)",
        )
    except ClientError as error:
        if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise
        get(config)


def change(config, updates, condition, values, remove=(), optional=False):
    updates = {**updates, "updated_at": ":updated"}
    expression = "SET " + ", ".join(f"{k} = {v}" for k, v in updates.items())

    if remove:
        expression += " REMOVE " + ", ".join(remove)

    try:
        return table.update_item(
            Key={"request_id": request_id(config)},
            UpdateExpression=expression,
            ConditionExpression=(
                "attribute_exists(request_id) AND config_revision = :revision"
                f" AND ({condition})"
            ),
            ExpressionAttributeValues={
                **values,
                ":revision": revision(config),
                ":updated": timestamp(),
            },
            ReturnValues="ALL_NEW",
        )["Attributes"]
    except ClientError as error:
        if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise
        if optional:
            get(config)
            return None
        raise RuntimeError("Orchestration state transition rejected.") from error


def update(config, args):
    field = f"{args.component}_status"
    updates = {field: ":status"}
    values = {":status": args.status, ":ready": "ready"}
    condition = f"({field} <> :ready OR {field} = :status)"

    if args.component == "infrastructure":
        if args.generation is None:
            raise ValueError("Infrastructure updates require a generation.")

        condition += " AND infra_generation = :generation AND infrastructure_status <> :destroying"
        values.update({":generation": args.generation, ":destroying": "destroying"})

    if args.component in ("repository", "image") and args.status == "ready":
        if not re.fullmatch(r"[a-f0-9]{40}", args.expected_commit or ""):
            raise ValueError("Invalid expected commit.")

        values[":commit"] = args.expected_commit

        if args.component == "repository":
            expected_url = f"https://github.com/team-delta-golden-path/{config['service']}"
            if args.repository_url != expected_url:
                raise ValueError("Unexpected repository URL.")

            updates.update({"repository_url": ":url", "expected_commit": ":commit"})
            values[":url"] = expected_url
            condition += (
                " AND (attribute_not_exists(repository_url) OR repository_url = :url)"
                " AND (attribute_not_exists(expected_commit) OR expected_commit = :commit)"
            )
        else:
            if not re.fullmatch(r"sha256:[a-f0-9]{64}", args.image_digest or ""):
                raise ValueError("Invalid image digest.")

            updates["image_digest"] = ":digest"
            values[":digest"] = args.image_digest
            condition += (
                " AND repository_status = :ready AND expected_commit = :commit"
                " AND (attribute_not_exists(image_digest) OR image_digest = :digest)"
            )

    change(config, updates, condition, values)


def claim(config):
    record = change(
        config,
        {
            "deployment_status": ":claimed",
            "deployment_attempt": "deployment_attempt + :one",
            "claim_expires_at": ":expires",
        },
        " AND ".join([
            *(f"{component}_status = :ready" for component in COMPONENTS),
            "attribute_exists(repository_url)",
            "attribute_exists(expected_commit)",
            "attribute_exists(image_digest)",
            "deployment_status = :pending",
        ]),
        {
            ":ready": "ready", ":pending": "pending", ":claimed": "claimed",
            ":one": 1, ":expires": epoch() + CLAIM_DURATION,
        },
        optional=True,
    )

    output({**(record or {}), "claimed": record is not None, "request_id": request_id(config)})


def transition(config, args):
    condition = "infra_generation = :generation"
    values = {":generation": args.generation}
    updates, remove = {}, ()

    if args.action == "invalidate":
        condition += " AND infrastructure_status <> :destroying AND deployment_status <> :running"
        values.update({":destroying": "destroying", ":running": "running", ":pending": "pending", ":one": 1})
        updates = {
            "infrastructure_status": ":destroying",
            "infra_generation": "infra_generation + :one",
            "deployment_status": ":pending",
            "verification_status": ":pending",
        }
        remove = ("claim_expires_at",)

    elif args.action == "reset":
        condition += " AND infrastructure_status = :destroying"
        values.update({":destroying": "destroying", ":pending": "pending"})
        updates = {"infrastructure_status": ":pending"}

    else:
        condition += " AND deployment_attempt = :attempt"
        values[":attempt"] = args.attempt

        if args.action == "start":
            condition += " AND infrastructure_status = :ready AND deployment_status = :claimed AND claim_expires_at > :now"
            values.update({":ready": "ready", ":claimed": "claimed", ":running": "running", ":now": epoch()})
            updates = {"deployment_status": ":running"}
            remove = ("claim_expires_at",)

        elif args.action == "complete":
            condition += " AND infrastructure_status = :ready AND deployment_status = :running"
            values.update({":ready": "ready", ":running": "running", ":status": args.status})
            updates = {"deployment_status": ":status"}

        elif args.action == "recover":
            condition += " AND deployment_status = :claimed AND claim_expires_at <= :now"
            values.update({":claimed": "claimed", ":pending": "pending", ":now": epoch()})
            updates = {"deployment_status": ":pending"}
            remove = ("claim_expires_at",)

        elif args.action == "verify":
            condition += (
                " AND infrastructure_status = :ready"
                " AND deployment_status = :deployed"
                " AND (verification_status <> :ready OR verification_status = :status)"
            )
            values.update({
                ":ready": "ready",
                ":deployed": "deployed",
                ":status": args.status,
            })
            updates = {"verification_status": ":status"}

    record = change(config, updates, condition, values, remove)

    if args.action == "invalidate":
        output(record)


def retry(config):
    """Puts a stuck or failed deployment back in line. Deploy runs never overlap, so anything still claimed or running is left over."""
    record = change(
        config,
        {"deployment_status": ":pending", "verification_status": ":pending"},
        "infrastructure_status = :ready AND deployment_status IN (:failed, :claimed, :running)",
        {
            ":ready": "ready", ":pending": "pending", ":failed": "failed",
            ":claimed": "claimed", ":running": "running",
        },
        remove=("claim_expires_at",),
        optional=True,
    )

    output({"retried": record is not None, "request_id": request_id(config)})


def release(config, args):
    """Records a newer verified image, so the next deploy ships it. expected_commit stays the repository's first commit."""
    if not re.fullmatch(r"[a-f0-9]{40}", args.image_commit or ""):
        raise ValueError("Invalid image commit.")
    if not re.fullmatch(r"sha256:[a-f0-9]{64}", args.image_digest or ""):
        raise ValueError("Invalid image digest.")

    change(
        config,
        {
            "image_digest": ":digest", "image_commit": ":commit",
            "deployment_status": ":pending", "verification_status": ":pending",
        },
        "infrastructure_status = :ready AND repository_status = :ready AND image_status = :ready"
        " AND deployment_status IN (:pending, :deployed)",
        {
            ":digest": args.image_digest, ":commit": args.image_commit,
            ":ready": "ready", ":pending": "pending", ":deployed": "deployed",
        },
    )


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="action", required=True)

    for action in (
        "initialise", "get", "claim", "update",
        "invalidate", "reset", "start", "complete",
        "recover", "verify", "retry", "release",
    ):
        command = commands.add_parser(action)
        command.add_argument("--config", required=True)

        if action in ("invalidate", "reset", "start", "complete", "recover", "verify"):
            command.add_argument("--generation", type=int, required=True)

        if action in ("start", "complete", "recover", "verify"):
            command.add_argument("--attempt", type=int, required=True)

        if action == "update":
            command.add_argument("--component", choices=COMPONENTS, required=True)
            command.add_argument("--status", choices=STATUSES, required=True)
            command.add_argument("--generation", type=int)
            command.add_argument("--repository-url")
            command.add_argument("--image-digest")
            command.add_argument("--expected-commit")

        if action == "release":
            command.add_argument("--image-digest", required=True)
            command.add_argument("--image-commit", required=True)

        if action == "complete":
            command.add_argument("--status", choices=("deployed", "failed"), required=True)

        if action == "verify":
            command.add_argument("--status", choices=("ready", "failed"), required=True)

    args = parser.parse_args()
    config = json.loads(Path(args.config).read_text())

    if args.action == "initialise":
        initialise(config)
    elif args.action == "get":
        output(get(config))
    elif args.action == "claim":
        claim(config)
    elif args.action == "update":
        update(config, args)
    elif args.action == "retry":
        retry(config)
    elif args.action == "release":
        release(config, args)
    else:
        transition(config, args)


if __name__ == "__main__":
    main()