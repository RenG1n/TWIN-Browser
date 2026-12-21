# TWIN-Browser

A lightweight, compatibility-aware browser for **iPhone 6 / iOS 12.5.8**.

## Current implementation

The first Objective-C/UIKit application scaffold is now present on the `feature/browser-mvp` branch:

- Xcode project: `TWINBrowser.xcodeproj`.
- Deployment target: iOS 12.0; iPhone / ARM64.
- One active `WKWebView` with a native address/search field.
- HTTPS URL detection and Google search fallback.
- Back, forward, reload and stop controls.
- Navigation progress, failure alerts and WebKit content-process termination recovery.
- GitHub Actions workflow for an unsigned iOS build and IPA artifact packaging.

This is an initial browser shell, not a finished browser release. The Xcode build and physical-device behavior must be confirmed before treating the scaffold as build-verified.

## Product direction

- Native UIKit interface written in Objective-C.
- WKWebView as the local browsing engine.
- Minimal, Safari-like interface designed for older devices.
- Google and Yandex search, URL detection, navigation controls, loading state.
- A compatibility layer based on explicit site profiles and diagnostics.
- Remote Chromium is a future fallback, not part of the initial beta. Remote sessions must be isolated and must not receive passwords, cookies, or other credentials without clear user consent.

## Planned next work

1. Run the first CI build and fix any project or compiler issues.
2. Add selectable Google / Yandex search providers.
3. Add tab management, bookmarks and browsing history.
4. Add WebKit diagnostics and web-content process monitoring.
5. Add conservative site detection and profile-loader foundation.
6. Verify Google and Yandex on a physical iPhone 6 running iOS 12.5.8.
7. Test Twitch and YouTube separately; do not assume the legacy system WebKit can run their current web players.

## Compatibility limits

TWIN-Browser cannot upgrade Apple's system WebKit or guarantee that every modern website will work on iOS 12. Site-specific adaptation can help with known compatibility issues, but unsupported browser APIs, codecs, TLS requirements and server-side checks may still prevent a site from loading.

Twitch video must use Twitch's official embedded player unless Twitch grants prior written permission for another player. See [the playback architecture decision](docs/ADR_TWITCH_PLAYBACK_MOBILEVLCKIT.md).

## Build and testing

The GitHub Actions workflow builds an unsigned IPA artifact. An unsigned IPA is not installable on a standard non-jailbroken iPhone without suitable signing and provisioning.

A successful CI build verifies compilation and packaging only. It does not prove correct operation on a physical iPhone 6.

## Licensing

The original project code and assets are proprietary. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Third-party materials remain under their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

A public GitHub repository is still publicly readable and can be downloaded. The license states the legal restrictions; it cannot technically prevent someone from copying repository contents. Use a private repository if source confidentiality is required.
