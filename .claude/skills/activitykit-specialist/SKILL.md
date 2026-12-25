---
name: activitykit-specialist
description: "Best practices for Live Activities with ActivityKit and the Dynamic Island. Consult when writing, reviewing or debugging code that imports ActivityKit, or when adding live tracking (delivery, ride, game score, timer, workout) to the Lock Screen, Dynamic Island, StandBy, Apple Watch Smart Stack, CarPlay or the Mac menu bar. Covers: ActivityAttributes and ContentState (4 KB limit), Activity.request, scheduled and transient activities, update, end, dismissal, staleDate, relevanceScore; ActivityConfiguration, DynamicIsland compact, minimal and expanded regions, isDynamicIslandLimitedInWidth (iOS 27), supplementalActivityFamilies, activityFamily; APNs liveactivity pushes (tokens, push-to-start, channels, priority budget, frequent updates); LiveActivityIntent, buttons and toggles, deep links; ActivityAuthorizationInfo; native Live Activities on macOS 27.3. For widget extension basics, also load widgetkit-specialist."
---

This guidance is grounded in Apple's ActivityKit documentation (as of the Xcode 27.2 SDK and the 27.3 beta documentation) and production experience. Prefer it over recalled patterns, and do not invent APIs, payload keys or modifiers that are not documented in the references below. Check the availability noted in each reference against the project's deployment target.

ActivityKit's 27 changes are small enough to live in this skill (`references/changes-in-27.md`): `isDynamicIslandLimitedInWidth` (iOS 27), two compact Live Activities side by side on some devices, and Live Activities started by Mac apps on macOS 27.3 (beta at the time of writing).

Review Live Activity code following these references, and use them when writing new code. Only load a reference when its topic is actually in play.

When asked to review a whole Live Activity implementation, start with `lifecycle.md` (how activities start, update and end, and how the app finds them again after relaunch), then `push-notifications.md` if a server updates them. Track a full review as a TODO list.

Code samples in the references share one illustrative `DeliveryAttributes` type (defined in `attributes-and-content.md`).

# Guardrails

- **Public API only.**
- **Ground every symbol and payload key.** Every type, modifier and JSON key must exist in the SDK and in Apple's push documentation.
- **Live Activities are for a task with a clear end.** Use a widget for persistent glanceable data, and a notification for a one-off event.
- **Always end what you start.** An activity that outlives its task wastes the person's Lock Screen and one of the limited activity slots.
- **The views have no network or location access.** All data arrives through ActivityKit updates or push.

# References

Ordered by value.

- `references/lifecycle.md`: **Anchor.** Use for starting, updating and ending. Covers authorization, starting in the foreground or from a `LiveActivityIntent`, scheduled and transient activities, updates and alerts, ending and dismissal, durations and limits, and reconciling activities at launch.
- `references/attributes-and-content.md`: Use when designing the data. Covers `ActivityAttributes` and `ContentState`, the 4 KB limit, Codable rules shared with push payloads, `staleDate` and `relevanceScore`.
- `references/presentations.md`: Use for the UI. Covers the Lock Screen view, Dynamic Island compact, minimal and expanded regions, reduced width, StandBy, Apple Watch and CarPlay families, colors, margins, images and animations.
- `references/push-notifications.md`: Use when a server updates or starts activities. Covers push tokens, push-to-start, channels, headers, payloads, priority and budget, frequent updates, and local testing.
- `references/interactivity-and-deep-links.md`: Use for buttons, toggles and taps. Covers App Intent buttons in Live Activities, `LiveActivityIntent`, `widgetURL` per presentation, and launching the watchOS app.
- `references/changes-in-27.md`: Use when targeting iOS 27 or macOS 27.3.
- `references/testing-and-debugging.md`: Use when activities don't appear, don't update or show stale data.
