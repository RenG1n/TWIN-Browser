# TWIN-Browser

A lightweight, compatibility-aware browser for **iPhone 6 / iOS 12.5.8**.

## Project status

**Early development — not ready for installation or release.** The first Objective-C/UIKit and WKWebView scaffold is under review in [Pull Request #1](https://github.com/RenG1n/TWIN-Browser/pull/1).

No IPA will be published in GitHub Releases until the project meets its agreed quality and device-testing criteria. CI validates configuration, runs address parser and bookmark-store smoke tests, compiles the app, and verifies the app bundle; it does not package or publish IPA artifacts.

## Product direction

- Native UIKit interface written in Objective-C.
- Minimum deployment target: iOS 12.0; ARM64.
- WKWebView as the default local browsing engine.
- Minimal, Safari-like interface designed for older devices.
- Google and Yandex search, URL detection, navigation controls, loading state, and locally stored bookmarks.
- A compatibility layer based on explicit site profiles, conservative adaptations, and diagnostics.
- Remote Chromium is a future automatic fallback only when local compatibility checks show a site cannot work. It is not the default engine.
- Remote sessions must be isolated and must not receive passwords, cookies, or other credentials without clear, informed user consent.

## Current implementation

- A dedicated address parser distinguishes HTTP/HTTPS addresses from search text, supports host/port input, and rejects non-web URI schemes.
- The address/search field uses the iOS WebSearch keyboard and accessible labels; the loading control switches between Stop and Reload. The bottom navigation toolbar moves above a docked iOS keyboard with the system keyboard animation; floating keyboards do not move it.
- A local bookmark menu can save, open, and remove up to 30 HTTP/HTTPS pages. Bookmark URLs containing credentials or non-web schemes are rejected; entries remain on the device in `NSUserDefaults`.
- Browsing history records completed HTTP/HTTPS pages locally, keeps up to 100 unique URLs, and can be cleared separately without changing bookmarks, cookies, website storage, or Safari history. URLs containing common authentication or one-time secret query parameters are excluded from history.
- Private Browsing uses one shared non-persistent `WKWebsiteDataStore` for all tabs in that private session; pages visited in the session are not added to local history, new bookmarks are disabled, and ending the session discards the private tab list and temporary website data before returning to the normal tab set.
- Bare domains default to HTTPS; explicit HTTP is preserved. Invalid ports and control characters are rejected. URLs containing embedded usernames or passwords are rejected so credentials are not placed in the address bar or navigation history.
- Google and Yandex search URLs are constructed with `NSURLComponents` and `NSURLQueryItem`; colon-based operators such as `site:example.com` are preserved as search text.
- Users can request a desktop-style or mobile-style site per exact hostname. The default keeps WKWebView's native iOS user agent; a desktop-style UA is only applied after the user explicitly enables it for that host. Preferences are local and capped at 100 hostnames. A separate per-host text-size option offers 85%, 100%, 115%, 130%, and 150%; it uses the standard WebKit text-size-adjust CSS property only after the user selects a non-default size.
- Versioned site metadata is loaded once from `Compatibility/SiteProfiles.json` and cached for subsequent navigations.
- Site detection recognizes common regional Google and Yandex domains, YouTube's privacy-enhanced embed domain, and Twitch player subdomains; domain matching rejects lookalike suffixes.
- Local WKWebView capability checks run only when the user opens the ⓘ diagnostics panel, not after every page load. The report now includes core JavaScript APIs, WebGL 1/2, storage, video/inline/fullscreen/Picture-in-Picture APIs, WebRTC, MediaRecorder, HLS MIME variants, H.264/AAC/VP8/VP9 declarations, and Media Source Extensions codec checks. Storage, WebGL, and media type probes are guarded against WebKit exceptions. Empty `canPlayType` responses are shown as `Not declared`, not confused with a missing report.
- The capability report is diagnostic only. A Foundation-only compatibility signal analyzer adds cautious, site-aware warnings for missing Fetch/Promise/URLSearchParams and possible HLS/MP4/MSE playback paths on YouTube/Twitch. Its warning logic is covered by Objective-C/Foundation smoke tests. A present API does not prove a specific site works, and an absent API does not by itself prove that the page needs remote rendering. A separately saved text-size preference may apply one bounded CSS text-size adjustment after a page loads; no capability probing or general script rewriting occurs automatically.
- The supplied purple compass artwork is installed as the app's `AppIcon` asset catalog with iPhone 2x icons and the 1024×1024 App Store icon. CI checks the catalog wiring, compiled `Assets.car`, and primary icon name.
- The bottom-toolbar info button starts local WebKit capability detection only on demand and opens the current page's compatibility report and can copy it for troubleshooting. The report includes the page host, profile, iOS version, selected Web APIs, and media capability declarations; it does not include cookies, page text, or the full URL.
- Links that request a separate window are opened in the current WebView. The browser offers up to five lightweight tabs but keeps only the selected tab's WKWebView alive. Switching tabs tears down the old WebView and reloads the last safe URL; each tab's vertical scroll offset and up to 50 navigation-history URL entries are saved independently, with the vertical offset best-effort restored and clamped to the new page height. Back/Forward uses that per-tab URL history and survives tab switching and relaunch. JavaScript state, form state, horizontal scroll position, and the original WKWebView back-forward item state are not preserved. Normal-mode history never stores a protected URL: it uses a non-restorable marker and skips that marker when navigating Back/Forward. Private tab history is kept only in the temporary session.
- JavaScript alert, confirm, and prompt dialogs are presented through native UIKit alerts that identify the requesting frame's host.
- User-clicked `mailto:`, `tel:`, and `sms:` links are handed to the corresponding iOS app; script-triggered handoffs are blocked.
- Browser navigations are restricted to HTTP and HTTPS. Other custom URI schemes are blocked, except for explicit user-clicked `mailto:`, `tel`, and `sms` handoffs.
- Common network and TLS navigation failures receive readable status messages, with detailed error data retained in the diagnostic log. Manually stopping a load also clears the progress indicator immediately.
- Web-content process termination triggers one guarded automatic reload per page URL while the app is active. After an iOS memory warning, automatic recovery is paused until the user navigates or taps Reload. If WebKit stops while the app is backgrounded or inactive, recovery is deferred until the app becomes active; repeated failure leaves a manual Reload action. If iOS reports memory pressure during an active navigation, TWIN stops that load and clears the progress indicator rather than immediately starting another request. A delayed content-process termination callback from a WebView that has already been replaced (for example, when switching Private Browsing modes) is ignored.
- App lifecycle notifications are observed only for recovery coordination; leaving the app does not clear cookies, site data, or browsing state.
- A dedicated privacy menu lets the user explicitly clear all website data through `WKWebsiteDataStore`; it warns that site sign-ins may be lost, keeps the selected search engine, and does not touch Safari data. A separate confirmation-gated action clears matching website data records for the current host only, leaving other sites and local browser preferences intact.
- CI tests the profile validator, browser lifecycle, privacy, tab and download contracts, runs macOS Foundation smoke tests against the actual Objective-C address parser, site detector, bookmark/history stores, website preferences, tab store, compatibility analyzer and download manager, compiles the unsigned iOS app, and verifies the app bundle and icon assets. These checks do not replace physical iPhone 6 tests.

## Development stages

### Foundation
- [x] Create the Objective-C UIKit project.
- [x] Add the initial WKWebView browser shell.
- [x] Add basic address/search handling and navigation controls.
- [x] Add initial WebKit navigation diagnostics.
- [x] Obtain a clean CI build.
- [x] Add versioned site profile loading and JSON validation.
- [x] Add an explicit per-host desktop/mobile display preference with bounded local storage and safe hostname validation.
- [x] Add per-host text-size controls with bounded percentage options and an opt-in WebKit CSS text-size adjustment.
- [x] Add current-site website-data clearing via matching `WKWebsiteDataRecord` entries, with a separate confirmation and no global data-store wipe.
- [x] Add address parsing and Foundation smoke tests.
- [x] Add a local bookmark and history stores with URL validation, duplicate detection, and bounded storage.
- [x] Add local browsing history with URL validation, a 100-entry limit, and separate clearing.
- [x] Add a single-WebView Private Browsing mode backed by non-persistent WebKit storage, with no history recording and no new bookmark persistence.
- [x] Add Python contract tests ensuring history is recorded only after successful navigation and cleared independently from website data and bookmarks.
- [x] Add navigation contract tests for user-initiated external app handoffs, blocked custom schemes, and single-WebView handling of new-window requests.
- [x] Expand opt-in, read-only WebKit diagnostics with guarded storage and WebGL checks plus modern API availability reporting.
- [x] Pause automatic WebKit recovery after iOS memory warnings and add lifecycle contract tests.
- [x] Keep the bottom navigation toolbar accessible above the docked iOS keyboard; ignore floating keyboards.
- [x] Add a five-tab descriptor store with a single live WebView, tab switching and closing.
- [x] Keep private tab URLs in a volatile-only store and share one ephemeral WebKit data store across tabs in a private session.
- [x] Persist safe normal-tab URLs and restore the active normal tab at launch.
- [ ] Review lifecycle, layout, and memory behavior on a physical iPhone 6.

### Beta 0.1 goals
1. Keep the iOS project and build validation clean.
2. Finish robust address parsing and selectable Google/Yandex search.
3. Refine the interface for the iPhone 6 screen.
4. Improve WebKit diagnostics and web-content process recovery.
5. Add conservative site detection and profile-loader coverage.
6. Verify Google, Yandex, and ordinary websites on a physical iPhone 6 running iOS 12.5.8.

### Later stages
- Site-specific compatibility adaptations backed by reproducible failures and tests.
- Full tab/session behavior, including JavaScript/form state restoration and richer back/forward handling for redirects and in-page navigation, plus memory-pressure validation on a 1 GB device.
- Privacy and permission controls.
- Isolated remote Chromium fallback service, including explicit privacy controls and a clear indication when remote browsing is active.

## Compatibility limits

TWIN-Browser cannot upgrade Apple's system WebKit or guarantee that every modern website will work on iOS 12. Site-specific adaptation can help with known compatibility issues, but unsupported browser APIs, codecs, and security requirements may still prevent a site from loading. Capability detection is evidence for diagnostics, not a universal compatibility verdict. Remote fallback requires a separately operated service and will not be enabled until its security, privacy, and performance design is reviewed.

## Build and testing

The project uses Xcode and GitHub Actions. CI validates JSON profiles, executes Foundation-based tests for the Objective-C address parser, site detector, and local bookmark store, runs Python contract checks and Foundation smoke tests for the per-host display-preference store, builds the iOS app for a generic iOS device without code signing, and checks that the profile JSON is bundled. A successful CI build is not proof of correct operation on a physical iPhone 6. Physical testing on iOS 12.5.8 remains mandatory before any release decision.

Before recording device results, follow the repeatable [iPhone 6 / iOS 12.5.8 validation matrix](docs/IOS12_DEVICE_VALIDATION.md). It separates Safari baseline failures from TWIN-specific failures and records actual device evidence.

Manual device checks should cover:
- `example.com` and `https://example.com` open as addresses.
- `localhost:8080` opens as a host and port.
- `old safari compatibility` becomes a search query.
- `javascript:alert(1)` and `file:///etc/passwd` are rejected.

## Licensing

The original project code and assets are proprietary. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Third-party materials remain under their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

A public GitHub repository is still publicly readable and can be downloaded. The license states legal restrictions; it cannot technically prevent someone from copying repository contents. Use a private repository if source confidentiality is required.


## Native page tools
- Add an iOS share sheet for the current validated HTTP/HTTPS page, sharing its title and URL only after checking for known authentication and one-time secret parameters.
- Add user-triggered find-on-page using WebKit's built-in `window.find`; search text is JSON-serialized before JavaScript interpolation. Unsupported pages and no-match results are reported without injecting DOM wrappers or changing page markup.
- Add device checks for sharing, match navigation, no-match status, and unsupported pages.


## URL privacy hardening
- Reject known authentication and session parameter names in query strings and URL fragments before saving bookmarks or local history, and refuse to share such URLs through the system share sheet. Normal non-sensitive page fragments remain available.
- Add contract checks for fragment credential filtering in both local stores.


## Safe sharing
- The browser validates share targets separately from ordinary navigation. HTTP/HTTPS URLs with known authentication, session, or one-time parameters in their query or fragment are not sent to the iOS share sheet. Ordinary page queries and fragments remain shareable.
- Objective-C Foundation smoke tests cover OAuth query tokens, callback codes, fragment tokens, and normal shareable page URLs.


## Unsupported file responses
- If iOS 12 WebKit reports that a main-frame response cannot be displayed, TWIN cancels the navigation and explains the limitation instead of leaving a blank or stuck page.
- For direct, user-tapped GET links that WKWebView cannot preview, TWIN offers a bounded in-app download (public HTTP/HTTPS file, up to 25 MB) or explicit Safari handoff. The in-app downloader uses a cookie-free, credential-free ephemeral URLSession, validates up to five redirects, and removes temporary files after the share sheet closes. An active transfer can be canceled from the browser menu. Form submissions and script-initiated responses do not qualify; downloads and external handoff are disabled in Private Browsing.

## Single-page application history

- The browser installs a main-frame-only, document-start WebKit bridge that observes URL changes made through `history.pushState`, `history.replaceState`, `popstate`, and fragment navigation. The bridge sends only an event type; native code reads the active WebView's actual HTTP/HTTPS URL.
- SPA route changes now update the address field, active tab title/URL, and per-tab Back/Forward cursor. The same URL privacy rules apply: sensitive routes are represented by a non-restorable marker in normal tabs and remain in memory only during Private Browsing.
- This is URL-history synchronization, not full JavaScript or form-state preservation. Routes that reuse an identical URL with different application state cannot be distinguished by a URL-only history store.
- When the currently active WebView's native back/forward list contains the exact URL-history target, TWIN uses WebKit's live traversal instead of reloading the URL, preserving the current document and its JavaScript state where WebKit supports it. After a tab has been recreated from its saved descriptor, the live list may not contain the previous route, so the browser safely reloads the stored URL instead.

## Private Browsing
- When the app resigns active during a private session, an opaque privacy screen covers the browser window to keep page content out of the app switcher snapshot. The cover is removed when TWIN becomes active again.
- User-clicked `mailto:`, `tel:`, and `sms:` handoffs are blocked while a private session is active, preventing private-page context from being passed to another app.
- Starting or ending Private Browsing requires confirmation because it recreates the active WebView and may discard unsaved form state.
- The private session uses `WKWebsiteDataStore nonPersistentDataStore`; local browsing history is not written and bookmark creation is disabled. Ending the session releases the temporary WebView and opens the current page in the normal persistent WebKit store.
- The browser menu also hides normal bookmarks and history actions while Private Browsing is active, preventing accidental edits to persistent browser data from a temporary session.
- The browser can hand the current page off to Safari from an explicit menu action. The action is hidden in Private Browsing and applies the same authentication/session URL checks as sharing, so secret-bearing URLs are not sent outside TWIN.
- A user-triggered Copy page address action writes only validated HTTP/HTTPS URLs to the system clipboard. It is hidden in Private Browsing and rechecks the URL before copying, rejecting known authentication/session and one-time secret parameters.
- Website-data clearing targets the active WebView's data store, so the clear actions operate on the temporary store while Private Browsing is active instead of accidentally clearing the normal browser store.


## Runtime video diagnostics — 2026-12-20

- Extend the explicit, opt-in compatibility report with a one-time snapshot of HTML video elements visible in the top-level document: count, selected element ready/network state, media error code, pause/end state, decoded dimensions, whether playback time advanced, muted state, and autoplay attribute.
- The probe never reads src/currentSrc, media URLs, cookies, page text, or credentials and never calls play, pause, or load.
- The report explicitly notes that players inside iframes or shadow roots may not be visible. A zero count is not treated as proof that no player exists.
- Foundation smoke tests cover an absent visible video element, an element with no media data, and an active decode error. Python contract tests enforce the read-only and no-media-URL boundary.
- Runtime values are a single instant snapshot, not a continuous monitor and not proof of overall site compatibility. Physical iPhone 6 / iOS 12.5.8 playback validation remains required.
