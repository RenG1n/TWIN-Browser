"""Contract checks for the lightweight browser tab foundation."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TAB_STORE = (ROOT / "UI" / "TBBrowserTabStore.m").read_text(encoding="utf-8")
TAB_HEADER = (ROOT / "UI" / "TBBrowserTabStore.h").read_text(encoding="utf-8")
PROJECT = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
SMOKE_SCRIPT = (ROOT / "scripts" / "test_address_parser.sh").read_text(encoding="utf-8")
CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


class BrowserTabsContractTests(unittest.TestCase):
    def test_tabs_are_descriptors_not_persistent_webview_instances(self):
        self.assertNotIn("WKWebView", TAB_STORE)
        self.assertIn("lightweight tab descriptors", TAB_HEADER)

    def test_tab_count_is_bounded_to_five(self):
        self.assertIn("TBBrowserMaximumTabs = 5", TAB_STORE)
        self.assertIn("self.tabs.count >= TBBrowserMaximumTabs", TAB_STORE)

    def test_persistent_tab_urls_reuse_strict_share_safety_validation(self):
        self.assertIn(
            "self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url]",
            TAB_STORE,
        )
        self.assertIn('cleanTitle = @"Protected page"', TAB_STORE)
        self.assertIn("urlString = url.absoluteString", TAB_STORE)

    def test_sensitive_urls_are_only_allowed_in_volatile_tab_store(self):
        self.assertIn("(userDefaults == nil && allowsSensitiveURLs)", TAB_STORE)
        self.assertIn("if (!self.userDefaults) return;", TAB_STORE)

    def test_store_is_part_of_the_xcode_target_and_foundation_smoke_suite(self):
        self.assertIn("TBBrowserTabStore.m", PROJECT)
        self.assertIn("TBBrowserTabStore.h", PROJECT)
        self.assertIn("UI/TBBrowserTabStore.m", SMOKE_SCRIPT)

    def test_tabs_button_opens_a_real_tab_list_with_create_switch_and_close_actions(self):
        self.assertIn("action:@selector(showTabsTapped)", CONTROLLER)
        self.assertIn("actionTitle", CONTROLLER)
        self.assertIn('"＋ New Tab"', CONTROLLER)
        self.assertIn('"Close Current Tab"', CONTROLLER)
        self.assertIn("switchToTabIdentifier:identifier", CONTROLLER)

    def test_switching_tabs_replaces_the_only_live_webview_and_suppresses_duplicate_history(self):
        loader = CONTROLLER.split("- (void)loadSelectedTab {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("[self replaceActiveWebView]", loader)
        self.assertIn("self.historySuppressedNavigation = [self.webView loadRequest:", loader)
        self.assertIn("self.addressParser isSafeToShareURL:url", loader)

    def test_private_tabs_are_volatile_and_normal_tabs_are_restored_on_exit(self):
        transition = CONTROLLER.split("- (void)applyPrivateBrowsingMode:(BOOL)enabled {", 1)[1].split(
            "\n- (TBBrowserTabStore *)", 1
        )[0]
        self.assertIn("initWithUserDefaults:nil allowsSensitiveURLs:YES", transition)
        self.assertIn("self.privateTabStore = nil", transition)
        self.assertIn("self.normalTabStore.activeTabIdentifier", transition)
        self.assertIn("self.historySuppressedNavigation = restorationNavigation;", transition)

    def test_tab_store_updates_after_successful_web_navigation(self):
        finish = CONTROLLER.split(
            "- (void)webView:(WKWebView *)webView didFinishNavigation:", 1
        )[1].split("\n- (", 1)[0]
        self.assertIn("[self.activeTabStore updateActiveTabWithTitle:pageTitle URL:webView.URL]", finish)

    def test_all_private_tab_webviews_reuse_one_ephemeral_data_store(self):
        factory = CONTROLLER.split("- (WKWebView *)newWebViewForPrivateMode:(BOOL)privateMode {", 1)[1].split(
            "\n- (", 1
        )[0]
        transition = CONTROLLER.split("- (void)applyPrivateBrowsingMode:(BOOL)enabled {", 1)[1].split(
            "\n- (", 1
        )[0]
        self.assertIn("configuration.websiteDataStore = self.privateWebsiteDataStore", factory)
        self.assertIn("if (!self.privateWebsiteDataStore)", factory)
        self.assertIn("self.privateWebsiteDataStore = [WKWebsiteDataStore nonPersistentDataStore]", transition)
        self.assertIn("if (!enabled) self.privateWebsiteDataStore = nil", transition)

    def test_last_normal_tab_is_restored_at_launch_and_blank_tabs_stay_blank(self):
        launch = CONTROLLER.split("- (void)viewDidLoad {", 1)[1].split(
            "\n- (void)didReceiveMemoryWarning", 1
        )[0]
        self.assertIn("TBBrowserDidInitializeTabs", launch)
        self.assertIn("if (hasPreviousSession)", launch)
        self.assertIn("[self loadSelectedTab]", launch)
        self.assertIn('[self loadAddressOrSearch:@"https://www.google.com"]', launch)

    def test_backgrounding_saves_the_current_tab_descriptor(self):
        handler = CONTROLLER.split("- (void)applicationDidEnterBackground:", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("[self saveCurrentTabSnapshot]", handler)

    def test_tab_scroll_position_is_stored_per_tab_and_restored_after_page_reload(self):
        self.assertIn("- (BOOL)setActiveTabScrollOffsetY:(double)offsetY", TAB_STORE)
        self.assertIn("- (double)scrollOffsetYForIdentifier:(NSString *)identifier", TAB_STORE)
        self.assertIn('@"scrollY"', TAB_STORE)
        self.assertIn("[self.activeTabStore setActiveTabScrollOffsetY:self.webView.scrollView.contentOffset.y]", CONTROLLER)
        self.assertIn("scrollOffsetYForIdentifier:self.activeTabStore.activeTabIdentifier", CONTROLLER)
        self.assertIn("setContentOffset:CGPointMake", CONTROLLER)

    def test_restored_scroll_position_is_clamped_to_current_page_height(self):
        self.assertIn("MIN((CGFloat)savedOffsetY, maximumOffsetY)", CONTROLLER)
        self.assertIn("weakSelf.webView != webView", CONTROLLER)

    def test_scroll_offsets_use_locale_independent_number_serialization(self):
        self.assertIn('localeWithLocaleIdentifier:@"en_US_POSIX"', TAB_STORE)
        self.assertIn('[[NSNumber numberWithDouble:boundedOffset] stringValue]', TAB_STORE)

    def test_per_tab_back_forward_history_is_bounded_and_persisted(self):
        self.assertIn("TBBrowserMaximumHistoryEntries = 50", TAB_STORE)
        self.assertIn("- (BOOL)recordNavigationURL:(NSURL *)url", TAB_STORE)
        self.assertIn("- (nullable NSURL *)goBackURL", TAB_STORE)
        self.assertIn("- (nullable NSURL *)goForwardURL", TAB_STORE)
        self.assertIn("[self.activeTabStore recordNavigationURL:webView.URL]", CONTROLLER)
        self.assertIn("[self.activeTabStore goBackURL]", CONTROLLER)
        self.assertIn("[self.activeTabStore goForwardURL]", CONTROLLER)

    def test_back_forward_uses_the_live_webkit_stack_only_for_an_exact_url_match(self):
        implementation = CONTROLLER.split("@implementation TBBrowserViewController", 1)[1]
        helper = implementation.split(
            "- (BOOL)traverseLiveWebViewHistoryToURL:", 1
        )[1].split("\n- (void)backTapped", 1)[0]
        self.assertIn("backForwardList.backItem", helper)
        self.assertIn("backForwardList.forwardItem", helper)
        self.assertIn("targetItem.URL isEqual:url", helper)
        self.assertIn("[self.webView goBack]", helper)
        self.assertIn("[self.webView goForward]", helper)
        back = CONTROLLER.split("- (void)backTapped {", 1)[1].split(
            "- (void)forwardTapped", 1
        )[0]
        forward = CONTROLLER.split("- (void)forwardTapped {", 1)[1].split(
            "- (void)loadURLFromCurrentTabHistory:", 1
        )[0]
        self.assertIn("[self.activeTabStore peekBackURL]", back)
        self.assertIn("traverseLiveWebViewHistoryToURL:targetURL direction:@\"back\"", back)
        self.assertIn("[self.activeTabStore goBackURL]", back)
        self.assertIn("[self.activeTabStore peekForwardURL]", forward)
        self.assertIn("traverseLiveWebViewHistoryToURL:targetURL direction:@\"forward\"", forward)
        self.assertIn("[self.activeTabStore goForwardURL]", forward)
        self.assertIn("liveHistoryTraversalNavigation", CONTROLLER)
        self.assertIn("liveHistoryTraversalPending = YES", helper)
        self.assertIn("liveHistoryTraversalTargetURL = [url copy]", helper)

    def test_live_traversal_locks_buttons_until_the_expected_route_is_reached(self):
        buttons = CONTROLLER.split("- (void)updateNavigationButtons {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        implementation = CONTROLLER.split("@implementation TBBrowserViewController", 1)[1]
        receiver = implementation.split(
            "- (void)userContentController:(WKUserContentController *)userContentController",
            1,
        )[1].split("\n- (void)", 1)[0]
        self.assertIn("!self.liveHistoryTraversalPending", buttons)
        self.assertIn("[url isEqual:self.liveHistoryTraversalTargetURL]", receiver)
        self.assertIn("self.liveHistoryTraversalPending = NO", receiver)
        self.assertIn("self.liveHistoryTraversalTargetURL = nil", receiver)
        self.assertIn("if (self.liveHistoryTraversalPending) return", CONTROLLER)

    def test_navigation_buttons_follow_the_active_tab_history_not_the_discarded_webview(self):
        method = CONTROLLER.split("- (void)updateNavigationButtons {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn("[self.activeTabStore canGoBack]", method)
        self.assertIn("[self.activeTabStore canGoForward]", method)
        self.assertNotIn("self.webView.canGoBack", method)
        self.assertNotIn("self.webView.canGoForward", method)

    def test_interrupted_back_or_forward_navigation_rolls_back_the_history_index(self):
        helper = CONTROLLER.split("- (void)rollbackPendingTabHistoryTraversal {", 1)[1].split(
            "\n- (void)", 1
        )[0]
        self.assertIn('isEqualToString:@"back"', helper)
        self.assertIn('[self.activeTabStore goForwardURL]', helper)
        self.assertIn('isEqualToString:@"forward"', helper)
        self.assertIn('[self.activeTabStore goBackURL]', helper)
        self.assertIn("[self rollbackPendingTabHistoryTraversal]", CONTROLLER)
 
    def test_protected_urls_leave_only_a_non_restorable_marker_in_normal_history(self):
        self.assertIn('TBBrowserUnrestorableHistoryMarker = @"__TWIN_UNRESTORABLE_ENTRY__"', TAB_STORE)
        self.assertIn("isRestorable ? url.absoluteString : TBBrowserUnrestorableHistoryMarker", TAB_STORE)
        self.assertIn("previousRestorableHistoryIndex", TAB_STORE)
        self.assertIn("nextRestorableHistoryIndex", TAB_STORE)

    def test_history_traversal_is_rolled_back_when_a_load_is_interrupted(self):
        self.assertIn("- (void)rollbackPendingTabHistoryTraversal", CONTROLLER)
        self.assertIn('[self.activeTabStore goForwardURL]', CONTROLLER)
        self.assertIn('[self.activeTabStore goBackURL]', CONTROLLER)
        self.assertIn("[self rollbackPendingTabHistoryTraversal]", CONTROLLER)


if __name__ == "__main__":
    unittest.main()
