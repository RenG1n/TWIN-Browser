"""Regression contract for Private Browsing history isolation."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class PrivateBrowsingHistoryContractTests(unittest.TestCase):
    def test_restoring_private_page_does_not_add_it_to_normal_history(self):
        self.assertIn("@property (nonatomic, strong) WKNavigation *historySuppressedNavigation;", CONTROLLER)
        transition = CONTROLLER.split("- (void)applyPrivateBrowsingMode:(BOOL)enabled {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.privateTabStore = nil", transition)
        self.assertIn("self.normalTabStore.activeTabIdentifier", transition)
        self.assertIn("WKNavigation *restorationNavigation = [self.webView loadRequest:", transition)
        self.assertIn("self.historySuppressedNavigation = restorationNavigation;", transition)

        finish = CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didFinishNavigation:", 1
        )[1].split("\n- (", 1)[0]
        self.assertIn("navigation == self.historySuppressedNavigation", finish)
        self.assertIn("!isPrivateSessionRestoration", finish)
        self.assertIn("[self.historyStore recordTitle:pageTitle URL:webView.URL]", finish)

    def test_user_navigation_cancels_the_one_shot_history_suppression(self):
        for selector in (
            "- (void)loadAddressOrSearch:",
            "- (void)backTapped",
            "- (void)forwardTapped",
            "- (void)reloadTapped",
        ):
            method = CONTROLLER.split(selector, 1)[1].split("\\n- (", 1)[0]
            self.assertIn("self.historySuppressedNavigation = nil", method)

        start = CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:", 1
        )[1].split("\\n- (", 1)[0]
        self.assertIn("navigation != self.historySuppressedNavigation", start)

    def test_failed_private_page_restoration_clears_suppression(self):
        for selector in (
            "- (void)webView:(WKWebView *)webView didFailNavigation:",
            "- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:",
        ):
            method = CONTROLLER.split(selector, 1)[1].split("\n- (", 1)[0]
            self.assertIn("navigation == self.historySuppressedNavigation", method)
            self.assertIn("self.historySuppressedNavigation = nil", method)


if __name__ == "__main__":
    unittest.main()
