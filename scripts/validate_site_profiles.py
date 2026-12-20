#!/usr/bin/env python3
"""Validate the versioned TWIN Browser site-profile configuration."""

import json
import sys
from pathlib import Path

PROFILE_FILE = Path("Compatibility/SiteProfiles.json")
EXPECTED_PROFILES = {"google", "yandex", "youtube", "twitch", "unknown"}
REQUIRED_FIELDS = {
    "name": str,
    "version": str,
    "strategy": str,
    "testedAdaptation": bool,
    "limitations": str,
}


def fail(message: str) -> None:
    print(f"Site profile validation failed: {message}", file=sys.stderr)
    raise SystemExit(1)


def main() -> None:
    try:
        payload = json.loads(PROFILE_FILE.read_text(encoding="utf-8"))
    except FileNotFoundError:
        fail(f"{PROFILE_FILE} is missing")
    except json.JSONDecodeError as error:
        fail(f"invalid JSON at line {error.lineno}, column {error.colno}: {error.msg}")

    if not isinstance(payload, dict) or type(payload.get("schemaVersion")) is not int or payload["schemaVersion"] != 1:
        fail("schemaVersion must be the integer 1")

    profiles = payload.get("profiles")
    if not isinstance(profiles, dict):
        fail("profiles must be a JSON object")

    actual = set(profiles)
    if actual != EXPECTED_PROFILES:
        missing = sorted(EXPECTED_PROFILES - actual)
        extra = sorted(actual - EXPECTED_PROFILES)
        fail(f"profile keys mismatch (missing={missing}, extra={extra})")

    for profile_name, profile in profiles.items():
        if not isinstance(profile, dict):
            fail(f"{profile_name} must be an object")
        for field, expected_type in REQUIRED_FIELDS.items():
            value = profile.get(field)
            # bool is a subclass of int in Python; exact typing avoids accepting 0/1.
            if type(value) is not expected_type:
                fail(f"{profile_name}.{field} must be {expected_type.__name__}")
            if expected_type is str and not value.strip():
                fail(f"{profile_name}.{field} must not be empty")

        if profile["strategy"] != "system-webkit":
            fail(f"{profile_name}.strategy must remain system-webkit until another engine is implemented")

    print(f"Validated {len(profiles)} site profiles (schema v1).")


if __name__ == "__main__":
    main()
