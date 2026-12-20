# iPhone 6 / iOS 12.5.8 device validation

This matrix is the release gate for the first local-WebKit build. CI and simulator results do not replace these checks. **Do not mark a row as passed without testing it on a physical iPhone 6 running iOS 12.5.8.**

## Test record

Record one complete run per device and network:

- Device: iPhone 6 (A1549 / A1586 / A1589; record exact model)
- iOS version: 12.5.8
- TWIN Browser commit:
- TWIN Browser build number:
- Test date:
- Network: Wi-Fi / mobile hotspot; provider or router model if known
- Available storage before test:
- Battery level and Low Power Mode:
- Tester:

Do not include passwords, cookies, account recovery links, or private browsing URLs in screenshots or logs.

## A. Baseline comparison

Use the same Wi-Fi network and the same public page in both Safari and TWIN Browser. Record whether each page loads, whether interaction works, and any visible error.

| Test | Safari baseline | TWIN Browser | Evidence / notes |
|---|---|---|---|
| Google home page | ☐ Pass ☐ Fail | ☐ Pass ☐ Fail | |
| Google search results | ☐ Pass ☐ Fail | ☐ Pass ☐ Fail | |
| Yandex home page | ☐ Pass ☐ Fail | ☐ Pass ☐ Fail | |
| Yandex search results | ☐ Pass ☐ Fail | ☐ Pass ☐ Fail | |
| Ordinary lightweight HTTPS site | ☐ Pass ☐ Fail | ☐ Pass ☐ Fail | |
| Site with a modern, script-heavy page | ☐ Pass ☐ Fail | ☐ Pass ☐ Fail | |

If Safari also fails, classify the result as a possible site, network, TLS, or system-WebKit limitation. Do not label it a TWIN regression without further evidence.

## B. Navigation and input

- [ ] Bare domain opens using HTTPS.
- [ ] Explicit HTTP URL stays HTTP.
- [ ] Host with a port is parsed correctly.
- [ ] Search text is sent to the selected Google or Yandex engine.
- [ ] Back, forward, reload, and stop controls behave correctly.
- [ ] A link requesting a new window opens in the current WebView.
- [ ] Non-web schemes are blocked unless the user explicitly taps a supported mail, phone, or SMS link.
- [ ] A URL containing embedded username/password is rejected.

## C. Display settings

- [ ] Switch one hostname to desktop mode, reload, and confirm the preference does not affect a different hostname.
- [ ] Return that hostname to mobile mode and confirm the native iOS user agent is restored.
- [ ] Change text size to 85%, 115%, and 150%; confirm the setting applies only to the current hostname.
- [ ] Return text size to 100% and confirm the page restores its normal text scaling.

## D. Page tools

- [ ] Copy an ordinary HTTPS page address from the browser menu; confirm the exact URL is copied.
- [ ] Confirm Copy page address is hidden in Private Browsing and cannot be invoked to copy a private URL.
- [ ] Open a URL containing a dummy authentication/session parameter; confirm copying is unavailable or blocked and no sensitive value reaches the clipboard.
- [ ] Share an ordinary HTTPS page through the native iOS share sheet and confirm the title and URL are correct.
- [ ] Open a test URL containing a dummy `access_token` or `code` query parameter; confirm sharing is blocked and no share sheet appears.
- [ ] Open a test URL with a dummy `refresh_token` fragment parameter; confirm sharing is blocked.
- [ ] Confirm ordinary non-sensitive query parameters and fragments remain shareable.
- [ ] Follow a direct user-tapped GET link to a response type that WKWebView cannot display; confirm TWIN offers Download in TWIN and Open in Safari after explicit choice.
- [ ] Open ordinary pages whose responses have no `Content-Disposition` header; confirm they load normally.
- [ ] Follow a direct user-tapped GET link returning a normally renderable MIME type with `Content-Disposition: attachment`; confirm TWIN offers the file-download flow.
- [ ] Test `Content-Disposition: inline; filename="attachment.txt"`; confirm the filename does not trigger attachment handling.
- [ ] Download a public file below 25 MB; confirm the share sheet opens with the correct filename and that Save to Files can consume the file.
- [ ] Try a file over 25 MB and confirm the download is canceled with a clear message.
- [ ] Test a redirect chain with five safe redirects and then one with more than five redirects; confirm the latter is blocked.
- [ ] Try a redirect containing an authentication or session token; confirm it is blocked.
- [ ] Confirm the download does not reuse WKWebView cookies or saved credentials; an authenticated file link may need to be opened in Safari instead.
- [ ] Cancel the share sheet and confirm TWIN removes the temporary download file.
- [ ] Start a download, cancel it from the browser menu, and confirm the transfer stops.
- [ ] Start a download and enable Private Browsing; confirm the download is canceled and the file is not shared.
- [ ] Confirm form submissions, POST requests and script-initiated downloads do not show the in-app download action.
- [ ] Confirm Safari fallback is offered only for a direct, user-tapped GET link; form submissions and script-initiated downloads must not be handed off automatically.
- [ ] Repeat with a sensitive authentication/query URL and in Private Browsing; confirm Safari handoff is unavailable in both cases.
- [ ] In normal mode, open a safe HTTPS page in Safari using the browser menu.
- [ ] Confirm the Safari handoff action is hidden in Private Browsing.
- [ ] Confirm the native Share page action is hidden in Private Browsing so the current URL is not offered to external apps.
- [ ] Confirm URLs containing dummy authentication parameters are not offered to Safari.
- [ ] Find a word near the top and bottom of a long page; confirm the next match scrolls into view.
- [ ] Search for a missing word and confirm a clear no-match status.
- [ ] Try a page without `window.find` and confirm the browser reports unsupported without changing page content.

