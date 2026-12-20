# TWIN-Browser

A lightweight, compatibility-aware native browser for iPhone 6 and newer devices.

## Project status

**Beta 0.1 foundation in progress.** The first Objective-C UIKit browser shell, XcodeGen project specification, and simulator CI workflow are now present on the `feature/ios-browser-foundation` branch. This is not yet a release build and has not been verified on physical hardware.

## Product direction

- Native UIKit interface written in Objective-C.
- Minimum deployment target: iOS 12.0; ARM64.
- WKWebView as the local browsing engine.
- Minimal, Safari-like interface designed for older devices.
- Address entry and Google search, with navigation controls and loading progress.
- A compatibility layer based on explicit site profiles and diagnostics.
- Remote Chromium is a future fallback, not part of the initial beta. Remote sessions must be isolated and must not receive passwords, cookies, or other credentials without clear user consent.

## Current implementation

- Single-window UIKit application entry point.
- One active WKWebView.
- Address entry with URL detection and Google search fallback.
- Back, forward, reload, loading progress, and basic navigation error alerts.
- Multiple in-memory tabs with tab switching, creation, and closing.
- Persistent local bookmarks and a 100-entry browsing history.
- History clearing and URL credential stripping before entries are saved.
- Unit tests for history ordering, bookmark updates, unsupported schemes, and credential removal.
- XcodeGen project specification and GitHub Actions simulator build workflow.

## Planned Beta 0.1

1. Stabilize the project and automated build/test workflow.
2. Complete address/search behavior and navigation state handling.
3. Add tab session persistence and restoration.
4. Add WebKit diagnostics and web-content process monitoring.
5. Add a conservative site detector and profile-loader foundation.
6. Verify Google and Yandex on a physical iPhone 6 running iOS 12.5.8.
7. Verify memory use, navigation reliability, and older-device layout behavior.

## Build

Install Xcode and XcodeGen, then run:

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project TWINBrowser.xcodeproj -scheme TWINBrowser -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

The GitHub Actions workflow builds the app and runs the browser-library unit tests on an iOS simulator. A successful CI run is not proof of correct operation on a physical iPhone 6.

## Compatibility limits

TWIN-Browser cannot upgrade Apple's system WebKit or guarantee that every modern website will work on iOS 12. Site-specific adaptation can help with known compatibility issues, but unsupported browser APIs, codecs, and security requirements may still prevent a site from loading.

## Licensing

The original project code and assets are proprietary. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Third-party materials remain under their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

A public GitHub repository is still publicly readable and can be downloaded. The license states the legal restrictions; it cannot technically prevent someone from copying repository contents. Use a private repository if source confidentiality is required.
