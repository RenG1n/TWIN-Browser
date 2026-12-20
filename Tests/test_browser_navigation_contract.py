"""Contract checks for safe external and new-window navigation."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class BrowserNavigationContractTests(unittest.TestCase):
    def test_external_app_schemes_require_a_direct_user_click(self):
        start = CONTROLLER.index("decidePolicyForNavigationAction:")
        start = CONTROLLER.rfind("- (void)webView:", 0, start)
        end = CONTROLLER.index("#pragma mark - WKUIDelegate", start)
        method = CONTROLLER[start:end]
        self.assertIn('@[@"mailto", @"tel", @"sms"]', method)
        self.assertIn("navigationAction.navigationType != WKNavigationTypeLinkActivated", method)
        self.assertIn("WKNavigationActionPolicyCancel", method)
        self.assertIn("openURL:externalURL", method)

    def test_other_custom_schemes_are_blocked_inside_the_browser(self):
        start = CONTROLLER.index("decidePolicyForNavigationAction:")
        start = CONTROLLER.rfind("- (void)webView:", 0, start)
        end = CONTROLLER.index("#pragma mark - WKUIDelegate", start)
        method = CONTROLLER[start:end]
        self.assertIn("isSupportedWebNavigationURL:navigationAction.request.URL", method)
        self.assertIn("if (!isSupportedWebScheme)", method)

    def test_new_window_requests_reuse_the_single_webview(self):
        start = CONTROLLER.index("createWebViewWithConfiguration:")
        start = CONTROLLER.rfind("- (WKWebView *)webView:", 0, start)
        end = CONTROLLER.index("\n- (void)webView:", start + 10)
        method = CONTROLLER[start:end]
        self.assertIn("if (!navigationAction.targetFrame)", method)
        self.assertIn("[webView loadRequest:navigationAction.request]", method)
        self.assertIn("return nil", method)

    def test_external_handoff_failure_is_reported_without_crashing(self):
        start = CONTROLLER.index("decidePolicyForNavigationAction:")
        start = CONTROLLER.rfind("- (void)webView:", 0, start)
        end = CONTROLLER.index("#pragma mark - WKUIDelegate", start)
        method = CONTROLLER[start:end]
        self.assertIn("__weak typeof(self) weakSelf", method)
        self.assertIn("if (success || !weakSelf) return", method)
        self.assertIn("No app can open this link.", method)


if __name__ == "__main__":
    unittest.main()
