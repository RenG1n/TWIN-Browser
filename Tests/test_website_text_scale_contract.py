"""Contract checks for per-host user-controlled text scaling."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
STORE_H = (ROOT / "UI" / "TBWebsitePreferencesStore.h").read_text(encoding="utf-8")
STORE_M = (ROOT / "UI" / "TBWebsitePreferencesStore.m").read_text(encoding="utf-8")


class WebsiteTextScaleContractTests(unittest.TestCase):
    def test_text_size_is_explicitly_user_selected(self):
        self.assertIn('"Page text size"', CONTROLLER)
        self.assertIn("showTextSizeOptionsTapped", CONTROLLER)
        self.assertIn("setCurrentSiteTextScalePercentage:percentage", CONTROLLER)

    def test_scale_is_applied_only_when_a_non_default_site_preference_exists(self):
        method = CONTROLLER.split("- (void)applySavedTextScaleToWebView:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("textScalePercentageForHost:host", method)
        self.assertIn("if (percentage == 100) return", method)
        self.assertIn("-webkit-text-size-adjust", method)
        self.assertIn("applySavedTextScaleToWebView:webView", CONTROLLER)

    def test_store_allows_only_bounded_explicit_percentages(self):
        self.assertIn("textScalePercentageForHost:", STORE_H)
        self.assertIn("setTextScalePercentage:", STORE_H)
        for value in ("85", "100", "115", "130", "150"):
            self.assertIn(value, STORE_M)

    def test_text_scale_is_host_scoped_and_uses_a_separate_persistent_key(self):
        self.assertIn('@"TBWebsiteTextScale.v1"', STORE_M)
        self.assertIn("[self normalizedHost:host]", STORE_M)
        self.assertIn("TBWebsitePreferencesMaximumHosts", STORE_M)


if __name__ == "__main__":
    unittest.main()
