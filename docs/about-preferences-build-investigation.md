# `about:preferences` iOS integration experiment

## Scope and safety

This work stays on `experiment/desktop-firefox-preferences`, based on `normal`. It does not change the shipping iOS build or the desktop experiment branch. The intended result is for entering `about:preferences` in Reynard on iOS to load Firefox's preferences frontend inside Gecko, with controls that are valid for the iOS Gecko profile.

Do not solve this by redirecting `about:preferences` to Reynard's existing native Settings screen. That can be a fallback for unsupported controls, but it is not equivalent to making Firefox's page work.

## Confirmed repository/build facts

- `engine/release.txt` pins the Gecko submodule to `FIREFOX_161_0_1_RELEASE`.
- `tools/development/build-gecko.sh` configures `--enable-application=mobile/ios` and target `aarch64-apple-ios`.
- The iOS application build entry point is `mobile/ios/app.mozbuild`; it includes the shared toolkit and iOS application build files, not the desktop `/browser` frontend.
- In the pinned Firefox source, `browser/components/about/components.conf` registers `preferences`, and `AboutRedirector.cpp` maps it to `chrome://browser/content/preferences/preferences.xhtml` with `ALLOW_SCRIPT | IS_SECURE_CHROME_UI`.
- `browser/components/about/moz.build` builds `AboutRedirector.cpp` into `FINAL_LIBRARY = "browsercomps"`; it is not just a data-only registration file.
- `browser/components/preferences/jar.mn` packages a broad page surface: the XHTML, scripts/modules, widgets, dialogs, SVGs and many related resources. `preferences.xhtml` also loads browser and toolkit localization, global/browser chrome styles, browser chrome modules and desktop-oriented UI elements.
- `browser/components/preferences/moz.build` adds a dialogs subdirectory and is part of the desktop browser components build. The parent `browser/components/moz.build` adds dozens of desktop feature directories and browser component registration/build outputs. Importing that parent graph into the iOS app would be far broader than enabling one page.
- These observations were checked against the repository's pinned source tag `FIREFOX_161_0_1_RELEASE` in the `mozilla-firefox/firefox` repository; they are not assumptions based on a newer Firefox checkout.
- Reynard's `browser/Scripts/AddGecko.sh` copies the generated Gecko distribution into GeckoView.framework. It does not independently filter out a preferences page; the page must first be generated and registered by the Gecko build.
- `browser/GeckoView/Runtime/GeckoRuntime.swift` exposes `setDefaultPrefs(_:) `, which sends GeckoView's `GeckoView:SetDefaultPrefs` event. This is a default-pref mechanism, not a general-purpose read/write API for arbitrary live preferences.
- Reynard already has an extensive native Settings UI under `browser/Reynard/Client/Interface/Library/Settings`, plus policy controllers that apply selected settings to Gecko. Those controls are app-owned and do not automatically make desktop Firefox's chrome page available.
- The Xcode project is an iOS app/framework integration; there is no macOS desktop app target in this branch.

## Why a wholesale desktop frontend import is unsafe

The preferences page is a browser-chrome application, not a self-contained HTML document. Its scripts and controls depend on browser-chrome modules, localization, services, dialogs, and application-specific registrations. Pulling the entire `/browser` build graph into the iOS application risks importing desktop-only assumptions and increasing the Gecko binary/resource footprint. A successful link would not prove that a control is supported by the iOS port or that it changes the active Gecko profile.

## Implementation plan

### Stage 0 — establish source-of-truth and baseline

1. Initialize the Gecko submodule at the exact revision in `engine/release.txt`; record the resolved commit.
2. Run the unmodified iOS Gecko build once and retain the build log and generated `dist/bin` manifest as the baseline.
3. In the baseline distribution, confirm that `about:preferences` is not registered and identify the existing about-page registration mechanism used by the iOS target.
4. Do not change the release pin, default preferences, or production build flags during this stage.

**Exit condition:** a reproducible baseline build and a concrete list of missing registration/resource artifacts. If the submodule revision cannot be fetched or the baseline cannot build, stop and report that blocker rather than guessing at Gecko build-system changes.

### Stage 1 — minimal Gecko build-graph prototype

