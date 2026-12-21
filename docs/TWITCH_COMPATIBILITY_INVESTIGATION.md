# Twitch compatibility investigation for iOS 12.5.8

Status: investigation plan; no application or engine source has been audited yet.

## Repository baseline

The current repository README describes an initial setup and explicitly says that application source and the first build workflow have not yet been added. Searches of the default branch did not find an Xcode project, UIKit source, WKWebView implementation, AVPlayer/HLS implementation, TLS/network code, or Twitch API integration.

This document therefore records a verification plan, not a claim that any implementation has been changed or tested.

## Goal

Determine the actual failure point for Twitch on iPhone 6 / iOS 12.5.8, while preserving the existing TWIN Engine and keeping the minimum OS target.

## Important corrections

- TLS 1.3 cannot be enabled on iOS 12 merely by setting a TLS minimum-version option. Treat TLS 1.2 as the baseline to test; record negotiated protocol and trust failures.
- Twitch Helix is for Twitch data APIs (channels, users, streams, etc.). It does not itself provide a general replacement for the video playback pipeline.
- OAuth credentials must not embed a confidential client secret in the IPA. Choose the supported public-client flow (for example Authorization Code with PKCE) and follow Twitch's current registration requirements.
- HLS compatibility must be established from actual master/media playlists, segment formats, codecs, encryption/key method, and AVPlayer error logs. Do not assume that requesting MPEG-TS is possible unless Twitch's current playback interface supports it.
- A modern Amazon IVS SDK must not be assumed compatible with iOS 12. Verify the exact SDK version's deployment target before considering it; IVS is not automatically a generic Twitch player.
- WKWebView on iOS 12 uses the system WebKit and cannot be upgraded independently by an app. Site adaptation cannot add missing browser APIs or codecs.

## Diagnostic sequence

1. Reproduce on a physical iPhone 6 running iOS 12.5.8 and capture the exact screen/error.
2. Establish whether the failure occurs during DNS/TLS, page navigation, Twitch authentication, API calls, playback manifest retrieval, segment retrieval, or decoding.
3. For network requests, record host, status code, timing, TLS version/cipher where available, and sanitized error details. Never log access tokens, cookies, authorization headers, or signed playback URLs.
4. For WebKit, capture navigation failures, JavaScript console messages where available, process termination, and user-agent. Compare with a current desktop browser only to identify site-side changes.
5. For Helix, verify app registration, client ID, token flow, scopes, and required headers. Test a minimal read-only endpoint before implementing UI.
6. For playback, capture the playlist and AVPlayerItem error/log events with all secrets and signed query parameters redacted. Identify codecs and segment/container details before choosing a fallback.
7. Test a minimal HLS sample with the same codecs/container on iOS 12 to separate Twitch-specific restrictions from platform decoder limitations.

## Proposed separation of responsibilities

- TWIN Engine: shared compatibility and networking primitives that are already present; do not rewrite without source-level evidence.
- Twitch API adapter: Helix/OAuth and structured channel/stream metadata.
- Twitch web adapter: site-specific navigation and rendering compatibility, only where supported by iOS 12 WebKit.
- Media adapter: manifest/segment diagnostics and AVPlayer integration (or a legally and technically viable alternative), isolated from the browser UI.

## Acceptance criteria

- The app launches on iOS 12.5.8 and retains core browser navigation.
- Google and Yandex navigation remain functional.
- Twitch page loading and Twitch API data retrieval are tested separately.
- Playback success is demonstrated on the physical target device, not inferred from a simulator or CI build.
- Logs contain enough information to diagnose failures but no credentials or private playback URLs.
- Any third-party dependency is checked for iOS 12 support and recorded in THIRD_PARTY_NOTICES.md.

## Required inputs to proceed with implementation

The actual TWIN Engine repository/source (if separate from TWIN-Browser), the current app source/Xcode project, and a reproducible description or screenshot of the Twitch failure on the target device.