## E. Browser data and privacy

Use non-sensitive test pages and accounts.

- [ ] Bookmark a page, close and relaunch the app, then open the bookmark.
- [ ] Remove a bookmark and confirm it is gone.
- [ ] Visit two pages, open history, and open a history entry.
- [ ] Clear browsing history and confirm bookmarks remain.
- [ ] Clear website data after reading the confirmation; verify the page can be reloaded and that the Google/Yandex preference remains.
- [ ] Start Private Browsing; confirm the page reloads into a fresh session and the status line marks it as Private.
- [ ] While Private Browsing is active, switch to the app switcher or background TWIN; confirm the private page is covered by the privacy screen and is visible again only after returning.
- [ ] While Private Browsing is active, tap test `mailto:`, `tel:`, and `sms:` links; confirm TWIN blocks the handoff to other apps.
- [ ] Visit pages in Private Browsing; confirm they are not added to local history and saving a new bookmark is blocked.
- [ ] While private mode is active, confirm bookmark/history view, remove, and clear actions are absent from the browser menu.
- [ ] Sign into a test site in normal browsing, then enter Private Browsing; confirm the normal session's cookies are not available in the private session.
- [ ] End Private Browsing; confirm the normal browser session still has its original website data and that the private session has been discarded.
- [ ] Confirm the page automatically reopened when ending Private Browsing is not added as a new entry to normal browsing history.
- [ ] Start another private session and confirm data from the previous private session is not present.
- [ ] Clear website data while Private Browsing is active; confirm the normal persistent browsing store is not affected.
- [ ] Confirm clearing TWIN website data does not claim to clear Safari data.

## F. Lifecycle and memory pressure

- [ ] Load a page, background the app, return, and confirm the page remains usable.
- [ ] With a page loading, background and foreground the app; check for stuck progress UI.
- [ ] Lock the device and return to the app.
- [ ] Open and close the keyboard repeatedly; confirm the toolbar does not cover the page or become unreachable.
- [ ] Use a long page and scroll for several minutes; watch for crashes, blank rendering, or repeated reloads.
- [ ] If iOS terminates the WebContent process, verify there is at most one automatic recovery attempt for the current URL.
- [ ] After a memory warning, verify automatic recovery pauses and manual Reload remains available.
- [ ] Trigger a memory warning while a page is loading; verify the active load stops, the progress indicator clears, and TWIN does not immediately reload.
- [ ] Switch between normal and Private Browsing, then verify a delayed callback from the replaced WebView cannot trigger a reload or change the active page.
- [ ] Record app and WebContent memory observations separately where Instruments or other trusted tooling makes that possible. Do not infer WebContent memory from the app process alone.


## H. Tabs and session restoration

The current tab implementation intentionally keeps only one live WKWebView. Switching tabs reloads the saved safe URL and restores URL-based Back/Forward history plus an approximate vertical scroll offset. It does not preserve in-page JavaScript state or form contents. URL changes made by single-page apps are synchronized when they use pushState, replaceState, popstate, or fragment navigation.

