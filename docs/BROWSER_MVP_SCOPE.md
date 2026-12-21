# Browser MVP scope and validation

## Included in the first scaffold

- Objective-C entry point and UIKit application delegate.
- A single WKWebView with system WebKit.
- Address entry and Google search fallback.
- Back, forward, reload and stop controls.
- Estimated-progress observation and navigation failure feedback.
- Web-content process termination recovery.
- iOS 12.0 deployment target and ARM64 iPhone build settings.

## Explicitly not claimed yet

- No successful Xcode CI build has been confirmed for this branch.
- No IPA has been generated or published from this branch.
- No physical iPhone 6 test has been performed.
- Google/Yandex behavior, Twitch and YouTube playback are not yet validated.
- Tabs, bookmarks, history, downloads, content blockers and per-site compatibility profiles are not implemented.

## Acceptance checks

1. GitHub Actions compiles and packages the unsigned app.
2. Install on iPhone 6 / iOS 12.5.8 using a compatible signing workflow.
3. Open HTTPS websites and perform Google/Yandex searches.
4. Verify navigation, progress, keyboard dismissal and process-termination recovery.
5. Confirm that unsupported sites fail visibly without crashing the browser.

A CI success is necessary but not sufficient. Physical-device checks remain mandatory.
