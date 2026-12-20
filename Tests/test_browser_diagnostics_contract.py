"""Contract checks for opt-in WebKit capability diagnostics."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class BrowserDiagnosticsContractTests(unittest.TestCase):
    def test_normal_navigation_does_not_execute_capability_javascript(self):
        finish = CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didFinishNavigation:", 1
        )[1].split("- (NSString *)diagnosticTextForReport:", 1)[0]
        self.assertNotIn("diagnoseWebView", finish)
        self.assertIn("intentionally opt-in", finish)

    def test_each_explicit_diagnostics_request_takes_a_fresh_runtime_snapshot(self):
        action = CONTROLLER.split("- (void)showDiagnosticsTapped", 1)[1].split(
            "- (void)presentDiagnosticsForURL:", 1
        )[0]
        self.assertIn("diagnoseWebView:self.webView completion:", action)
        self.assertNotIn("reportMatchesPage", action)
        self.assertNotIn("latestCapabilityReport", CONTROLLER)
        self.assertNotIn("latestDiagnosticsURL", CONTROLLER)
        self.assertIn("[weakSelf presentDiagnosticsForURL:pageURL report:capabilities]", action)

    def test_diagnostics_are_started_only_from_explicit_button_action(self):
        action = CONTROLLER.split("- (void)showDiagnosticsTapped", 1)[1].split(
            "- (void)presentDiagnosticsForURL:", 1
        )[0]
        self.assertIn("diagnoseWebView:self.webView", action)
        self.assertIn("self.diagnosticsInProgress", action)
        self.assertIn("self.diagnosticsButton.enabled = NO", action)
        self.assertIn("self.webView.loading", action)

    def test_stale_diagnostic_callbacks_are_discarded(self):
        action = CONTROLLER.split("- (void)showDiagnosticsTapped", 1)[1].split(
            "- (void)presentDiagnosticsForURL:", 1
        )[0]
        self.assertIn("NSUInteger generation = self.diagnosticsGeneration", action)
        self.assertIn("weakSelf.diagnosticsGeneration != generation", action)
        self.assertIn("[weakSelf.webView.URL isEqual:pageURL]", action)

    def test_report_contains_site_metadata_and_local_capabilities(self):
        report = CONTROLLER.split("- (void)presentDiagnosticsForURL:", 1)[1].split(
            "- (void)webView:(WKWebView *)webView didFailNavigation:", 1
        )[0]
        self.assertIn("profile.siteName", report)
        self.assertIn("pageURL.host", report)
        self.assertIn("Engine: WKWebView / system WebKit", report)
        self.assertIn("Video / streaming signals", report)
        self.assertIn("MP4 H.264 baseline", report)
        self.assertIn("MSE VP9 in WebM", report)
        self.assertIn("These are browser capability declarations only", report)

    def test_empty_codec_declaration_is_not_reported_as_missing_result(self):
        helper = CONTROLLER.split("- (NSString *)diagnosticTextForReport:", 1)[1].split(
            "\n- (void)showPrivacyOptionsTapped", 1
        )[0]
        self.assertIn('return text.length > 0 ? text : @"Not declared";', helper)

    def test_report_contains_site_aware_potential_limitation_analysis(self):
        manager_header = (ROOT / "Compatibility" / "TBCompatibilityManager.h").read_text(encoding="utf-8")
        manager = (ROOT / "Compatibility" / "TBCompatibilityManager.m").read_text(encoding="utf-8")
        analyzer = (ROOT / "Compatibility" / "TBCompatibilitySignalAnalyzer.m").read_text(encoding="utf-8")
        project = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
        smoke_script = (ROOT / "scripts" / "test_address_parser.sh").read_text(encoding="utf-8")
        self.assertIn("potentialLimitationsForReport", manager_header)
        self.assertIn("TBCompatibilitySignalAnalyzer", manager)
        self.assertIn("TBSiteKindYouTube", analyzer)
        self.assertIn("TBSiteKindTwitch", analyzer)
        self.assertIn("TBCompatibilitySignalAnalyzer.m", project)
        self.assertIn("Compatibility/TBCompatibilitySignalAnalyzer.m", smoke_script)
        self.assertIn('@"fetch"', analyzer)
        self.assertIn('@"promise"', analyzer)
        self.assertIn('@"urlSearchParams"', analyzer)
        self.assertIn('@"hls"', analyzer)
        self.assertIn('@"mp4"', analyzer)
        self.assertIn('@"mseH264"', analyzer)
        self.assertIn("No obvious blocker was found by this limited API check", analyzer)

    def test_runtime_video_probe_is_read_only_and_never_reads_media_urls(self):
        manager = (ROOT / "Compatibility" / "TBCompatibilityManager.m").read_text(encoding="utf-8")
        script = manager.split("NSString *script =", 1)[1].split("[webView evaluateJavaScript:", 1)[0]
        for field in (
            "document.getElementsByTagName('video')",
            "candidateVideo.readyState",
            "selectedVideo.networkState",
            "candidateVideo.videoWidth",
            "candidateVideo.videoHeight",
            "candidateVideo.currentTime",
            "candidateVideo.paused",
            "candidateVideo.ended",
            "selectedVideo.error.code",
            "selectedVideo.muted",
            "selectedVideo.autoplay",
            "runtimeVideoScope",
        ):
            self.assertIn(field, script)
        for forbidden in ("currentSrc", "document.cookie", "getAttribute('src')", "textContent", "innerText"):
            self.assertNotIn(forbidden, script)
        self.assertNotIn("selectedVideo.play(", script)
        self.assertNotIn("selectedVideo.pause(", script)
        self.assertNotIn("selectedVideo.load(", script)

    def test_runtime_video_state_is_reported_with_its_visibility_limitations(self):
        report = CONTROLLER.split("- (void)presentDiagnosticsForURL:", 1)[1].split(
            "- (void)webView:(WKWebView *)webView didFailNavigation:", 1
        )[0]
        self.assertIn("Runtime video snapshot (main document only)", report)
        self.assertIn("runtimeVideoReadyState", report)
        self.assertIn("runtimeVideoNetworkState", report)
        self.assertIn("runtimeVideoError", report)
        self.assertIn("Players inside iframes or shadow roots may not be visible", report)
        analyzer = (ROOT / "Compatibility" / "TBCompatibilitySignalAnalyzer.m").read_text(encoding="utf-8")
        manager = (ROOT / "Compatibility" / "TBCompatibilityManager.m").read_text(encoding="utf-8")
        self.assertIn("runtimeVideoCount", analyzer)
        self.assertIn("runtimeVideoError", analyzer)
        self.assertIn("current playback attempt", analyzer)
        self.assertIn("MEDIA_ERR_DECODE", manager)
        self.assertIn("top-level document", analyzer)

    def test_potential_limitations_are_shown_as_signals_not_a_verdict(self):
        report = CONTROLLER.split("- (void)presentDiagnosticsForURL:", 1)[1].split(
            "- (void)webView:(WKWebView *)webView didFailNavigation:", 1
        )[0]
        self.assertIn("Potential compatibility limitations (API signals only)", report)
        self.assertIn("potentialLimitationsForReport:report profile:profile", report)


if __name__ == "__main__":
    unittest.main()
