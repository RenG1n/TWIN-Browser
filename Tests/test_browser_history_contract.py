import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
STORE = (ROOT / "UI" / "TBHistoryStore.m").read_text(encoding="utf-8")


class BrowserHistoryContractTests(unittest.TestCase):
    def test_only_successfully_finished_navigation_is_recorded(self):
        finish = CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didFinishNavigation:",
            1,
        )[1].split("\n- (", 1)[0]
        self.assertIn("[self.historyStore recordTitle:pageTitle URL:webView.URL]", finish)
        self.assertNotIn("recordTitle:", CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didFailNavigation:",
            1,
        )[1].split("\n- (", 1)[0])

    def test_history_menu_exposes_view_and_separate_clear_actions(self):
        self.assertIn('"Show history"', CONTROLLER)
        self.assertIn('"Clear browsing history…"', CONTROLLER)
        self.assertIn("[weakSelf showHistoryTapped]", CONTROLLER)
        self.assertIn("[weakSelf confirmClearHistoryTapped]", CONTROLLER)

    def test_clear_history_is_confirmation_gated_and_does_not_clear_site_data(self):
        method = CONTROLLER.split("- (void)confirmClearHistoryTapped {", 1)[1].split(
            "\n- (", 1
        )[0]
        self.assertIn('UIAlertActionStyleCancel', method)
        self.assertIn('"Clear history"', method)
        self.assertIn("[weakSelf.historyStore clearHistory]", method)
        self.assertNotIn("WKWebsiteDataStore", method)
        self.assertNotIn("bookmarkStore", method)

    def test_store_rejects_non_web_and_credential_bearing_urls(self):
        self.assertIn('isEqualToString:@"http"', STORE)
        self.assertIn('isEqualToString:@"https"', STORE)
        self.assertIn("components.user.length > 0", STORE)
        self.assertIn("components.password.length > 0", STORE)

    def test_store_does_not_persist_sensitive_query_parameters(self):
        self.assertIn('@"access_token"', STORE)
        self.assertIn('@"refresh_token"', STORE)
        self.assertIn('@"code"', STORE)
        self.assertIn("components.queryItems", STORE)
        self.assertIn("[sensitiveQueryNames containsObject:name]", STORE)
        self.assertIn("components.percentEncodedFragment", STORE)
        self.assertIn("fragmentDelimiter", STORE)
        self.assertIn("fragmentComponents.queryItems", STORE)
        self.assertIn("fragmentComponents.queryItems", STORE)

    def test_store_is_bounded_and_deduplicates_urls(self):
        self.assertIn("TBHistoryMaximumCount = 100", STORE)
        self.assertIn("indexesOfObjectsPassingTest", STORE)
        self.assertIn("removeObjectsInRange", STORE)

    def test_history_is_local_to_app_preferences(self):
        self.assertIn('@"TBHistory.v1"', STORE)
        self.assertIn("[self.userDefaults setObject:entries", STORE)


if __name__ == "__main__":
    unittest.main()
