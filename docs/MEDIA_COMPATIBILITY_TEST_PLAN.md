# TWIN Browser media compatibility test plan

This plan is required before claiming YouTube or Twitch playback support. Simulator compilation and JavaScript capability detection are not substitutes for playback tests on physical devices.

## Devices

- iPhone 6 running iOS 12.5.8 (legacy target).
- A current iPhone running a current supported iOS release.

Record the exact device model, iOS version, network type, and test date.

## On-device WebKit capability report

1. Open TWIN Browser.
2. Open the tab menu and choose **Check Media Support**.
3. Record Media Source Extensions, Managed Media Source, Native HLS, MP4, and iOS version.
4. Repeat on each test device.

Do not infer that a site will work solely from a positive capability result.

## YouTube

For both devices:

1. Open `https://m.youtube.com`.
2. Open a public video.
3. Start playback with a direct user tap.
4. Verify pause/resume, seek, volume, and orientation behavior.
5. Enter and exit fullscreen.
6. Navigate back and forward, then reload.
7. Repeat with a second video and a live stream if available.

Record whether the page loads, whether playback starts, whether audio/video remain synchronized, and any visible error.

## Twitch

For both devices:

1. Open `https://www.twitch.tv`.
2. Open a public live channel.
3. Start playback with a direct user tap.
4. Verify pause/resume, quality selection if offered, and fullscreen.
5. Reload the channel and repeat.
6. Record whether the player reports an unsupported browser or fails to initialize.

Do not substitute guessed subdomains, spoof a newer Safari user agent, or extract private playback URLs as a workaround. Twitch behavior must be tested with its actual supported website/player.

## Pass criteria

A platform is not marked supported until its page loads and video or live playback works on the physical device, player controls respond, fullscreen enters/exits correctly, and no repeatable crash occurs. Record failures separately by iOS version; a pass on current iOS does not imply a pass on iOS 12.
