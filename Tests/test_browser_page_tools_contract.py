"""Contract checks for safe native share and find-on-page actions."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")
PARSER = (ROOT / "UI" / "TBAddressParser.m").read_text(encoding="utf-8")


class PageToolsContractTests(unittest.TestCase):
    def test_open_in_safari_is_user_triggered_and_hidden_in_private_mode(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)applyWebsitePreferencesForURL:", 1
        )[0]
        self.assertIn('"Open in Safari"', menu)
        self.assertIn("!self.privateBrowsingEnabled", menu)
        self.assertIn("isSafeToShareURL:currentURL", menu)
        self.assertIn("[weakSelf openCurrentPageInSafariTapped]", menu)
        method = CONTROLLER.split("- (void)openCurrentPageInSafariTapped {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("isSupportedWebNavigationURL:url", method)
        self.assertIn("isSafeToShareURL:url", method)
        self.assertIn("openURL:url", method)
        self.assertIn("completionHandler:", method)

    def test_copy_page_address_is_safe_and_disabled_in_private_mode(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)applyWebsitePreferencesForURL:", 1
        )[0]
        self.assertIn('"Copy page address"', menu)
        self.assertIn("!self.privateBrowsingEnabled", menu)
        self.assertIn("isSafeToShareURL:currentURL", menu)
        self.assertIn("[weakSelf copyCurrentPageAddressTapped]", menu)
        method = CONTROLLER.split("- (void)copyCurrentPageAddressTapped {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.privateBrowsingEnabled", method)
        self.assertIn("isSupportedWebNavigationURL:url", method)
        self.assertIn("isSafeToShareURL:url", method)
        self.assertIn("UIPasteboard.generalPasteboard.string = url.absoluteString", method)
        self.assertIn("sensitive sign-in data", method)

    def test_external_share_action_is_hidden_in_private_mode(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)applyWebsitePreferencesForURL:", 1
        )[0]
        share_block = menu.split('actionWithTitle:@"Share page…"', 1)[0]
        self.assertIn("if (!self.privateBrowsingEnabled)", share_block[-500:])
        self.assertIn("[weakSelf shareCurrentPageTapped]", menu)

    def test_unsupported_main_frame_response_is_canceled_and_explained(self):
        delegate = CONTROLLER.split(
            "decidePolicyForNavigationResponse:", 1
        )[1].split("#pragma mark - WKUIDelegate", 1)[0]
        self.assertIn("navigationResponse.isForMainFrame && !responseCanBePresentedInline", delegate)
        self.assertIn("navigationResponse.canShowMIMEType && !serverRequestsAttachment", delegate)
        self.assertIn("responseRequiresAttachmentHandling:httpResponse", delegate)
        self.assertIn('caseInsensitiveCompare:@"attachment"', delegate)
        self.assertIn("dispositionType.length > 0", delegate)
        self.assertIn('componentsSeparatedByString:@";"', delegate)
        self.assertIn("WKNavigationResponsePolicyCancel", delegate)
        self.assertIn("[self presentUnsupportedResponseForURL:responseURL mayOfferSafari:mayOfferSafari]", delegate)
        self.assertIn("[self.progressView setProgress:0.0 animated:NO]", delegate)
        self.assertIn("self.progressView.hidden = YES", delegate)
        self.assertIn("[self updateNavigationButtons]", delegate)

    def test_unsupported_response_never_hands_private_or_sensitive_url_to_safari(self):
        method = CONTROLLER.split("- (void)presentUnsupportedResponseForURL:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("self.privateBrowsingEnabled", method)
        self.assertIn("isSupportedWebNavigationURL:url", method)
        self.assertIn("isSafeToShareURL:url", method)
        self.assertIn("strongSelf.privateBrowsingEnabled", method)
        self.assertIn("isSafeToShareURL:safeURL", method)
        self.assertIn('actionWithTitle:@"Open in Safari"', method)

    def test_canceled_navigation_always_clears_the_loading_indicator(self):
        method = CONTROLLER.split("- (void)showNavigationError:(NSError *)error {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("NSURLErrorCancelled", method)
        self.assertIn("[self.progressView setProgress:0.0 animated:NO]", method)
        self.assertIn("self.progressView.hidden = YES", method)
        self.assertIn("[self updateNavigationButtons]", method)

    def test_unsupported_response_safari_handoff_is_limited_to_direct_get_link_taps(self):
        action = CONTROLLER.split(
            "decidePolicyForNavigationAction:", 1
        )[1].split("#pragma mark - WKUIDelegate", 1)[0]
        self.assertIn("navigationAction.navigationType == WKNavigationTypeLinkActivated", action)
        self.assertIn("httpMethod caseInsensitiveCompare:@\"GET\"", action)
        self.assertIn("pendingSafeUnsupportedResponseHandoff", action)

        response = CONTROLLER.split(
            "decidePolicyForNavigationResponse:", 1
        )[1].split("#pragma mark - WKUIDelegate", 1)[0]
        self.assertIn("mayOfferSafari = self.pendingSafeUnsupportedResponseHandoff", response)
        self.assertIn("mayOfferSafari:mayOfferSafari", response)

        helper = CONTROLLER.split("- (void)presentUnsupportedResponseForURL:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("if (!mayOfferSafari)", helper)
        self.assertIn("direct, user-tapped GET link", helper)

    def test_find_on_page_is_user_triggered_from_browser_menu(self):
        self.assertIn('"Find on this page…"', CONTROLLER)
        self.assertIn("[weakSelf findOnCurrentPageTapped]", CONTROLLER)
        self.assertIn('"Find next"', CONTROLLER)

    def test_find_query_is_json_encoded_before_javascript_interpolation(self):
        method = CONTROLLER.split("- (void)findTextOnCurrentPage:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("NSJSONSerialization dataWithJSONObject:@[cleanQuery]", method)
        self.assertIn("typeof window.find!=='function'", method)
        self.assertIn("'unsupported'", method)
        self.assertIn("'not-found'", method)

    def test_share_handler_rechecks_private_mode_even_if_menu_action_is_stale(self):
        method = CONTROLLER.split("- (void)shareCurrentPageTapped {", 1)[1].split(
            "\\n- (void)", 1
        )[0]
        self.assertIn("self.privateBrowsingEnabled", method)
        self.assertIn("Sharing is disabled in Private Browsing.", method)

    def test_share_uses_native_activity_controller_and_validates_url(self):
        self.assertIn('"Share page…"', CONTROLLER)
        self.assertIn("[weakSelf shareCurrentPageTapped]", CONTROLLER)
        method = CONTROLLER.split("- (void)shareCurrentPageTapped", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("isSupportedWebNavigationURL:url", method)
        self.assertIn("isSafeToShareURL:url", method)
        self.assertIn("sensitive sign-in data", method)
        self.assertIn("UIActivityViewController", method)
        self.assertIn("@[title, url]", method)

    def test_share_safety_rejects_sensitive_query_and_fragment_names(self):
        helper = PARSER.split("- (BOOL)isSafeToShareURL:", 1)[1].split(
            "\n- (NSURL *)", 1
        )[0]
        self.assertIn("components.queryItems", helper)
        self.assertIn("components.percentEncodedFragment", helper)
        self.assertIn("fragmentComponents.queryItems", helper)
        self.assertIn('@"access_token"', helper)
        self.assertIn('@"refresh_token"', helper)
        self.assertIn('@"code"', helper)
        self.assertIn('@"state"', helper)

    def test_twin_download_is_only_offered_for_safe_user_tapped_get_responses(self):
        method = CONTROLLER.split("- (void)presentUnsupportedResponseForURL:", 1)[1].split(
            "\n#pragma mark - WKUIDelegate", 1
        )[0]
        self.assertIn("if (!mayOfferSafari)", method)
        self.assertIn('actionWithTitle:@"Download in TWIN"', method)
        self.assertIn("isSafeToShareURL:safeURL", method)
        self.assertIn("downloadFileAtURL:safeURL completion", method)
        self.assertIn("TWIN does not send website cookies", method)
        self.assertIn("25 MB", method)

    def test_browser_controller_imports_the_download_manager_type(self):
        self.assertIn('#import "TBFileDownloadManager.h"', CONTROLLER)
        self.assertIn("@property (nonatomic, strong) TBFileDownloadManager *fileDownloadManager", CONTROLLER)

    def test_download_manager_uses_ephemeral_cookie_free_session_and_bounds_downloads(self):
        manager = (ROOT / "UI" / "TBFileDownloadManager.m").read_text(encoding="utf-8")
        header = (ROOT / "UI" / "TBFileDownloadManager.h").read_text(encoding="utf-8")
        project = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
        smoke_script = (ROOT / "scripts" / "test_address_parser.sh").read_text(encoding="utf-8")
        self.assertIn("ephemeralSessionConfiguration", manager)
        self.assertIn("configuration.HTTPCookieStorage = nil", manager)
        self.assertIn("configuration.URLCredentialStorage = nil", manager)
        self.assertIn("configuration.HTTPShouldSetCookies = NO", manager)
        self.assertIn("TBFileDownloadMaximumBytes = 25ULL * 1024ULL * 1024ULL", manager)
        self.assertIn("+ (BOOL)isWithinDownloadSizeLimit:(uint64_t)byteCount", header)
        self.assertIn("+ (BOOL)isAllowedRedirectURL:(nullable NSURL *)url", header)
        self.assertIn("TBFileDownloadMaximumRedirects = 5", manager)
        self.assertIn("[sanitizedRequest setValue:nil forHTTPHeaderField:@\"Cookie\"]", manager)
        self.assertIn("[sanitizedRequest setValue:nil forHTTPHeaderField:@\"Authorization\"]", manager)
        self.assertIn("[sanitizedRequest setValue:nil forHTTPHeaderField:@\"Proxy-Authorization\"]", manager)
        self.assertIn("statusCode < 200", manager)
        self.assertIn("statusCode >= 300", manager)
        self.assertIn("[TBFileDownloadManager isAllowedRedirectURL:request.URL", manager)
        self.assertIn("[parser isSafeToShareURL:url]", manager)
        self.assertIn("isSafeToShareURL:response.URL", manager)
        self.assertIn("TBFileDownloadManager.m", project)
        self.assertIn("UI/TBFileDownloadManager.m", smoke_script)
        self.assertIn("- (void)invalidate", header)

    def test_private_mode_cancels_active_download_and_never_shares_result(self):
        self.assertIn("if (enabled) [self.fileDownloadManager cancelCurrentDownload]", CONTROLLER)
        method = CONTROLLER.split("- (void)presentDownloadedFileAtURL:", 1)[1].split(
            "- (void)presentUnsupportedResponseForURL:", 1
        )[0]
        self.assertIn("self.privateBrowsingEnabled", method)
        self.assertIn("removeDownloadedFileAtURL:fileURL", method)
        self.assertIn("completionWithItemsHandler", method)
        self.assertIn("[self.fileDownloadManager invalidate]", CONTROLLER)

    def test_download_manager_sanitizes_filenames_and_deletes_only_its_temp_files(self):
        manager = (ROOT / "UI" / "TBFileDownloadManager.m").read_text(encoding="utf-8")
        self.assertIn("safeFilenameFromSuggestedFilename", manager)
        self.assertIn("controlCharacterSet", manager)
        self.assertIn("TWINDownloads", manager)
        self.assertIn("stringByAppendingString:@\"/\"", manager)
        self.assertIn("clearStaleTemporaryFiles", manager)
        self.assertIn("contentsOfDirectoryAtURL:directoryURL", manager)
        self.assertIn("removeItemAtURL:fileURL", manager)

    def test_foundation_analyzer_accepts_missing_report_as_nullable_input(self):
        header = (ROOT / "Compatibility" / "TBCompatibilitySignalAnalyzer.h").read_text(encoding="utf-8")
        implementation = (ROOT / "Compatibility" / "TBCompatibilitySignalAnalyzer.m").read_text(encoding="utf-8")
        self.assertIn("NSDictionary * _Nullable", header)
        self.assertIn("NSDictionary * _Nullable", implementation)

    def test_active_file_download_can_be_canceled_from_the_browser_menu(self):
        menu = CONTROLLER.split("- (void)showPrivacyOptionsTapped", 1)[1].split(
            "- (void)applyWebsitePreferencesForURL:", 1
        )[0]
        self.assertIn("self.fileDownloadManager.isDownloading", menu)
        self.assertIn('"Cancel file download"', menu)
        self.assertIn("[weakSelf.fileDownloadManager cancelCurrentDownload]", menu)
        self.assertIn("!self.privateBrowsingEnabled", menu)

    def test_attachment_content_disposition_uses_ios12_compatible_header_lookup(self):
        controller = CONTROLLER.split("decidePolicyForNavigationResponse:", 1)[1].split(
            "- (void)presentDownloadedFileAtURL:", 1
        )[0]
        manager = (ROOT / "UI" / "TBFileDownloadManager.m").read_text(encoding="utf-8")
        header = (ROOT / "UI" / "TBFileDownloadManager.h").read_text(encoding="utf-8")
        self.assertIn("responseRequiresAttachmentHandling:httpResponse", controller)
        self.assertNotIn("valueForHTTPHeaderField", controller)
        self.assertIn("response.allHeaderFields", manager)
        self.assertIn('caseInsensitiveCompare:@"Content-Disposition"', manager)
        self.assertIn('caseInsensitiveCompare:@"attachment"', manager)
        self.assertIn("dispositionType.length > 0", manager)
        self.assertIn("responseRequiresAttachmentHandling:(nullable NSHTTPURLResponse *)response", header)
        self.assertIn("navigationResponse.canShowMIMEType && !serverRequestsAttachment", controller)
        self.assertIn("navigationResponse.isForMainFrame && !responseCanBePresentedInline", controller)
        self.assertIn("self.pendingSafeUnsupportedResponseHandoff", controller)


if __name__ == "__main__":
    unittest.main()
