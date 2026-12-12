# `about:preferences` build investigation

## Scope

This is an isolated investigation branch based on `normal`. It does not change the shipping iOS build.

## Findings

- Reynard pins Firefox source through `engine/release.txt` to `FIREFOX_161_0_1_RELEASE`.
- `tools/development/build-gecko.sh` configures `--enable-application=mobile/ios` and an `aarch64-apple-ios` target.
- Firefox's iOS app entry point (`mobile/ios/app.mozbuild`) includes `toolkit/toolkit.mozbuild` and `/mobile/ios`; it does not include `/browser`.
- The desktop Firefox frontend is built from `browser/`. The browser application build entry point includes `/browser`, while the iOS entry point does not.
- `browser/components/preferences/jar.mn` packages the preferences page and its scripts/resources.
- `browser/components/about/components.conf` registers the `about:preferences` about-page handler.
- The preferences page is therefore absent from the selected iOS build graph, rather than being disabled by a Reynard runtime preference.
- Reynard's Xcode project is iOS-only: its targets use UIKit, iOS SDKs and iOS deployment settings. The GeckoView framework is embedded in that iOS app. There is no existing macOS desktop app target.

## Why not just add all of desktop Firefox?

The preferences frontend is not a standalone HTML file. It is a browser-chrome page with a large dependency surface: browser chrome resources, localization, settings modules, dialogs, services and platform-specific controls. Pulling in all of `/browser` would bring in much more than the settings page and would encounter assumptions/configuration intended for a desktop Firefox application. A successful compile would not by itself prove that the UI is functional or appropriate on iOS.

## Options

### A. Make `about:preferences` available inside the iOS Gecko build

Prototype the smallest possible integration:

1. Determine which pieces of `browser/components/about` and `browser/components/preferences` can be built under `mobile/ios`.
2. Identify and include only the required JAR resources, scripts, localization and component registrations.
3. Audit desktop-only services and controls; hide or replace controls unsupported by the iOS Gecko port.
4. Register the page in the iOS build's about-page handling and verify that chrome resources resolve in the packaged Gecko distribution.
5. Build and test on the iOS simulator/device. Check that the settings actually affect the same Gecko profile/runtime Reynard uses.

This is the relevant path if the goal is to type `about:preferences` in Reynard on iOS. It may ultimately be cleaner to implement a Reynard-owned internal settings page backed by Gecko prefs rather than port the full Firefox desktop UI.

### B. Build a separate desktop Firefox/Reynard target

A real desktop target would need a separate macOS Gecko build (desktop browser application configuration, macOS target and Cocoa widget backend) and a macOS app/UI target. It should not reuse the iOS GeckoView framework or the current iOS Xcode target. The existing repository currently has no such desktop target.

This is a larger product/platform effort and would not make `about:preferences` work in the existing iOS app.

## Recommended next step

Start with option A as a throwaway build experiment: prove whether the about-page registration and a minimal preferences resource set can be linked into the iOS Gecko distribution. Do not merge desktop browser components wholesale. Keep option B separate unless a macOS desktop browser is independently desired.

## Verification status

Source/build-graph inspection only. No Gecko build or iOS runtime test has been run as part of this investigation.
