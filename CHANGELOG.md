# Changelog

All notable changes to TWIN Browser will be documented here.

## Unreleased

### Added
- Native UIKit browser shell built around WKWebView, targeting iOS 12.0 and newer.
- Address entry with nine selectable search providers: Google, Bing, DuckDuckGo, Brave, Ecosia, Yandex, Startpage, Qwant, and Yahoo.
- Back, forward, reload/stop, home, progress, and eight-tab management.
- Persistent bookmarks and a 100-entry browsing history.
- Navigation policy for HTTP/HTTPS, external communication links, and rejected unsupported schemes.
- WebKit inline-video compatibility, responsive viewport fallback, and media capability diagnostics.
- Debug and Release CI builds for simulator and device SDKs, plus simulator unit tests.

### Improved
- History revisits move existing entries to the top without creating duplicates.
- Idle tabs no longer leave stale loading progress visible.
- WebKit process recovery reloads the active tab and defers background tabs until selected.
- Accessibility labels and hints for the address bar and primary browser controls.
- Regression checks for compact iPhone 6 toolbar layout and bookmark/history storage limits.
- Local-network privacy usage description for local website access.

### Release blockers
- Add the supplied TWIN Browser AppIcon to the asset catalog.
- Complete CI for the latest branch commit.
- Complete physical-device acceptance on iPhone 6 / iOS 12.5.8 and a current iPhone.
- Verify the signed archive/IPA with the release signing identity before publishing.
