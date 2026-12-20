# TWIN-Browser

A lightweight, compatibility-aware native browser for iPhone 6 and newer devices.

## Project status

**Beta 0.1 foundation in progress.** The Objective-C UIKit browser shell, nine search providers, tab management, bookmarks/history, and Debug/Release CI builds are implemented on the `feature/ios-browser-foundation` branch. The TWIN compass AppIcon is now integrated through a reproducible asset-generation script; physical-device acceptance is tracked separately from implementation completeness.

## Product direction

- Native UIKit interface written in Objective-C.
- Minimum deployment target: iOS 12.0; ARM64.
- WKWebView as the local browsing engine.
- Minimal, Safari-like interface designed for older devices.
- Address entry with selectable Google, Bing, DuckDuckGo, Brave Search, Ecosia, Yandex, Startpage, Qwant, and Yahoo search.
- Explicit, unit-tested site compatibility rules, isolated from the browser controller.
- Remote Chromium is a future fallback, not part of the initial beta. Remote sessions must be isolated and must not receive passwords, cookies, or other credentials without clear user consent.

## Current implementation

- Single-window UIKit application entry point.
- WKWebView-based browsing with multiple in-memory tabs.
- Address entry with URL detection and nine selectable search engines, including Startpage, Qwant, and Yahoo.
- A home control embedded in the address bar; the selected search engine supplies the home page.
- Back, forward, reload/stop, loading progress, basic navigation error alerts, and automatic reload of the active page after WebKit process termination, with background tabs deferred until selected to avoid simultaneous reloads on memory-constrained devices.
- Centralized navigation policy: valid HTTP/HTTPS links remain in the browser, phone/message/email/FaceTime links are handed to iOS, and local-file, executable, credential-bearing, or invalid-port URLs are blocked. The policy has focused regression tests.
- Browser transport configuration: App Transport Security's web-content exception permits a general-purpose browser to open HTTP websites inside WKWebView; local-network access is enabled for localhost and .local destinations. The privacy usage description explains local-site access when iOS requests it. The exception is scoped to web views, does not disable URLSession ATS, and does not bypass HTTPS certificate validation. App Store submissions must justify the web-content exception.
- The eight primary bottom-toolbar controls use equal-width layout and minimum 36×40-point hit areas for predictable access on compact iPhone screens. Address-bar Home and search-engine accessory buttons have explicit touch frames and accessibility labels; the search-engine control resizes when switching to longer engine names.
- Mobile content mode on iOS 13+, plus a conservative document-start viewport fallback that adds `width=device-width, initial-scale=1` only when a page has no viewport declaration; if the site adds its own viewport later (including asynchronous setup), TWIN removes only its fallback and preserves the site's settings.
- Inline video playback configuration, Picture in Picture, and AirPlay support through WebKit.
- A document-start compatibility script marks video elements `playsinline` and `webkit-playsinline`, including videos created later by single-page apps and videos inside embedded frames. It does not force autoplay or bypass the browser's user-gesture requirements.
- A reusable WebKit media-capability probe reports Media Source Extensions, Managed Media Source, native HLS, and MP4 support. It also inspects HTML video-element state (ready/network state, paused/playing, ended/muted state, source presence, and media error code) without exposing the stream URL. This is diagnostic information only; it does not rewrite streaming URLs or claim that a site is compatible.
- The tab menu exposes **Check Media Support** so a tester can inspect the current device's WebKit capabilities directly on-device. This helps distinguish a site/player limitation from an unsupported media API.
- Links opened with `target="_blank"` create browser tabs; pages that call `window.close()` close their corresponding tab. Telephone, SMS, FaceTime, and email links are handed to iOS. Website JavaScript alert, confirm, and prompt dialogs are presented with native iOS alerts.
- On iOS 12, YouTube URLs are routed to `m.youtube.com` as a legacy-WebKit compatibility path.
- Multiple in-memory tabs with tab switching, creation, and closing, capped at eight concurrent tabs to reduce memory pressure on older iPhones.
- Persistent local bookmarks and a 100-entry browsing history.
- History and bookmarks are browsable in 12-item pages; bookmark removal refreshes the visible list immediately.
- History clearing requires confirmation, refreshes the history view immediately, and leaves bookmarks untouched; URL credentials are stripped before entries are saved.
- Unit tests for address-bar URL/search resolution across all nine search engines, provider-specific query parameters, HTTPS home pages, query encoding, local and IPv6 addresses, scheme/credential/port rejection, history ordering, bookmark updates, unsupported schemes, and credential removal. Site compatibility, WebKit media behavior, and responsive-viewport fallback/preservation also have focused regression tests. UIKit smoke tests check the address-bar accessories, all eight toolbar controls and their tap-target sizes, accessibility labels, and inline-video/AirPlay/Picture in Picture configuration without requiring a live network connection.
- XcodeGen project specification and GitHub Actions workflow covering Debug and Release builds for simulator and device SDKs, plus simulator unit tests.

