"""Contract checks for explicit website-data clearing and navigation privacy."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
ADDRESS_PARSER = (ROOT / "UI" / "TBAddressParser.m").read_text(encoding="utf-8")


class BrowserPrivacyContractTests(unittest.TestCase):
    def test_privacy_menu_requires_explicit_confirmation(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)confirmClearWebsiteDataTapped", 1
        )[0]
        confirmation = CONTROLLER.split("- (void)confirmClearWebsiteDataTapped", 1)[1].split(
            "- (void)clearAllWebsiteData", 1
        )[0]
        self.assertIn("Clear website data", menu)
        self.assertIn("UIAlertActionStyleDestructive", menu)
        self.assertIn("Clear all website data?", confirmation)
        self.assertIn("You may be signed out", confirmation)
        self.assertIn("Your Google/Yandex search preference is kept", confirmation)
        self.assertIn("Safari data is not affected", confirmation)

    def test_clear_uses_all_webkit_data_types_and_a_full_date_range(self):
        clear_method = CONTROLLER.split("- (void)clearAllWebsiteData", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.webView.configuration.websiteDataStore", clear_method)
        self.assertIn("[WKWebsiteDataStore allWebsiteDataTypes]", clear_method)
        self.assertIn("removeDataOfTypes:dataTypes", clear_method)
        self.assertIn("[NSDate distantPast]", clear_method)

    def test_clear_invalidates_stale_compatibility_report(self):
        clear_method = CONTROLLER.split("- (void)clearAllWebsiteData", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.diagnosticsGeneration += 1", clear_method)
        self.assertIn("self.diagnosticsInProgress = NO", clear_method)
        self.assertIn("self.diagnosticsButton.enabled = YES", clear_method)
        self.assertIn("dispatch_get_main_queue()", clear_method)

    def test_clear_does_not_reset_search_engine_preference(self):
        clear_method = CONTROLLER.split("- (void)clearAllWebsiteData", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertNotIn("NSUserDefaults", clear_method)
        self.assertNotIn("TBSearchEngine", clear_method)

    def test_website_navigation_rejects_embedded_credentials(self):
        helper = ADDRESS_PARSER.split("- (BOOL)isSupportedWebNavigationURL:", 1)[1].split(
            "\n- (NSURL *)", 1
        )[0]
        self.assertIn("url.user.length == 0", helper)
        self.assertIn("url.password.length == 0", helper)
        self.assertIn("isEqualToString:@\"http\"", helper)
        self.assertIn("isEqualToString:@\"https\"", helper)


    def test_private_page_is_shielded_when_app_resigns_active(self):
        self.assertIn("UIApplicationWillResignActiveNotification", CONTROLLER)
        method = CONTROLLER.split("- (void)applicationWillResignActive:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.privateBrowsingEnabled", method)
        self.assertIn("self.view.window", method)
        self.assertIn("self.privateShieldView", method)
        self.assertIn("accessibilityViewIsModal = YES", method)
        self.assertIn("[window addSubview:shield]", method)

        active = CONTROLLER.split("- (void)applicationDidBecomeActive:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("[self.privateShieldView removeFromSuperview]", active)
        self.assertIn("self.privateShieldView = nil", active)

    def test_private_mode_uses_ephemeral_webkit_storage(self):
        self.assertIn('"Start Private Browsing…"', CONTROLLER)
        self.assertIn('"End Private Browsing…"', CONTROLLER)
        self.assertIn("[WKWebsiteDataStore nonPersistentDataStore]", CONTROLLER)
        self.assertIn("[WKWebsiteDataStore defaultDataStore]", CONTROLLER)
        self.assertIn("self.privateWebsiteDataStore = [WKWebsiteDataStore nonPersistentDataStore]", CONTROLLER)
        self.assertIn("configuration.websiteDataStore = self.privateWebsiteDataStore", CONTROLLER)
        self.assertIn("configuration.websiteDataStore = [WKWebsiteDataStore defaultDataStore]", CONTROLLER)
        self.assertIn("if (!self.privateWebsiteDataStore)", CONTROLLER)
        self.assertIn("if (!enabled) self.privateWebsiteDataStore = nil", CONTROLLER)
        self.assertIn("- (void)applyPrivateBrowsingMode:(BOOL)enabled", CONTROLLER)

    def test_private_mode_guards_history_and_bookmark_actions_at_execution(self):
        for selector in (
            "- (void)showBookmarksTapped",
            "- (void)showHistoryTapped",
            "- (void)showRemoveBookmarkMenuTapped",
            "- (void)confirmClearHistoryTapped",
        ):
            method = CONTROLLER.split(selector, 1)[1].split("\n- (", 1)[0]
            self.assertIn("self.privateBrowsingEnabled", method)

        remove_method = CONTROLLER.split("- (void)showRemoveBookmarkMenuTapped", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("weakSelf.privateBrowsingEnabled", remove_method)
        clear_method = CONTROLLER.split("- (void)confirmClearHistoryTapped", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("weakSelf.privateBrowsingEnabled", clear_method)

    def test_private_mode_does_not_record_history_or_add_bookmarks(self):
        finish = CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didFinishNavigation:", 1
        )[1].split("\n- (", 1)[0]
        self.assertIn("!self.privateBrowsingEnabled && !isTabRestoration && !isLiveHistoryTraversal", finish)
        bookmark = CONTROLLER.split("- (void)bookmarkCurrentPage {", 1)[1].split(
            "\n- (", 1
        )[0]
        self.assertIn("if (self.privateBrowsingEnabled)", bookmark)
        self.assertIn("Bookmarks are disabled in Private Browsing.", bookmark)

    def test_private_menu_hides_persistent_bookmark_and_history_actions(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)applyWebsitePreferencesForURL:", 1
        )[0]
        self.assertIn("if (!self.privateBrowsingEnabled)", menu)
        private_actions = menu.split("if (!self.privateBrowsingEnabled) {")[-1].split(
            "\n    }", 1
        )[0]
        for action in (
            "Bookmark this page",
            "Show bookmarks",
            "Show history",
            "Clear browsing history…",
        ):
            self.assertIn(action, private_actions)
        self.assertIn("if (currentHost.length > 0)", menu)

    def test_private_mode_clearing_describes_the_temporary_session(self):
        confirmation = CONTROLLER.split("- (void)confirmClearWebsiteDataTapped", 1)[1].split(
            "\n- (void)clearAllWebsiteData", 1
        )[0]
        self.assertIn("current Private Browsing session", confirmation)
        self.assertIn("Normal browsing data", confirmation)
        self.assertIn("Safari data are not changed", confirmation)

    def test_switching_private_mode_discards_the_old_webview_and_observer(self):
        method = CONTROLLER.split("- (void)applyPrivateBrowsingMode:(BOOL)enabled {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("[self replaceActiveWebView]", method)

        replacement = CONTROLLER.split("- (void)replaceActiveWebView {", 1)[1].split(
            "\n- (", 1
        )[0]
        self.assertIn("[oldWebView stopLoading]", replacement)
        self.assertIn("oldWebView.navigationDelegate = nil", replacement)
        self.assertIn("oldWebView.UIDelegate = nil", replacement)
        self.assertIn("deactivateConstraints", replacement)
        self.assertIn('removeObserver:self forKeyPath:@"estimatedProgress"', replacement)
        self.assertIn("[oldWebView removeFromSuperview]", replacement)
        self.assertIn("[self installWebView:self.webView]", replacement)

    def test_site_and_global_clear_target_the_active_webkit_session(self):
        for selector in ("- (void)clearWebsiteDataForHost:", "- (void)clearAllWebsiteData"):
            method = CONTROLLER.split(selector, 1)[1].split("\n- (", 1)[0]
            self.assertIn("self.webView.configuration.websiteDataStore", method)
            self.assertNotIn("[WKWebsiteDataStore defaultDataStore]", method)

if __name__ == "__main__":
    unittest.main()
