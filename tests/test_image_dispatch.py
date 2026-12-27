"""Run from the platform root with python3 -m unittest discover -s tests."""
import os
import runpy
import subprocess
import sys
import unittest
from unittest.mock import Mock, patch

DIGEST = "sha256:" + "a" * 64


class ImageDispatch(unittest.TestCase):
    def test_only_commit_tag_dispatches(self):
        env = dict(SECRET_ARN="test", GITHUB_ORGANISATION="org", GITHUB_REPOSITORY="platform")
        with patch.dict(os.environ, env), patch.dict(sys.modules, boto3=Mock(), jwt=Mock()):
            handler = runpy.run_path("terraform/bootstrap/modules/platform-dispatcher/lambda/handler.py")["handler"]
        send = Mock()
        detail = {"repository-name": "demo", "image-digest": DIGEST, "action-type": "PUSH", "result": "SUCCESS"}
        event = {"source": "aws.ecr", "detail-type": "ECR Image Action", "detail": detail}
        with patch.dict(handler.__globals__, github_request=send, installation_token=lambda: "token"):
            for tag in [None, "", "latest", "sha256-abc.sig", "sha256-abc.att", "a" * 39, "a" * 40]:
                detail["image-tag"] = tag
                handler(event, None)
            detail["result"] = "FAILURE"
            handler(event, None)
        send.assert_called_once_with("/repos/org/platform/dispatches", "token", {
            "event_type": "image-ready", "client_payload": {"repository": "demo", "digest": DIGEST}
        })

    def test_bad_dispatch_cannot_select_all_configs(self):
        for name, digest in [("", DIGEST), ("../dev", DIGEST), ("demo", "invalid")]:
            result = subprocess.run(
                ["bash", "-ec", "source scripts/dev-configs.sh"],
                env=dict(os.environ, GITHUB_EVENT_NAME="repository_dispatch",
                         DISPATCH_SERVICE=name, DISPATCH_DIGEST=digest),
                capture_output=True,
            )
            self.assertNotEqual(result.returncode, 0)

    def test_delayed_or_missing_attestation(self):
        script = """
            sleep() { :; }
            cosign() {
              echo "$1"
              if [[ $1 == verify-attestation ]]; then
                (( ++attempt >= limit ))
              fi
            }
            attempt=0
            source scripts/verify-image.sh
        """
        for limit, expected in [(2, 0), (8, 1)]:
            result = subprocess.run(
                ["bash", "-c", script, "test", "demo", DIGEST, "a" * 40],
                env=dict(os.environ, GITHUB_EVENT_NAME="repository_dispatch", limit=str(limit)),
                capture_output=True, text=True,
            )
            self.assertEqual(result.returncode, expected, result.stderr)
            self.assertEqual(result.stdout.splitlines(), ["verify", "verify-attestation"] * min(limit, 7))
