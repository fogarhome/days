# Architecture and data

**SDK Version:** all.

A widget is a **widget extension**: a separate target and process from the app. It renders SwiftUI views from timeline entries and exits. It can't read the app's memory, `UserDefaults.standard` or sandbox container.

## Sharing data with an app group

- Add the **same App Group** capability to the app and the extension, and read and write shared data through it:
  - `UserDefaults(suiteName: "group.com.example.app")` for small values;
  - files in `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)`;
  - a SwiftData or Core Data store placed in the group container (see the swiftdata-specialist and core-data-specialist skills for the relocation and multi-process traps).
- **Write a widget-ready snapshot from the app** (the few values the widget shows) rather than having the extension run app logic or open a large store. It keeps the extension fast and within its memory limit.
- After writing, call `WidgetCenter.shared.reloadTimelines(ofKind:)`.

## Limits

- The extension has **tight memory and time limits** (memory is commonly cited around 30 MB; exceeding it kills the extension, and the widget stays blank or stale). Downsample images to about the widget's pixel size before putting them in entries: a large image can make archiving the view fail and leave the widget blank, even under the memory limit.
- Images must be available when the view renders: load them into the entry (for example as `UIImage` decoded from the app group). `AsyncImage` doesn't work in widgets.
- No long-running work: no waiting on location updates, no heavy database migrations in the extension.

## App group identifiers on macOS

On macOS 15 and later, an app group that isn't provisioned for the app (or doesn't use the team-ID-prefixed form for Mac apps outside the App Store) can trigger a system prompt when the container is opened. Use a provisioned group identifier.

## Packaging

- Keep the extension's `CFBundleShortVersionString` and `CFBundleVersion` equal to the app's; mismatches are flagged at upload.
- Localize display names and descriptions in the extension's bundle.
- Widgets that use location need `NSWidgetWantsLocation` in the extension's Info.plist.

## Code sharing

- Put models and data access in a framework or Swift package used by both targets. Mark extension-unsafe APIs and keep `UIApplication.shared` out of shared code.
- Only the **app** should migrate shared stores. If the extension can open the store first (after an update, before the app runs), make sure it opens read-only or tolerates the old schema.

## Locked devices

Lock Screen, StandBy and background reloads run while the device is locked. Files, stores and keychain items the widget reads must be readable then: use `.completeUntilFirstUserAuthentication` file protection (or weaker) and `kSecAttrAccessibleAfterFirstUnlock` keychain items. With complete protection the widget goes blank or stale when locked. Mark sensitive content with `.privacySensitive()` so it is redacted on the Lock Screen.

## Keychain and accounts

Share credentials through a **keychain access group** common to the app and the extension, not through the app group's `UserDefaults`.

## Rules

- **Never block the provider on the main app.** The app might not be running.
- **Handle "no data yet"**: first install, signed out, empty store. Show a useful placeholder state that invites opening the app.
- **One source of truth**: the widget reads what the app wrote; it doesn't keep its own copy that can drift.
