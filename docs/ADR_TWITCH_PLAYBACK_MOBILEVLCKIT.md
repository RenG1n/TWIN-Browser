# ADR: Twitch playback and MobileVLCKit on iOS 12

- Status: Superseded for Twitch playback; MobileVLCKit is not an approved Twitch backend without prior written permission from Twitch.
- Date: 2026-12-21

## Decision

Do not integrate MobileVLCKit to play Twitch live streams or VODs unless Twitch first grants explicit written permission for a third-party player.

Twitch's Developer Services Agreement requires Twitch video content to use Twitch's embeddable player and prohibits displaying that content through another player or system without prior written permission. This requirement takes precedence over the technical possibility of decoding an HLS stream.

Official references:
- https://legal.twitch.com/legal/developer-agreement
- https://dev.twitch.tv/docs/embed/
- https://dev.twitch.tv/docs/embed/video-and-clips/

## Correct Twitch playback path

For Twitch video, TWIN must use:
1. Twitch's official JavaScript Embed API, with the required parent domain and embed dimensions; or
2. Twitch's official direct iframe embed as a fallback.

Do not scrape private playback endpoints, reverse-engineer undocumented GraphQL calls, extract signed HLS URLs, or route Twitch media into AVPlayer/MobileVLCKit.

The public Twitch Helix API supplies stream and VOD metadata; it is not a documented source of supported direct HLS playback URLs for third-party players.

## Existing TWIN Engine boundary

The separate TWIN repository already contains a native AVFoundation playback engine for explicitly authorized non-Twitch HLS sources. Its source-routing layer rejects Twitch media/CDN hosts. Preserve this boundary.

The browser's ordinary web rendering and TWIN Engine must remain separate from the official Twitch Embed path. Do not replace WKWebView or the TWIN Engine to solve Twitch compatibility.

## What to validate on iPhone 6 / iOS 12.5.8

- Hosted wrapper loads over HTTPS and supplies the correct Twitch parent domain.
- Official Embed SDK reaches its READY state.
- A user tap starts playback.
- Both picture and audio play continuously for at least 60 seconds.
- Pause/resume, rotation and fullscreen behave as supported by iOS 12 WebKit.
- SDK failure and iframe fallback are reported distinctly; iframe document load alone is not playback success.
- Memory use and WebKit process stability are acceptable on iPhone 6.

Twitch's current supported-browser guidance does not list the legacy iOS 12 Safari/WebKit as a supported browser. This does not prove that the official Embed cannot work, but it means compatibility must be established by physical-device testing and must not be promised in advance.

## MobileVLCKit scope

MobileVLCKit may be evaluated only for local, user-owned media or a separate HLS source for which the user has playback rights and the source licence permits third-party playback. Before adding it, pin an exact release and verify its deployment target, ARM64 slice, Xcode compatibility, memory footprint and LGPL obligations.

It must not be used for Twitch content unless written permission is obtained from Twitch.

## Implementation status

This document records a corrected architecture decision. It does not claim that a player has been integrated or tested. The TWIN-Browser repository still needs its application source and Xcode project before a browser-side implementation can be built.
