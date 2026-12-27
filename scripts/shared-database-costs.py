#!/usr/bin/env python3
"""Split the shared Postgres server's cost between teams.

Usage: shared-database-costs.py ENVIRONMENT [MONTHLY_COST]
Each service pays for the connections its size allows, the same limits as shared-database.sh.
"""

import json
import sys
from pathlib import Path

CONNECTIONS = {"small": 20, "medium": 40, "large": 60}
OWN_SERVER = {"custer", "pixel-wall", "promo-test"}


def shared_services(environment):
    services = []

    for path in sorted(Path("terraform/services", environment).glob("*.json")):
        config = json.loads(path.read_text(encoding="utf-8"))
        postgres = config["resources"].get("postgres")

        if postgres is None or config["service"] in OWN_SERVER:
            continue

        size = postgres.get("size", "small")
        services.append((config["costCentre"], config["service"], size))

    return sorted(services)


def main():
    if len(sys.argv) not in (2, 3) or sys.argv[1] not in ("dev", "prod"):
        print(__doc__)
        return 1

    environment = sys.argv[1]
    cost = float(sys.argv[2]) if len(sys.argv) == 3 else None
    services = shared_services(environment)

    print(f"### Shared Postgres cost split ({environment})\n")

    if not services:
        print("No services use the shared server yet, so the platform team pays for it.")
        return 0

    total = sum(CONNECTIONS[size] for _, _, size in services)

    print("| Cost centre | Service | Size | Share | Monthly cost |")
    print("| --- | --- | --- | --- | --- |")

    for cost_centre, service, size in services:
        share = CONNECTIONS[size] / total
        amount = "-" if cost is None else f"${cost * share:.2f}"
        print(f"| {cost_centre} | {service} | {size} | {share:.0%} | {amount} |")

    return 0


if __name__ == "__main__":
    sys.exit(main())
