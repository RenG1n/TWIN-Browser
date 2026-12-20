import contextlib
import copy
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
VALIDATOR_PATH = ROOT / "scripts" / "validate_site_profiles.py"
PROFILE_PATH = ROOT / "Compatibility" / "SiteProfiles.json"

SPEC = importlib.util.spec_from_file_location("validate_site_profiles", VALIDATOR_PATH)
validator = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(validator)


class SiteProfileValidatorTests(unittest.TestCase):
    def setUp(self):
        self.payload = json.loads(PROFILE_PATH.read_text(encoding="utf-8"))

    def run_payload(self, payload):
        with tempfile.TemporaryDirectory() as directory:
            candidate = Path(directory) / "SiteProfiles.json"
            candidate.write_text(json.dumps(payload), encoding="utf-8")
            with mock.patch.object(validator, "PROFILE_FILE", candidate):
                with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                    validator.main()

    def test_current_profile_file_is_valid(self):
        with mock.patch.object(validator, "PROFILE_FILE", PROFILE_PATH):
            with contextlib.redirect_stdout(io.StringIO()):
                validator.main()

    def test_boolean_is_not_accepted_as_schema_version_one(self):
        invalid = copy.deepcopy(self.payload)
        invalid["schemaVersion"] = True
        with self.assertRaises(SystemExit):
            self.run_payload(invalid)

    def test_string_schema_version_is_rejected(self):
        invalid = copy.deepcopy(self.payload)
        invalid["schemaVersion"] = "1"
        with self.assertRaises(SystemExit):
            self.run_payload(invalid)

    def test_missing_site_profile_is_rejected(self):
        invalid = copy.deepcopy(self.payload)
        del invalid["profiles"]["twitch"]
        with self.assertRaises(SystemExit):
            self.run_payload(invalid)

    def test_unknown_strategy_is_rejected(self):
        invalid = copy.deepcopy(self.payload)
        invalid["profiles"]["google"]["strategy"] = "remote-chromium"
        with self.assertRaises(SystemExit):
            self.run_payload(invalid)


if __name__ == "__main__":
    unittest.main()
