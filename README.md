# TWIN-Browser

A lightweight, compatibility-aware browser for **iPhone 6 / iOS 12.5.8**.

## Project status

**Early development — not ready for installation or release.** The first Objective-C/UIKit and WKWebView scaffold is under review in [Pull Request #1](https://github.com/RenG1n/TWIN-Browser/pull/1).

No IPA will be published in GitHub Releases until the project meets its agreed quality and device-testing criteria. CI is used only to validate compilation and the app bundle; it does not package or publish IPA artifacts.

## Product direction

- Native UIKit interface written in Objective-C.
- Minimum deployment target: iOS 12.0; ARM64.
- WKWebView as the default local browsing engine.
- Minimal, Safari-like interface designed for older devices.
- Google and Yandex search, URL detection, navigation controls, and loading state.
- A compatibility layer based on explicit site profiles, conservative adaptations, and diagnostics.
- Remote Chromium is a future automatic fallback only when local compatibility checks show a site cannot work. It is not the default engine.
- Remote sessions must be isolated and must not receive passwords, cookies, or other credentials without clear, informed user consent.

## Development stages

### Foundation
- [x] Create the Objective-C UIKit project.
- [x] Add the initial WKWebView browser shell.
- [x] Add basic address/search handling and navigation controls.
- [x] Add initial WebKit navigation diagnostics.
- [ ] Obtain a clean CI build.
- [ ] Review lifecycle, layout, and memory behavior.

### Beta 0.1 goals
1. Finish the iOS project and build validation.
2. Implement reliable address parsing and selectable Google/Yandex search.
3. Refine the interface for the iPhone 6 screen.
4. Add WebKit diagnostics and web-content process recovery.
5. Add a conservative site detector and profile-loader foundation.
6. Verify Google, Yandex, and ordinary websites on a physical iPhone 6 running iOS 12.5.8.

### Later stages
- Site-specific compatibility profiles and tested adaptations.
- Tab lifecycle and memory management suitable for a 1 GB device.
- Privacy and permission controls.
- Isolated remote Chromium fallback service, including explicit privacy controls and a clear indication when remote browsing is active.

## Compatibility limits

TWIN-Browser cannot upgrade Apple's system WebKit or guarantee that every modern website will work on iOS 12. Site-specific adaptation can help with known compatibility issues, but unsupported browser APIs, codecs, and security requirements may still prevent a site from loading. Remote fallback requires a separately operated service and will not be enabled until its security, privacy, and performance design is reviewed.

## Build and testing

The project uses Xcode and GitHub Actions. CI builds the iOS app for a generic iOS device without code signing. A successful CI build is not proof of correct operation on a physical iPhone 6. Physical testing on iOS 12.5.8 remains mandatory before any release decision.

## Licensing

The original project code and assets are proprietary. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Third-party materials remain under their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

A public GitHub repository is still publicly readable and can be downloaded. The license states legal restrictions; it cannot technically prevent someone from copying repository contents. Use a private repository if source confidentiality is required.