1. Inspect the pinned source's `mobile/ios`, `toolkit/components/about`, `browser/components/about`, and `browser/components/preferences` build manifests.
2. Trace the exact about-page registration path for the iOS target and the desktop target. Do not assume adding `components.conf` alone is sufficient.
3. Trace the preferences page's chrome URL, JAR manifest, JavaScript modules, stylesheets, localization resources, and imported services.
4. The current source inspection shows why a direct `DIRS += ["/browser/components"]` or wholesale `browsercomps` import is not an acceptable prototype: the parent graph pulls in many unrelated desktop components, and the about redirector is linked into a desktop-specific library. First isolate whether the `about:preferences` redirector can be split into a small shared component with an iOS-safe registration and link target.
5. Add only the smallest shared-compatible registration/resource set needed to make the page load. Keep all prototype changes in a dedicated Gecko patch under this experiment branch; do not patch generated files.
6. Add a build-time check that fails with a clear message if the expected page registration or resource is absent from the generated distribution.
7. Build Gecko and inspect the generated distribution for the handler and every referenced resource before attempting to open it in the app.

**Exit condition:** Gecko builds for `aarch64-apple-ios`, and the generated distribution contains a resolvable `about:preferences` registration and its required chrome resources. A compile alone is not a pass.

**Current technical risk:** the desktop about-page redirector is compiled into `browsercomps`, while the preferences JAR manifest describes a substantial browser UI. The first patch should test whether the redirector can be made iOS-linkable independently; copying the desktop `components.conf` registration alone is not sufficient.

### Stage 2 — iOS compatibility audit

For each visible preference category/control, classify it as:

- **Supported:** its service exists on iOS and the setting applies to the active Gecko profile.
- **Adapt:** the setting exists but the desktop UI assumes a desktop-only service or interaction; provide an iOS-safe control/flow.
- **Hide:** the underlying feature is not supported by the iOS port; do not show a control that appears to work but is inert.
- **Native handoff:** the capability is owned by Reynard/iOS (for example, app-level permissions or browser UI behavior); link to the relevant native Settings screen only where the UX makes sense.

Prioritize common categories (General, Home, Search, Privacy & Security, and Sync/account if supported by this build). Do not expose unsupported desktop-only sections merely because their markup loads.

### Stage 3 — runtime and profile correctness

1. Open `about:preferences` in a normal Reynard tab and verify the chrome page loads without missing-module/resource errors.
2. Change a harmless test preference and verify it persists after closing and reopening the tab and after restarting the app.
3. Verify the change is applied to the same Gecko profile used by ordinary tabs, not a temporary profile or a separate preferences-only store.
4. Verify private browsing and normal browsing behavior where the setting's semantics differ.
5. Verify Back/Forward, reload, tab duplication, process restart, and app relaunch.
6. Check that no desktop-only dialog, file picker, account flow, or platform API is invoked without an iOS implementation.

### Stage 4 — decide what to keep

Keep the Gecko-native page only if it can be built with a bounded set of dependencies and its visible controls are genuinely functional on iOS. If the dependency closure expands into most of desktop `/browser`, stop and compare the cost against a Reynard-owned settings UI backed by explicit Gecko preference APIs.

Do not claim completion until a simulator/device test confirms real preference persistence and effects.

## Reynard integration notes

- `GeckoRuntime.setDefaultPrefs(_:) ` currently provides defaults, not a complete live preference editor. Do not wire a settings UI to it and imply that changing a default will override an already-existing user value.
- Existing app settings such as HTTPS-only mode, DNS-over-HTTPS, tracking protection, remote debugging, website mode, and page zoom are already managed by Reynard-owned controllers. Avoid creating a second competing source of truth for those settings.
- For any preference that must be changed dynamically, identify the supported GeckoView event/API in the pinned Gecko source and confirm its persistence semantics before adding a Swift wrapper.
- The iOS page must not display controls for desktop-only features unless the iOS backend actually implements them.

## Separate desktop path

A desktop Firefox/Reynard target is a separate project: it needs a desktop Gecko build (browser application configuration, macOS target and Cocoa widget backend) and a macOS app/UI target. It must not reuse the iOS GeckoView framework or this iOS integration experiment. It will not make the page available in the existing iOS app.

## Added experiment tooling

Run `tools/development/inspect-gecko-preferences.sh` after `tools/development/update-gecko.sh` to verify the checked-out Gecko tag and print the iOS entry point, desktop about-page registration, preferences resource entries, and representative browser-chrome dependencies. It deliberately fails if the submodule is not at the tag in `engine/release.txt`. This is a source audit, not a substitute for the baseline Gecko build.

## Verification status

The pinned upstream source has been inspected and the audit script has been added. A local Gecko source build could not be run in the current execution environment because outbound GitHub access is unavailable and the repository/submodule are not mounted locally. No Gecko source build, iOS simulator run, or device runtime test has yet been completed. The first implementation gate remains Stage 0; no build-system patch should be treated as validated before that gate passes.
