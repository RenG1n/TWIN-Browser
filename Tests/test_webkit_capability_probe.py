"""Contract checks for the opt-in, read-only WebKit capability probe."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANAGER = (ROOT / "Compatibility" / "TBCompatibilityManager.m").read_text(encoding="utf-8")
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class WebKitCapabilityProbeTests(unittest.TestCase):
    def test_probe_includes_core_modern_site_apis(self):
        for key in (
            "fetch", "promise", "urlSearchParams", "webAssembly",
            "intersectionObserver", "resizeObserver", "mutationObserver",
            "requestAnimationFrame", "cssSupports", "historyPushState",
            "webgl", "webgl2", "localStorage", "sessionStorage", "serviceWorker",
            "indexedDB", "mediaSource", "mseH264", "mseH264High", "mseAAC",
            "mseVP9", "mseWebMVP9", "videoElement", "playsInline",
            "webkitEnterFullscreen", "pictureInPicture", "requestVideoFrameCallback",
            "mediaRecorder", "webRTC", "mediaSession", "hlsXmpegurl",
            "mp4H264High", "aac", "webmVP8", "webmVP9",
        ):
            self.assertIn('"%s:' % key, MANAGER)

    def test_storage_and_webgl_checks_are_guarded(self):
        self.assertIn("try { var canvas", MANAGER)
        self.assertIn("catch (e) { webgl = false; }", MANAGER)
        self.assertIn("try { localStorageAvailable = !!window.localStorage; }", MANAGER)
        self.assertIn("try { sessionStorageAvailable = !!window.sessionStorage; }", MANAGER)

    def test_probe_runs_only_after_explicit_diagnostics_request(self):
        self.assertIn("diagnoseWebView:self.webView completion:", CONTROLLER)
        self.assertIn("Capability detection is intentionally opt-in", CONTROLLER)

    def test_report_displays_the_new_capability_fields(self):
        for label in (
            "MutationObserver:", "requestAnimationFrame:", "CSS.supports:",
            "History API:", "WebGL 1:", "WebGL 2:", "Video element:",
            "Inline playback:", "Picture in Picture:", "WebRTC:",
            "HLS alternate MIME:", "MP4 H.264 high:", "MSE VP9 in WebM:",
            "These are browser capability declarations only.",
        ):
            self.assertIn(label, CONTROLLER)

    def test_probe_is_not_a_compatibility_verdict_or_page_patch(self):
        self.assertIn("it does not inspect page content or alter the page", MANAGER)
        self.assertIn("Do not rewrite page JavaScript or the user agent globally", MANAGER)

    def test_public_compatibility_headers_define_nullability_contracts(self):
        header = (ROOT / "Compatibility" / "TBCompatibilityManager.h").read_text(encoding="utf-8")
        detector_header = (ROOT / "Compatibility" / "TBSiteDetector.h").read_text(encoding="utf-8")
        self.assertIn("NS_ASSUME_NONNULL_BEGIN", header)
        self.assertIn("NS_ASSUME_NONNULL_END", header)
        self.assertIn("WKWebView * _Nullable", header)
        self.assertIn("NSURL * _Nullable", header)
        self.assertIn("void (^ _Nullable)", header)
        self.assertIn("NS_ASSUME_NONNULL_BEGIN", detector_header)
        self.assertIn("NSURL * _Nullable", detector_header)
 
    def test_video_codec_checks_distinguish_native_playback_from_mse(self):
        for expression in (
            "videoType('application/vnd.apple.mpegurl')",
            "videoType('application/x-mpegURL')",
            "videoType('video/mp4;",
            "audioType('audio/mp4;",
            "videoType('video/webm;",
            "mseType('video/mp4;",
            "mseType('audio/mp4;",
            "mseType('video/webm;",
        ):
            self.assertIn(expression, MANAGER)

    def test_video_and_mse_probes_are_guarded(self):
        self.assertIn("function videoType(type) { try {", MANAGER)
        self.assertIn("function audioType(type) { try {", MANAGER)
        self.assertIn("function mseType(type) { try {", MANAGER)
        self.assertIn("catch (e) { return false; }", MANAGER)

    def test_new_probe_keeps_es5_syntax_for_legacy_webkit(self):
        script = MANAGER.split('NSString *script =', 1)[1].split(
            '[webView evaluateJavaScript:script', 1
        )[0]
        for unsupported in ("=>", "const ", "let ", "async ", "?."):
            self.assertNotIn(unsupported, script)


if __name__ == "__main__":
    unittest.main()
