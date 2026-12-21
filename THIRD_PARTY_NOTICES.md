# Third-party notices

This project is proprietary. The TWIN-Browser license applies only to original
project material and does not replace the licenses of third-party components.

## Candidate dependency: MobileVLCKit (not yet bundled)

- Project: VideoLAN VLCKit / MobileVLCKit
- Upstream: https://code.videolan.org/videolan/VLCKit
- Public mirror: https://github.com/videolan/vlckit
- License: LGPL-2.1-or-later, according to VideoLAN's VLCKit project documentation.
- Intended use: optional native Twitch playback backend, subject to iOS 12.5.8 device testing.
- Exact version: NOT SELECTED.
- Binary/source included in this repository: NO.
- Modifications: NONE.
- Status: evaluation candidate only; do not treat as an approved or shipped dependency.

Before distribution, the project must pin the exact MobileVLCKit release and its
transitive libVLC/dependency set, include the applicable license texts and
copyright notices, provide the corresponding source and any modifications as
required by the applicable LGPL terms, and ensure users retain the rights
required by that license. The distribution method (dynamic/static/framework
linking and any changes to the library) must be reviewed against the exact
license and applicable law. Obtain qualified legal review before shipping.

VideoLAN describes VLCKit as LGPLv2.1-or-later and documents MobileVLCKit for
iOS 8.4+ in its published project documentation. This is a compatibility
starting point only: the exact selected artifact must still be checked for
deployment target, ARM64 device support, toolchain compatibility, and runtime
behavior on iPhone 6 / iOS 12.5.8.

## Dependency intake requirements

Before adding any library, framework, font, icon set, image, or other external
material, record:
- name and exact version;
- source URL;
- license identifier and a copy/link to its license text;
- files or components used;
- any required attribution, notices, and source-distribution obligations.

The proprietary project license does not apply to third-party materials.
