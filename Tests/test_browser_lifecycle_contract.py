"""Contract checks for background-aware WKWebView lifecycle handling."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class BrowserLifecycleContractTests(unittest.TestCase):
    def test_application_lifecycle_notifications_are_registered(self):
        self.assertIn("UIApplicationDidEnterBackgroundNotification", CONTROLLER)
        self.assertIn("UIApplicationDidBecomeActiveNotification", CONTROLLER)
        self.assertIn("[[NSNotificationCenter defaultCenter] removeObserver:self]", CONTROLLER)

    def test_recovery_is_deferred_while_app_is_inactive(self):
        process_handler = CONTROLLER.split(
            "- (void)webViewWebContentProcessDidTerminate:", 1
        )[1].split("\n- (void)webView:", 1)[0]
        self.assertIn("UIApplicationState state", process_handler)
        self.assertIn("state != UIApplicationStateActive", process_handler)
        self.assertIn("self.pendingWebContentRecovery = YES", process_handler)
        self.assertNotIn("[webView reload]", process_handler)

    def test_recovery_runs_when_app_becomes_active(self):
        active_handler = CONTROLLER.split(
            "- (void)applicationDidBecomeActive:", 1
        )[1].split("\n- (void)", 1)[0]
        self.assertIn("self.pendingWebContentRecovery", active_handler)
        self.assertIn("self.pendingWebContentRecovery = NO", active_handler)
        self.assertIn("[self attemptWebContentRecoveryForWebView:self.webView]", active_handler)

    def test_automatic_recovery_is_limited_to_one_attempt_per_url(self):
        recovery = CONTROLLER.split(
            "- (void)attemptWebContentRecoveryForWebView:", 1
        )[1].split("\n- (void)", 1)[0]
        self.assertIn("[self.recoveryAttemptedURL isEqual:failedURL]", recovery)
        self.assertIn("self.recoveryAttemptedURL = failedURL", recovery)
        self.assertIn("[webView reload]", recovery)

    def test_manual_navigation_clears_pending_recovery(self):
        self.assertIn("self.pendingWebContentRecovery = NO;\n    self.recoveryAttemptedURL = nil;", CONTROLLER)
        self.assertIn("self.pendingWebContentRecovery = NO;\n    [self.compatibilityManager prepareWebView", CONTROLLER)


if __name__ == "__main__":
    unittest.main()
