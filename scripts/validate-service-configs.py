import json
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SERVICES_PATH = ROOT / "terraform/services"
CATALOGUE_PATH = ROOT / "terraform/catalogue/resources.json"

ORG = "team-delta-golden-path"

APPROVED_TEAMS = {
    "accounts",
    "analytics",
    "growth",
    "integrations",
    "links",
    "mobile",
}

RESERVED_NAMES = {
    "argocd",
    "demo-svc",
    "grafana",
    "other-svc",
    "postgres",
    "rdsadmin",
    "shared",
    "template0",
    "template1",
}

REQUIRED_FIELDS = {
    "schemaVersion",
    "service",
    "team",
    "costCentre",
    "environment",
    "request",
    "source",
    "resources",
}

LANGUAGES = ("go", "python")

# Prod files also hold the approved image. Promote to prod in linkly-gitops writes it.
PROD_FIELDS = REQUIRED_FIELDS | {"image"}

NAME_PATTERN = re.compile(
    r"[a-z](?:[a-z0-9]|-(?=[a-z0-9])){2,29}"
)

REPOSITORY_PATTERN = re.compile(
    rf"{ORG}/(?!\.{{1,2}}$)[A-Za-z0-9._-]{{1,100}}"
)

COMMIT_PATTERN = re.compile(r"[a-f0-9]{40}")

DIGEST_PATTERN = re.compile(r"sha256:[a-f0-9]{64}")

def reject_duplicate_keys(pairs):
    result = {}

    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON key: {key}")

        result[key] = value

    return result


def load_json(path):
    return json.loads(
        path.read_text(encoding="utf-8"),
        object_pairs_hook=reject_duplicate_keys,
    )


def validate_request(request):
    if not isinstance(request, dict):
        return ["Request metadata must be an object."]

    errors = []

    if set(request) != {"issue", "requester"}:
        errors.append("Invalid request metadata fields.")

    issue = request.get("issue")

    if type(issue) is not int or issue < 1:
        errors.append("Request issue must be a positive integer.")

    requester = request.get("requester")

    if not isinstance(requester, str) or not requester.strip():
        errors.append("Request requester must be a non-empty string.")

    return errors


def validate_source(source):
    if not isinstance(source, dict):
        return ["Source must be an object."]

    errors = []

    source_type = source.get("type")
    fields = {"type", "repository", "commit"}

    if source_type == "template" and "language" in source:
        fields.add("language")

        if source["language"] not in LANGUAGES:
            errors.append("Unsupported language.")

    if set(source) != fields:
        errors.append("Invalid source fields.")
    repository = source.get("repository")
    commit = source.get("commit")

    if source_type not in ("template", "repository"):
        errors.append("Unsupported source type.")

    if (
        not isinstance(repository, str)
        or not REPOSITORY_PATTERN.fullmatch(repository)
    ):
        errors.append("Invalid source repository.")

    if (
        source_type == "template"
        and repository != f"{ORG}/linkly-service-template"
    ):
        errors.append("Invalid template repository.")

    if (
        not isinstance(commit, str)
        or not COMMIT_PATTERN.fullmatch(commit)
    ):
        errors.append("Source commit must be a full SHA.")

    return errors


def validate_resources(resources, catalogue):
    if not isinstance(resources, dict):
        return ["Resources must be an object."]

    errors = []

    if len(resources) > 20:
        errors.append("A maximum of 20 resource types is allowed.")

    for resource, settings in resources.items():
        if resource not in catalogue:
            errors.append(f"Unsupported resource: {resource}")
            continue

        if not isinstance(settings, dict):
            errors.append(f"{resource}: settings must be an object.")
            continue

        definition = catalogue[resource]

        if "tiers" in definition:
            option_key = "size"
            options = definition["tiers"]
        else:
            option_key = "type"
            options = definition["types"]

        if set(settings) != {option_key}:
            errors.append(
                f"{resource}: expected only '{option_key}'."
            )
            continue

        choice = settings[option_key]

        if not isinstance(choice, str) or choice not in options:
            errors.append(
                f"{resource}: unsupported {option_key}. "
                f"Allowed: {', '.join(sorted(options))}."
            )

    return errors

def validate_image(image):
    if not isinstance(image, dict) or set(image) != {"digest"}:
        return ["Image must be an object with only a digest."]

    digest = image["digest"]

    if not isinstance(digest, str) or not DIGEST_PATTERN.fullmatch(digest):
        return ["Image digest must be a full sha256 digest."]

    return []

def validate_config(config, filename, environment, catalogue):
    if not isinstance(config, dict):
        return ["Service configuration must be an object."]

    errors = []

    if set(config) != (PROD_FIELDS if environment == "prod" else REQUIRED_FIELDS):
        errors.append(
            "Configuration contains missing or unexpected fields."
        )

    version = config.get("schemaVersion")

    if type(version) is not int or version != 1:
        errors.append("Unsupported schema version.")

    service = config.get("service")

    if not isinstance(service, str):
        errors.append("Service name must be a string.")

    else:
        if not NAME_PATTERN.fullmatch(service):
            errors.append("Invalid service name.")

        if service.startswith("linkly-") or service in RESERVED_NAMES:
            errors.append("Service name is reserved.")

        if service != Path(filename).stem:
            errors.append("Service name must match its filename.")

    if (
        environment not in ("dev", "prod")
        or config.get("environment") != environment
    ):
        errors.append("Environment must match its directory.")

    team = config.get("team")

    if not isinstance(team, str) or team not in APPROVED_TEAMS:
        errors.append("Service must belong to an approved team.")

    if config.get("costCentre") != team:
        errors.append("Cost centre must match the service team.")

    errors.extend(validate_request(config.get("request")))
    errors.extend(validate_source(config.get("source")))

    errors.extend(
        validate_resources(config.get("resources"), catalogue)
    )

    if environment == "prod":
        errors.extend(validate_image(config.get("image")))

    return errors


def main():
    try:
        catalogue = load_json(CATALOGUE_PATH)
    except (OSError, ValueError) as error:
        print(f"Unable to load resource catalogue: {error}")
        return 1

    failures = 0
    checked = 0

    for environment in ("dev", "prod"):
        directory = SERVICES_PATH / environment

        if not directory.is_dir():
            print(f"Missing service directory: {directory}")
            failures += 1
            continue

        for path in sorted(directory.glob("*.json")):
            checked += 1

            try:
                config = load_json(path)

                errors = validate_config(
                    config,
                    path.name,
                    environment,
                    catalogue,
                )

            except (OSError, ValueError) as error:
                errors = [str(error)]

            if errors:
                failures += 1
                print(f"\nFAIL: {path.relative_to(ROOT)}")

                for error in errors:
                    print(f"  - {error}")

            else:
                print(f"PASS: {path.relative_to(ROOT)}")

    print(f"\nConfigurations checked: {checked}")
    print(f"Failed: {failures}")

    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
