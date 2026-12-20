# TWIN-Browser

A lightweight, compatibility-aware browser for **iPhone 6 / iOS 12.5.8**.

## Project status

**Initial repository setup.** The application source and first build workflow have
not yet been added.

## Product direction

- Native UIKit interface written in Objective-C.
- Minimum deployment target: iOS 12.0; ARM64.
- WKWebView as the local browsing engine.
- Minimal, Safari-like interface designed for older devices.
- Google and Yandex search, URL detection, navigation controls, and loading state.
- A compatibility layer based on explicit site profiles and diagnostics.
- Remote Chromium is a future fallback, not part of the initial beta. Remote
  sessions must be isolated and must not receive passwords, cookies, or other
  credentials without clear user consent.

## Planned Beta 0.1

1. Establish the iOS project and GitHub Actions build.
2. Implement the address/search bar and single active WKWebView.
3. Add back, forward, reload, loading progress, and navigation errors.
4. Add WebKit diagnostics and web-content process monitoring.
5. Add a conservative site detector and profile-loader foundation.
6. Verify Google and Yandex on a physical iPhone 6 running iOS 12.5.8.

## Compatibility limits

TWIN-Browser cannot upgrade Apple's system WebKit or guarantee that every
modern website will work on iOS 12. Site-specific adaptation can help with
known compatibility issues, but unsupported browser APIs, codecs, and security
requirements may still prevent a site from loading.

## Build and testing

Build automation and exact Xcode project instructions will be added with the
first application scaffold. A successful CI build will not be treated as proof
of correct operation on a physical iPhone 6.

## Licensing

The original project code and assets are proprietary. See [LICENSE](LICENSE)
and [NOTICE](NOTICE). Third-party materials remain under their own licenses;
see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

A public GitHub repository is still publicly readable and can be downloaded.
The license states the legal restrictions; it cannot technically prevent
someone from copying repository contents. Use a private repository if source
confidentiality is required.