## MVP priorities

The first usable release is focused on a reliable, compact general-purpose browser. Streaming-site adaptation is explicitly deferred while the core browser is completed.

1. Verify URL entry, HTTPS defaults for bare domains, search-term detection, and safe handling of unsupported schemes.
2. Verify all nine selectable search engines, their current web home pages, and provider-specific search URLs.
3. Keep the essential controls reliable: home, address/search, back, forward, reload/stop, tabs, bookmarks, and history.
4. Verify new-window links, JavaScript dialogs, persistent browsing data, and recovery after WebKit content-process termination.
5. Test the browser on iOS 12 and a current iOS release, including a physical iPhone 6 where available.

YouTube and Twitch playback, fullscreen adaptation, session restoration, downloads, privacy mode, and other secondary features are deferred until the general-purpose browser passes its own acceptance checks.

## Compatibility work

YouTube and Twitch are served by Apple's WKWebView and system WebKit. TWIN can tune its interface and site-specific behavior, but it cannot replace the WebKit engine or add codecs/browser APIs missing from an older iOS version. A successful simulator build alone does not prove streaming works; real-device playback tests are required. Twitch officially supports the latest Safari browser, so legacy iOS/WebKit support is an explicit test risk, not a guarantee. In particular, WebKit's iPhone implementation on iOS 12 does not provide Media Source Extensions (MSE); WebKit issue 200147 records the iPhone limitation. A streaming player that depends on MSE may therefore be impossible to support on iOS 12 through WKWebView alone, regardless of user-agent or layout changes.

The current legacy-WebKit policy is deliberately narrow: on iOS 12, only `youtube.com` and `www.youtube.com` are routed to `m.youtube.com`. Twitch hostnames are recognized by the compatibility layer but are not rewritten to an assumed mobile subdomain, and the browser does not spoof a newer Safari user agent. Twitch documents official browser support for the latest Safari; older iOS/WebKit behavior therefore remains an empirical test item. Rules are covered by unit tests for host matching, legacy routing, and preservation of non-target URLs.

## Build

Install Xcode and XcodeGen, then run:

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project TWINBrowser.xcodeproj -scheme TWINBrowser -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

The GitHub Actions workflow builds against both the iOS device SDK and iOS Simulator SDK, then runs the unit tests on an available iPhone simulator. A successful CI run is not proof of correct operation on a physical iPhone 6. The required physical-device browser checklist is in [the MVP device acceptance plan](docs/MVP_ACCEPTANCE_TEST_PLAN.md); YouTube and Twitch have a separate [media compatibility test plan](docs/MEDIA_COMPATIBILITY_TEST_PLAN.md).

## Compatibility limits

TWIN-Browser cannot upgrade Apple's system WebKit or guarantee that every modern website will work on iOS 12. Site-specific adaptation can help with known compatibility issues, but unsupported browser APIs, codecs, and security requirements may still prevent a site from loading.

## Licensing

The original project code and assets are proprietary. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Third-party materials remain under their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

A public GitHub repository is still publicly readable and can be downloaded. The license states the legal restrictions; it cannot technically prevent someone from copying repository contents. Use a private repository if source confidentiality is required.
