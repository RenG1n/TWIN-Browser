"""Contract checks for clearing only the active site's stored WebKit data."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class CurrentSiteDataClearContractTests(unittest.TestCase):
    def test_menu_offers_site_specific_clear_separately_from_global_clear(self):
        self.assertIn('"Clear data for this website…"', CONTROLLER)
        self.assertIn('"Clear website data…"', CONTROLLER)
        self.assertIn("[weakSelf confirmClearCurrentWebsiteDataTapped]", CONTROLLER)
        self.assertIn("[weakSelf confirmClearWebsiteDataTapped]", CONTROLLER)

    def test_site_specific_clear_requires_confirmation(self):
        method = CONTROLLER.split("- (void)confirmClearCurrentWebsiteDataTapped {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn('UIAlertActionStyleCancel', method)
        self.assertIn('"Clear site data"', method)
        self.assertIn("[weakSelf clearWebsiteDataForHost:host]", method)

    def test_only_matching_website_records_are_removed(self):
        method = CONTROLLER.split("- (void)clearWebsiteDataForHost:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("fetchDataRecordsOfTypes:dataTypes", method)
        self.assertIn("record.displayName.lowercaseString", method)
        self.assertIn("[normalizedHost isEqualToString:recordName]", method)
        self.assertIn("[normalizedHost hasSuffix:domainSuffix]", method)
        self.assertIn("removeDataOfTypes:dataTypes forDataRecords:matchingRecords", method)
        self.assertNotIn("modifiedSince:", method)

    def test_site_clear_does_not_change_local_preferences_or_safari(self):
        method = CONTROLLER.split("- (void)clearWebsiteDataForHost:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertNotIn("NSUserDefaults", method)
        self.assertNotIn("bookmarkStore", method)
        self.assertNotIn("historyStore", method)


if __name__ == "__main__":
    unittest.main()
