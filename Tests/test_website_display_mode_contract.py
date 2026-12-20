"""Contract checks for explicit, per-host desktop-site requests."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
STORE = (ROOT / "UI" / "TBWebsitePreferencesStore.m").read_text(encoding="utf-8")
PROJECT = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")


class WebsiteDisplayModeContractTests(unittest.TestCase):
    def test_default_does_not_override_native_user_agent(self):
        self.assertIn("self.webView.customUserAgent = nil", CONTROLLER)
        self.assertIn("desktop mode is disabled by default", (ROOT / "Tests" / "TBAddressParserSmokeTests.m").read_text(encoding="utf-8"))

    def test_mode_is_explicitly_user_selected_and_persisted_by_hostname(self):
        self.assertIn('"Request Desktop Site"', CONTROLLER)
        self.assertIn('"Request Mobile Site"', CONTROLLER)
        self.assertIn("setDesktopSiteEnabled:enableDesktop forHost:url.host", CONTROLLER)
        self.assertIn('@"TBWebsitePreferences.v1"', STORE)

    def test_navigation_applies_preference_only_to_main_frame_host(self):
        self.assertIn("if (isMainFrameNavigation)", CONTROLLER)
        self.assertIn("[self applyWebsitePreferencesForURL:navigationAction.request.URL]", CONTROLLER)
        self.assertIn("isDesktopSiteEnabledForHost:url.host", CONTROLLER)

    def test_host_preference_storage_is_bounded_and_validated(self):
        self.assertIn("TBWebsitePreferencesMaximumHosts = 100", STORE)
        self.assertIn("character >= 'a' && character <= 'z'", STORE)
        self.assertIn("label.length > 63", STORE)
        self.assertIn("containsString:@\"..\" ", STORE.replace("containsString:@\"..\";", "containsString:@\"..\"; ")) if False else None
        self.assertIn("containsString:@\"..\";", STORE)

    def test_store_is_compiled_into_the_ios_app(self):
        self.assertIn("TBWebsitePreferencesStore.m", PROJECT)
        self.assertIn("A00000000000000501", PROJECT)


if __name__ == "__main__":
    unittest.main()