- [ ] Open a second tab and confirm it starts as a blank page without replacing the first tab's saved URL.
- [ ] Switch back and forth between two normal tabs; confirm each restores its saved URL, title, Back/Forward history, and vertical scroll offset.
- [ ] In tab A, visit three safe pages; confirm Back and Forward move through that tab's sequence.
- [ ] In tab B, visit two different pages; confirm tab B's Back/Forward sequence is independent of tab A.
- [ ] Switch between tabs repeatedly; confirm each tab restores its own current history index and Back/Forward availability.
- [ ] In tab A, go Back and then open a new page; confirm the old Forward branch is discarded only for tab A.
- [ ] Navigate to a dummy URL containing `access_token` or `code`; confirm the token value is not present in the persistent tab history and Back returns to the previous safe page.
- [ ] After backing away from a protected URL, confirm Forward does not restore that protected URL in normal browsing.
- [ ] Visit more than 50 distinct safe pages in one tab; confirm the oldest tab-history entries are dropped and Back stops at the oldest retained entry.
- [ ] Repeat Back/Forward in Private Browsing with a dummy test token; confirm it works within the current private session and that the URL/history disappears after ending the session.
- [ ] Interrupt a Back/Forward load by starting a new address navigation or switching tabs; confirm the history index remains aligned with the page that is still visible.
- [ ] Scroll each tab to a different vertical position, switch away and back, and confirm the approximate scroll position is restored.
- [ ] Relaunch after scrolling a normal tab and confirm the position is restored or safely clamped if the page height changed.
- [ ] Repeat scroll restoration with a private tab; confirm the position exists only during that private session.
- [ ] Open a test SPA that calls `history.pushState`; confirm the address field, tab metadata, and Back/Forward buttons reflect the new route.
- [ ] Test `history.replaceState`; confirm the current route is replaced rather than adding a second Back entry.
- [ ] Use the browser Back/Forward buttons on a live SPA tab; when the target exists in the WebKit back/forward list, confirm navigation stays in the same document and does not reload the route.
- [ ] Switch away from the SPA tab and return, then use Back; confirm the browser falls back to loading the saved URL when the recreated WebView no longer has the earlier live history item.
- [ ] Use Back/Forward gestures on a page that changes routes with `popstate`; confirm the per-tab history cursor follows the current URL.
- [ ] Click an in-page fragment link and confirm the URL and Back/Forward state update.
- [ ] Repeat SPA route changes with a dummy `access_token` query or fragment; confirm the value is absent from normal persistent tab history and remains only in the volatile private session.
- [ ] Switch away from an SPA tab and return; confirm its last safe route and URL-based history are restored, while unsaved application state is not assumed to survive.

- [ ] Open five tabs and confirm the New Tab action is unavailable or the browser explains the five-tab limit.
- [ ] Close the active tab and confirm another remaining tab becomes active.
- [ ] Close the final tab and confirm one clean blank tab remains.
- [ ] Background and relaunch TWIN; confirm the selected normal tab is restored.
- [ ] Persist an ordinary URL with a harmless query parameter; confirm it can be restored.
- [ ] Open a dummy URL containing `access_token`, `refresh_token`, or `code`; confirm that value is not written into the persistent tab store and is not restored after relaunch.
- [ ] Start Private Browsing, sign into a non-sensitive test account in one private tab, create another private tab, and confirm the shared private session behaves consistently across tabs.
- [ ] Confirm private tab switching keeps the temporary session's test-site login while the session is active.
- [ ] End Private Browsing; confirm private tabs and their temporary website data are discarded and the previous normal tab is restored.
- [ ] Start a new private session and confirm no private tab URL or test-site login from the previous private session returns.
- [ ] Confirm switching tabs leaves no more than one live WKWebView attached to the browser controller.
- [ ] Record app and WebContent memory observations on the iPhone 6; do not infer performance from CI alone.

## G. Diagnostics

- [ ] Open a fully loaded page and request the ⓘ report.
- [ ] Review the video/streaming section: HLS MIME variants, MP4 H.264 baseline/high, AAC, WebM VP8/VP9, MSE codecs, inline playback, WebRTC, and PiP.
- [ ] Compare the capability declarations with actual playback of known-good HLS and MP4 test streams; do not mark a codec as working based on `canPlayType` or `MediaSource.isTypeSupported` alone.
- [ ] Confirm the report names the current host and site profile.
- [ ] Copy the report and confirm it contains no full URL, page text, cookies, or credentials.
- [ ] Navigate to another page while diagnostics are running; confirm stale results are not shown for the new page.
- [ ] Confirm normal navigation does not run the diagnostic probe automatically.
- [ ] On a YouTube page, open the player and request diagnostics; record video count, readyState, networkState, error code, dimensions, and playback-advanced state.
- [ ] Repeat on a Twitch live channel after the player has settled; capture diagnostics once before pressing Play and once after playback has visibly advanced.
- [ ] If the report finds zero top-level video elements, inspect whether the player is hosted in an iframe or shadow root; do not conclude that the site has no video element.
- [ ] Confirm the copied report contains no media source URL, src/currentSrc, cookies, page text, or credentials.
- [ ] Confirm the snapshot is one-time and does not change player state, start, pause, or reload media.
- [ ] Review the report's potential-limitation section and confirm its wording describes API signals, not a pass/fail compatibility verdict.
- [ ] Compare any warning with actual site behavior and record whether it was a real blocker, a false positive, or inconclusive.

## Result and release gate

A test run is complete only when every applicable row is marked Pass or Fail and evidence is recorded for failures. A release candidate must have:

1. No reproducible crash in the navigation, privacy, and lifecycle checks.
2. No credentials or sensitive query values in the copied diagnostics report or local history.
3. Google, Yandex, and at least one ordinary HTTPS site tested in both Safari and TWIN on the same device/network.
4. Every failure classified as TWIN-specific, Safari baseline, network-dependent, or inconclusive.
5. No claim of site compatibility based solely on a capability-probe result.

If any test was not performed, mark it **Not tested**. Do not convert an untested item into a pass.
