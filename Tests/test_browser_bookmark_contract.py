"""Contract checks for the local bookmark store and browser menu."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
STORE = (ROOT / "UI" / "TBBookmarkStore.m").read_text(encoding="utf-8")
PROJECT = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")


class BrowserBookmarkContractTests(unittest.TestCase):
    def test_browser_menu_exposes_add_open_remove_and_privacy_actions(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)bookmarkCurrentPage", 1
        )[0]
        self.assertIn("Bookmark this page", menu)
        self.assertIn("Show bookmarks", menu)
        self.assertIn("Clear website data", menu)

    def test_bookmarks_can_be_opened_and_removed_from_native_menus(self):
        self.assertIn("- (void)showBookmarksTapped", CONTROLLER)
        self.assertIn("[weakSelf loadAddressOrSearch:url]", CONTROLLER)
        self.assertIn("- (void)showRemoveBookmarkMenuTapped", CONTROLLER)
        self.assertIn("removeBookmarkAtIndex:index", CONTROLLER)

    def test_store_limits_entries_and_rejects_unsafe_urls(self):
        self.assertIn("TBBookmarkMaximumCount = 30", STORE)
        self.assertIn("TBBookmarkMaximumURLLength = 4096", STORE)
        self.assertIn('isEqualToString:@"http"', STORE)
        self.assertIn('isEqualToString:@"https"', STORE)
        self.assertIn("components.user.length > 0", STORE)
        self.assertIn("components.password.length > 0", STORE)
        self.assertIn("components.percentEncodedFragment", STORE)
        self.assertIn("fragmentDelimiter", STORE)
        self.assertIn("fragmentComponents.queryItems", STORE)
        self.assertIn("fragmentComponents.queryItems", STORE)
        self.assertIn("@\"access_token\"", STORE)

    def test_bookmark_store_is_in_the_application_compile_phase(self):
        source_phase = PROJECT.split("isa = PBXSourcesBuildPhase", 1)[1].split(
            "runOnlyForDeploymentPostprocessing", 1
        )[0]
        self.assertIn("A00000000000000201", source_phase)
        self.assertIn(
            "A00000000000000201 = { isa = PBXBuildFile; fileRef = A00000000000000212; };",
            PROJECT,
        )

    def test_bookmarks_are_local_user_defaults_data(self):
        self.assertIn('@"TBBookmarks.v1"', STORE)
        self.assertIn("NSUserDefaults *userDefaults", STORE)
        self.assertIn("setObject:updated forKey:TBBookmarkDefaultsKey", STORE)


if __name__ == "__main__":
    unittest.main()
