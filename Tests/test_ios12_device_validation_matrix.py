import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
MATRIX = (ROOT / "docs" / "IOS12_DEVICE_VALIDATION.md").read_text(encoding="utf-8")
README = (ROOT / "README.md").read_text(encoding="utf-8")


class IOS12DeviceValidationMatrixTests(unittest.TestCase):
    def test_matrix_requires_physical_iphone_6_and_ios_12_5_8(self):
        self.assertIn("physical iPhone 6", MATRIX)
        self.assertIn("iOS 12.5.8", MATRIX)
        self.assertIn("exact model", MATRIX)

    def test_matrix_separates_safari_baseline_from_twin_results(self):
        self.assertIn("Baseline comparison", MATRIX)
        self.assertIn("Safari baseline", MATRIX)
        self.assertIn("TWIN-specific", MATRIX)

    def test_matrix_covers_privacy_lifecycle_and_diagnostics(self):
        for section in ("Browser data and privacy", "Lifecycle and memory pressure", "Diagnostics"):
            self.assertIn(section, MATRIX)

    def test_matrix_covers_safe_sharing_and_private_browsing(self):
        self.assertIn("dummy `access_token`", MATRIX)
        self.assertIn("dummy `refresh_token`", MATRIX)
        self.assertIn("not added to local history", MATRIX)
        self.assertIn("private session has been discarded", MATRIX)
        self.assertIn("normal persistent browsing store is not affected", MATRIX)

    def test_matrix_does_not_allow_untested_items_to_be_marked_pass(self):
        self.assertIn("mark it **Not tested**", MATRIX)
        self.assertIn("Do not mark a row as passed", MATRIX)

    def test_readme_links_to_the_device_validation_matrix(self):
        self.assertIn("docs/IOS12_DEVICE_VALIDATION.md", README)


if __name__ == "__main__":
    unittest.main()
