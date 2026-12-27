import json
import os
import re
import time
from urllib.request import Request, urlopen

import boto3
import jwt


secretsmanager = boto3.client("secretsmanager")

SECRET_ARN = os.environ["SECRET_ARN"]
ORGANISATION = os.environ["GITHUB_ORGANISATION"]
REPOSITORY = os.environ["GITHUB_REPOSITORY"]

API = "https://api.github.com"


def github_request(path, token, payload=None):
    request = Request(
        f"{API}{path}",
        data=json.dumps(payload).encode() if payload is not None else None,
        headers={
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github+json",
            "Content-Type": "application/json",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "linkly-platform-dispatcher",
        },
        method="POST" if payload is not None else "GET",
    )

    with urlopen(request, timeout=10) as response:
        body = response.read()
        return json.loads(body) if body else None


def installation_token():
    credentials = json.loads(
        secretsmanager.get_secret_value(
            SecretId=SECRET_ARN
        )["SecretString"]
    )

    now = int(time.time())

    app_token = jwt.encode(
        {
            "iat": now - 60,
            "exp": now + 540,
            "iss": credentials["app_id"],
        },
        credentials["private_key"],
        algorithm="RS256",
    )

    installation = github_request(
        f"/repos/{ORGANISATION}/{REPOSITORY}/installation",
        app_token,
    )

    token = github_request(
        f"/app/installations/{installation['id']}/access_tokens",
        app_token,
        {
            "repositories": [REPOSITORY],
            "permissions": {"contents": "write"},
        },
    )

    return token["token"]


def handler(event, context):
    detail = event.get("detail", {})

    if (
        event.get("source") != "aws.ecr"
        or event.get("detail-type") != "ECR Image Action"
        or detail.get("action-type") != "PUSH"
        or detail.get("result") != "SUCCESS"
        # Only the application manifest carries a full Git commit tag.
        or not re.fullmatch(r"[0-9a-f]{40}", detail.get("image-tag") or "")
        or not re.fullmatch(r"[a-z][a-z0-9-]{2,29}", detail.get("repository-name") or "")
        or not re.fullmatch(r"sha256:[0-9a-f]{64}", detail.get("image-digest") or "")
    ):
        return {"dispatched": False}

    github_request(
        f"/repos/{ORGANISATION}/{REPOSITORY}/dispatches",
        installation_token(),
        {
            "event_type": "image-ready",
            "client_payload": {
                "repository": detail.get("repository-name"),
                "digest": detail.get("image-digest"),
            },
        },
    )

    return {"dispatched": True}