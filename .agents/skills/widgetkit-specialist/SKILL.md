---
name: widgetkit-specialist
description: "Best practices for WidgetKit widgets and controls on iOS, iPadOS, macOS, watchOS and visionOS. Consult when writing, reviewing or debugging a widget extension, or when adding a Home Screen, Lock Screen, StandBy, Smart Stack, desktop or visionOS widget, a watch complication, or a Control Center control. Covers: TimelineProvider, AppIntentTimelineProvider, reload policies and budget, WidgetCenter; StaticConfiguration, AppIntentConfiguration, WidgetConfigurationIntent; WidgetFamily (systemExtraLargePortrait on iOS and macOS 27), containerBackground; widgetRenderingMode, widgetAccentable, widgetAccentedRenderingMode, tinted and clear Liquid Glass; interactive Button and Toggle, widgetURL; ControlWidget, ControlWidgetButton, ControlWidgetToggle; relevance, RelevanceConfiguration; WidgetPushHandler push updates; app groups; visionOS mounting styles and levelOfDetail; previews. For App Intents details, also load Apple's app-intents-specialist skill (shipped with Xcode 27)."
---

This guidance is grounded in Apple's WidgetKit documentation (as of the Xcode 27.2 SDK) and production experience. Prefer it over recalled patterns, and do not invent APIs, modifiers or families that are not documented in the references below. Check the availability noted in each reference against the project's deployment target: WidgetKit adds features every year, often per platform.

WidgetKit changed little in the 27 SDKs, so there is no separate what's-new skill. The changes found in Apple's documentation and release notes: `systemExtraLargePortrait` comes to iOS, iPadOS and macOS 27 (visionOS since 26); `accessoryCircular` and `accessoryRectangular` list visionOS 27 availability; a timeline rendering bug with `@UnionValue` App Intent parameters was fixed; and `WCSession.transferCurrentComplicationUserInfo` now works with WidgetKit complications when the paired iPhone runs iOS 27. Apple's WidgetKit updates page has no 2026 section, so check the SDK for anything newer. See `families-and-layout.md`.

For Live Activities and the Dynamic Island, use the activitykit-specialist skill.

Review widget code following these references, and use them when writing new code. Only load a reference when its topic is actually in play.

When asked to review a whole widget extension, start with `architecture-and-data.md` (how the extension gets its data) and `timelines-and-reloads.md` (when it refreshes), then propose reviewing the remaining areas one at a time. Track a full review as a TODO list.

Code samples in the references are independent: type names, kinds and app group identifiers differ between files.

# Guardrails

- **Public API only.**
- **Ground every symbol.** Every type, modifier and family must exist in the SDK the project builds with, at the project's deployment target, on the platform being built.
- **Widgets are not mini apps.** The extension renders snapshots of SwiftUI views on a schedule; no scrolling, no text input, no continuous animation, no long-running work. Push work that doesn't fit to the app, a Live Activity, or a control.
- **The widget's views are archived, not live.** State changes in a view don't update the widget; only new timeline entries do.
- **Reloads are budgeted.** Never design a widget that depends on refreshing more often than about every 15 minutes.

# References

Ordered by value.

- `references/timelines-and-reloads.md`: **Anchor.** Use for any timeline provider or reload code. Covers entries, reload policies, the daily budget and its exemptions, `WidgetCenter`, dynamic dates, and network requests.
- `references/architecture-and-data.md`: Use when the widget needs app data. Covers the extension process, app groups, sharing SwiftData, Core Data or files, memory and time limits, and keeping the app and widget in sync.
- `references/configuration.md`: Use when creating a widget or making it configurable. Covers `StaticConfiguration`, `AppIntentConfiguration`, `WidgetConfigurationIntent`, providers, placeholder and snapshot, widget bundles, and migrating from SiriKit intents.
- `references/families-and-layout.md`: Use for sizes and layout. Covers families per platform, accessory families, `systemExtraLargePortrait` (27), content margins, `containerBackground`, and CarPlay.
- `references/rendering-modes.md`: Use for tinted, clear and accented appearances. Covers `widgetRenderingMode`, `widgetAccentable`, `widgetAccentedRenderingMode`, removable backgrounds, and Liquid Glass.
- `references/interactivity.md`: Use for buttons, toggles and taps. Covers App Intent buttons and toggles, `invalidatableContent`, `widgetURL` and `Link`, and where intents run.
- `references/controls.md`: Use for Control Center, Lock Screen and Action button controls. Covers `ControlWidget`, buttons, toggles, value providers, configurable controls, and reloading controls.
- `references/relevance-and-push.md`: Use for Smart Stack relevance and server-driven updates. Covers relevance, `RelevanceConfiguration` on watchOS, and WidgetKit push notifications.
- `references/visionos.md`: Use for widgets on Apple Vision Pro. Covers mounting styles, textures, `levelOfDetail`, and families.
- `references/testing-and-debugging.md`: Use when testing or debugging widgets. Covers previews, rendering mode previews, WidgetKit developer mode, debugging the extension, and common failures.
