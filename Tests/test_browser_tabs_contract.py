"""Contract checks for the lightweight browser tab foundation."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TAB_STORE = (ROOT / "UI" / "TBBrowserTabStore.m").read_text(encoding="utf-8")
TAB_HEADER = (ROOT / "UI" / "TBBrowserTabStore.h").read_text(encoding="utf-8")
PROJECT = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
SMOKE_SCRIPT = (ROOT / "scripts" / "test_address_parser.sh").read_text(encoding="utf-8")


def test_tabs_are_descriptors_not_persistent_webview_instances():
    assert "WKWebView" not in TAB_STORE
    assert "lightweight tab descriptors" in TAB_HEADER


def test_tab_count_is_bounded_to_five():
    assert "TBBrowserMaximumTabs = 5" in TAB_STORE
    assert "self.tabs.count >= TBBrowserMaximumTabs" in TAB_STORE


def test_persistent_tab_urls_reuse_strict_share_safety_validation():
    assert "self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url]" in TAB_STORE
    assert 'cleanTitle = @"Protected page"' in TAB_STORE
    assert 'urlString = url.absoluteString' in TAB_STORE


def test_sensitive_urls_are_only_allowed_in_volatile_tab_store():
    assert "(userDefaults == nil && allowsSensitiveURLs)" in TAB_STORE
    assert "if (!self.userDefaults) return;" in TAB_STORE


def test_store_is_part_of_the_xcode_target_and_foundation_smoke_suite():
    assert "TBBrowserTabStore.m" in PROJECT
    assert "TBBrowserTabStore.h" in PROJECT
    assert "UI/TBBrowserTabStore.m" in SMOKE_SCRIPT

CONTROLLER = (ROOT / "UI" / "TBBrowserViewController.m").read_text(encoding="utf-8")


def test_tabs_button_opens_a_real_tab_list_with_create_switch_and_close_actions():
    assert 'action:@selector(showTabsTapped)' in CONTROLLER
    assert 'actionTitle' in CONTROLLER
    assert '"＋ New Tab"' in CONTROLLER
    assert '"Close Current Tab"' in CONTROLLER
    assert 'switchToTabIdentifier:identifier' in CONTROLLER


def test_switching_tabs_replaces_the_only_live_webview_and_suppresses_duplicate_history():
    loader = CONTROLLER.split("- (void)loadSelectedTab {", 1)[1].split(
        "\n- (void)", 1
    )[0]
    assert "[self replaceActiveWebView]" in loader
    assert "self.historySuppressedNavigation = [self.webView loadRequest:" in loader
    assert "self.addressParser isSafeToShareURL:url" in loader


def test_private_tabs_are_volatile_and_normal_tabs_are_restored_on_exit():
    transition = CONTROLLER.split("- (void)applyPrivateBrowsingMode:(BOOL)enabled {", 1)[1].split(
        "\n- (TBBrowserTabStore *)", 1
    )[0]
    assert "initWithUserDefaults:nil allowsSensitiveURLs:YES" in transition
    assert "self.privateTabStore = nil" in transition
    assert "self.normalTabStore.activeTabIdentifier" in transition
    assert "self.historySuppressedNavigation = restorationNavigation" in transition


def test_tab_store_updates_after_successful_web_navigation():
    finish = CONTROLLER.split(
        "- (void)webView:(WKWebView *)webView didFinishNavigation:", 1
    )[1].split("\n- (", 1)[0]
    assert "[self.activeTabStore updateActiveTabWithTitle:pageTitle URL:webView.URL]" in finish


def test_all_private_tab_webviews_reuse_one_ephemeral_data_store():
    factory = CONTROLLER.split("- (WKWebView *)newWebViewForPrivateMode:(BOOL)privateMode {", 1)[1].split(
        "\\n- (", 1
    )[0]
    transition = CONTROLLER.split("- (void)applyPrivateBrowsingMode:(BOOL)enabled {", 1)[1].split(
        "\\n- (", 1
    )[0]
    assert "configuration.websiteDataStore = self.privateWebsiteDataStore" in factory
    assert "if (!self.privateWebsiteDataStore)" in factory
    assert "self.privateWebsiteDataStore = [WKWebsiteDataStore nonPersistentDataStore]" in transition
    assert "if (!enabled) self.privateWebsiteDataStore = nil" in transition


def test_last_normal_tab_is_restored_at_launch_and_blank_tabs_stay_blank():
    launch = CONTROLLER.split("- (void)viewDidLoad {", 1)[1].split(
        "\\n- (void)didReceiveMemoryWarning", 1
    )[0]
    assert "TBBrowserDidInitializeTabs" in launch
    assert "if (hasPreviousSession)" in launch
    assert "[self loadSelectedTab]" in launch
    assert '[self loadAddressOrSearch:@"https://www.google.com"]' in launch


def test_backgrounding_saves_the_current_tab_descriptor():
    handler = CONTROLLER.split("- (void)applicationDidEnterBackground:", 1)[1].split(
        "\\n- (void)", 1
    )[0]
    assert "[self saveCurrentTabSnapshot]" in handler
