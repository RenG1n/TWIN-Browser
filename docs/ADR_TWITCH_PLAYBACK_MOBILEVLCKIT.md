# ADR: Twitch playback backend for iOS 12

- Status: Proposed; implementation blocked until the application source/Xcode project is available.
- Date: 2026-12-21

## Decision

Evaluate MobileVLCKit as the dedicated playback backend for Twitch streams on iOS 12.5.8, behind a TWIN media-player abstraction. Do not use AVPlayer in the Twitch playback path once MobileVLCKit passes device tests.

Keep the browser's ordinary web rendering independent from this native playback module. Do not replace WKWebView or the TWIN Engine.

## Why MobileVLCKit

VideoLAN describes VLCKit as a libVLC-based multimedia engine intended for media that may not be handled by QuickTime/AVFoundation and documents MobileVLCKit support from iOS 8.4 for the documented release line. This makes it a plausible iOS 12 candidate, not a guarantee of Twitch compatibility.

References:
- https://www.videolan.org/projects/vlckit/
- https://github.com/videolan/vlckit

## Required compatibility gate

Before adopting a binary or building the dependency:
1. Pin an exact MobileVLCKit version known to build with the project's Xcode/toolchain.
2. Verify its actual minimum iOS version, ARM64 device slice, and simulator/device architectures from the selected artifact.
3. Review LGPLv2.1-or-later obligations and distribution implications; record exact version and notices in THIRD_PARTY_NOTICES.md.
4. Test on a physical iPhone 6 running iOS 12.5.8.

## Twitch-specific test plan

- Obtain the stream through a supported Twitch playback flow; do not assume Helix returns media URLs.
- Never hardcode, publish, or log OAuth tokens, cookies, signed playback URLs, or authorization headers.
- Test the actual Twitch HLS master/media playlist, segment container, codecs, encryption/key method, redirects, TLS negotiation, and required request headers.
- Confirm whether the selected libVLC build can decode the exact codecs and handle the playlist features used by Twitch.
- Measure startup time, buffering, memory use, thermal load, and stability on iPhone 6.
- Test live streams and VOD separately if both are required.

## Fallback and scope

If MobileVLCKit passes the Twitch tests, use it for Twitch playback. AVPlayer may remain available for other app media paths until separately migrated; this avoids destabilizing unrelated playback. If VLC fails, use captured evidence to choose the next backend rather than adding multiple large media engines speculatively.

## Current implementation status

No source code has been changed because the public TWIN-Browser repository currently contains only the initial repository setup and no Xcode project or application source. This ADR records the proposed engineering decision and its validation requirements; it is not an implemented or tested player.
