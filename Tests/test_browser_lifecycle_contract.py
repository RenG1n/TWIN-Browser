"""Contract checks for background-aware WKWebView lifecycle handling."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class BrowserLifecycleContractTests(unittest.TestCase):
    def test_memory_warning_invalidates_diagnostics_and_pauses_auto_recovery(self):
        memory_handler = CONTROLLER.split("- (void)didReceiveMemoryWarning", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.memoryWarningSinceLastNavigation = YES", memory_handler)
        self.assertIn("self.pendingWebContentRecovery = NO", memory_handler)
        self.assertIn("self.diagnosticsGeneration += 1", memory_handler)
        self.assertIn("self.diagnosticsInProgress = NO", memory_handler)

        process_handler = CONTROLLER.split(
            "- (void)webViewWebContentProcessDidTerminate:", 1
        )[1].split("\n- (void)webView:", 1)[0]
        self.assertIn("if (self.memoryWarningSinceLastNavigation)", process_handler)
        self.assertIn("Automatic recovery is paused", process_handler)

    def test_memory_warning_stops_active_navigation_without_auto_reload(self):
        memory_handler = CONTROLLER.split("- (void)didReceiveMemoryWarning", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("[self.webView stopLoading]", memory_handler)
        self.assertIn("self.progressView.hidden = YES", memory_handler)
        self.assertIn("self.memoryWarningSinceLastNavigation = YES", memory_handler)
        self.assertNotIn("[self.webView reload]", memory_handler)

    def test_terminated_old_webview_callback_is_ignored(self):
        process_handler = CONTROLLER.split(
            "- (void)webViewWebContentProcessDidTerminate:", 1
        )[1].split("\n- (void)webView:", 1)[0]
        self.assertIn("if (webView != self.webView) return", process_handler)


    def test_replaced_webview_navigation_callbacks_cannot_mutate_active_session(self):
        signatures = [
            "- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:",
            "- (void)webView:(WKWebView *)webView didFinishNavigation:",
            "- (void)webView:(WKWebView *)webView didFailNavigation:",
            "- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:",
        ]
        for signature in signatures:
            method = CONTROLLER.split(signature, 1)[1].split("\\n- (void)", 1)[0]
            self.assertIn("if (webView != self.webView) return;", method)

        action = CONTROLLER.split("decidePolicyForNavigationAction:", 1)[1].split(
            "decidePolicyForNavigationResponse:", 1
        )[0]
        self.assertIn("if (webView != self.webView)", action)
        self.assertIn("decisionHandler(WKNavigationActionPolicyCancel)", action)

    def test_manual_reload_clears_the_memory_warning_recovery_guard(self):
        reload_handler = CONTROLLER.split("- (void)reloadTapped", 1)[1].split(
            "\n- (void)updateNavigationButtons", 1
        )[0]
        self.assertIn("self.memoryWarningSinceLastNavigation = NO", reload_handler)
        self.assertLess(
            reload_handler.index("self.memoryWarningSinceLastNavigation = NO"),
            reload_handler.index("[self.webView reload]"),
        )

    def test_memory_warning_guard_also_protects_recovery_helper(self):
        recovery = CONTROLLER.split(
            "- (void)attemptWebContentRecoveryForWebView:", 1
        )[1].split("\n- (void)webViewWebContentProcessDidTerminate:", 1)[0]
        self.assertIn("if (self.memoryWarningSinceLastNavigation)", recovery)
        self.assertIn("return;", recovery)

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


    def test_keyboard_notifications_move_the_toolbar_above_a_docked_keyboard(self):
        self.assertIn("UIKeyboardWillChangeFrameNotification", CONTROLLER)
        self.assertIn("self.toolbarBottomConstraint = [toolbar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]", CONTROLLER)
        handler = CONTROLLER.split("- (void)keyboardFrameWillChange:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("UIKeyboardFrameEndUserInfoKey", handler)
        self.assertIn("convertRect:", handler)
        self.assertIn("CGRectIntersection", handler)
        self.assertIn("CGRectGetWidth(intersection) >= CGRectGetWidth(self.view.bounds) * 0.8", handler)
        self.assertIn("self.toolbarBottomConstraint.constant = bottomOffset", handler)
        self.assertIn("[self.view layoutIfNeeded]", handler)

    def test_floating_keyboard_does_not_push_the_browser_toolbar(self):
        handler = CONTROLLER.split("- (void)keyboardFrameWillChange:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("BOOL keyboardIsDocked", handler)
        self.assertIn("CGFloat bottomOffset = 0.0", handler)
        self.assertIn("if (keyboardIsDocked)", handler)

    def test_manual_navigation_clears_pending_recovery(self):
        self.assertIn("self.pendingWebContentRecovery = NO;\n    self.recoveryAttemptedURL = nil;", CONTROLLER)
        self.assertIn("self.pendingWebContentRecovery = NO;\n    self.memoryWarningSinceLastNavigation = NO;", CONTROLLER)
        self.assertIn("[self applyWebsitePreferencesForURL:url]", CONTROLLER)
        self.assertIn("[self.compatibilityManager prepareWebView:self.webView forURL:url]", CONTROLLER)


if __name__ == "__main__":
    unittest.main()
