# TWIN Browser MVP device acceptance plan

This checklist covers the first usable browser release. Complete it on physical hardware; simulator builds and unit tests do not replace device acceptance.

## Test record

Record these fields for every test session:

- Build commit SHA:
- Device model:
- iOS version:
- Test date:
- Network type:
- Tester:
- Result for each section: Pass / Fail / Blocked, with notes.

Required device coverage:

- iPhone 6 running iOS 12.5.8.
- A current iPhone running a current supported iOS version.

Do not mark one platform as supported based on results from the other.

## 1. Startup and layout

- [ ] App launches to the selected search engine's home page.
- [ ] Address bar, Home control, and search-engine picker are visible and tappable.
- [ ] All eight bottom-toolbar controls are visible and usable in portrait.
- [ ] Rotate to landscape and confirm the web view and controls remain usable.
- [ ] Return to portrait without losing the current page.
- [ ] Test taps near the edges of each toolbar control.

## 2. Address bar and search

Repeat with Google, Bing, DuckDuckGo, Brave, Ecosia, Yandex, Startpage, Qwant, and Yahoo:

- [ ] Choosing a search engine updates the visible selection.
- [ ] Entering a multi-word query opens that engine's results.
- [ ] Punctuation in a query remains part of the search term.
- [ ] Entering a bare domain opens it using HTTPS.
- [ ] Entering an explicit HTTP or HTTPS URL preserves its scheme.
- [ ] A plain HTTP website can load in WKWebView, while HTTPS websites continue to use normal system certificate validation.
- [ ] Localhost and .local destinations can be reached when the device is connected to the appropriate local network.
- [ ] On a physical iOS 14+ device, verify local-hostname access and any system local-network permission explanation; confirm ordinary public websites still work if local access is denied.
- [ ] Home opens the currently selected search engine.
- [ ] The chosen search engine remains selected after relaunch.

## 3. Navigation

- [ ] Back moves to the previous page when available.
- [ ] Forward returns to the next page when available.
- [ ] Reload restarts the current page.
- [ ] Stop cancels a page that is still loading.
- [ ] The address bar follows redirects and normal navigation.
- [ ] Navigation buttons reflect the active tab's history.
- [ ] Invalid or unsupported URL schemes do not open inside the browser.
- [ ] Phone, SMS, email, and FaceTime links are handed to iOS where available.

## 4. Tabs and website dialogs

- [ ] New Tab creates a tab at the selected search engine's home page.
- [ ] Switching tabs restores the correct page and address.
- [ ] A link with `target="_blank"` opens a new tab.
- [ ] A page calling `window.close()` closes its tab.
- [ ] Closing the active tab selects a remaining tab.
- [ ] Closing the only tab returns it to the home page.
- [ ] JavaScript `alert`, `confirm`, and `prompt` show native dialogs and return the user's choice to the page.
- [ ] Switch away from a loading tab and back; confirm its loading state is correct.
- [ ] Where reproducible, force WebKit content-process reclamation and confirm the affected tab reloads rather than remaining blank.

## 5. Bookmarks and history

- [ ] Save a bookmark with a custom title.
- [ ] Open the saved bookmark.
- [ ] Save the same URL again and confirm it is updated rather than duplicated.
- [ ] Remove a bookmark and confirm the list refreshes.
- [ ] Visit multiple pages and confirm newest history entries appear first.
- [ ] Clear history, confirm the destructive action, and verify history is empty.
- [ ] Cancel the clear-history confirmation and verify entries remain.
- [ ] Confirm clearing history does not remove bookmarks.
- [ ] Relaunch the app and confirm bookmarks and history persist.

## Deferred: YouTube and Twitch

Streaming-site adaptation is outside the current general-purpose browser milestone. Track those checks separately in [the dedicated media compatibility plan](MEDIA_COMPATIBILITY_TEST_PLAN.md); do not treat them as completed or as release blockers for the browser-only milestone.

## Release gate

The browser-only MVP implementation milestone is complete when CI passes the latest branch commit with Debug and Release builds for simulator and device SDKs, plus simulator unit tests. These checks passed for commit `f35943355b93a2a08ac6685807f34f6e08063bad`.

The following checks remain release/distribution steps and are excluded from implementation completion percentage:

- [ ] Navigation, all search providers, tabs, bookmarks, and history pass on a physical current iPhone and an iOS 12 device where available.
- [ ] The browser has no unresolved repeatable crash, navigation dead-end, or data-loss bug.
- [ ] The release version, license notices, and release notes are reviewed.

YouTube and Twitch are not part of this browser-only milestone and must not be used to hold up or inflate its completion score. Track their compatibility separately when this milestone is complete. Do not publish an IPA or create a release while any mandatory browser release-gate item remains unchecked.
