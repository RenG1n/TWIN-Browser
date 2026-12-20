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
