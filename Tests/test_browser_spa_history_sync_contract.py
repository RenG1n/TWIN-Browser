"""Contract checks for SPA route synchronization in the lightweight tab store."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
STORE = (ROOT / "UI" / "TBBrowserTabStore.m").read_text(encoding="utf-8")
HEADER = (ROOT / "UI" / "TBBrowserTabStore.h").read_text(encoding="utf-8")


class SPANavigationHistoryContractTests(unittest.TestCase):
    def test_each_webview_installs_a_document_start_main_frame_bridge(self):
        self.assertIn('addScriptMessageHandler:messageHandler name:@"twinNavigation"', CONTROLLER)
        self.assertIn("WKUserScriptInjectionTimeAtDocumentStart", CONTROLLER)
        self.assertIn("forMainFrameOnly:YES", CONTROLLER)
        self.assertIn("configuration.userContentController = contentController", CONTROLLER)

    def test_bridge_tracks_push_replace_popstate_and_hash_routes(self):
        self.assertIn("h.pushState=function()", CONTROLLER)
        self.assertIn("h.replaceState=function()", CONTROLLER)
        self.assertIn("addEventListener('popstate'", CONTROLLER)
        self.assertIn("addEventListener('hashchange'", CONTROLLER)
        self.assertIn("notify('push')", CONTROLLER)
        self.assertIn("notify('replace')", CONTROLLER)
        self.assertIn("notify('traverse')", CONTROLLER)

    def test_message_receiver_accepts_only_the_active_main_frame_and_real_web_url(self):
        implementation = CONTROLLER.split("@implementation TBBrowserViewController", 1)[1]
        receiver = implementation.split(
            "- (void)userContentController:(WKUserContentController *)userContentController",
            1,
        )[1].split("\n- (", 1)[0]
        self.assertIn("message.webView != self.webView", receiver)
        self.assertIn("message.frameInfo.isMainFrame", receiver)
        self.assertIn("isSupportedWebNavigationURL:url", receiver)
        self.assertIn("url.absoluteString.length > 4096", receiver)
        self.assertIn("recordNavigationURL:url", receiver)

    def test_replace_and_traverse_keep_a_per_tab_url_history_cursor(self):
        self.assertIn("- (BOOL)replaceCurrentNavigationURL:(NSURL *)url", HEADER)
        self.assertIn("- (BOOL)moveHistoryIndexToURL:(NSURL *)url", HEADER)
        self.assertIn("saveHistoryURLs:history index:historyIndex tabIndex:tabIndex", STORE)
        self.assertIn("moveHistoryIndexToURL:url", CONTROLLER)

    def test_sensitive_routes_are_protected_by_the_existing_store_policy(self):
        self.assertIn("self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url]", STORE)
        self.assertIn("TBBrowserUnrestorableHistoryMarker", STORE)
        self.assertIn("if (!self.userDefaults) return;", STORE)
        self.assertIn("replaceCurrentNavigationURL:url", CONTROLLER)


if __name__ == "__main__":
    unittest.main()
