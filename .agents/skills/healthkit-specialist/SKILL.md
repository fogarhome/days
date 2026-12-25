---
name: healthkit-specialist
description: "Best practices for HealthKit on iOS, iPadOS, watchOS, visionOS and macOS. Consult when writing, reviewing or debugging code that imports HealthKit or HealthKitUI, or when an app reads or writes health and fitness data (steps, heart rate, sleep, workouts, nutrition, mindfulness, cycle tracking) or tracks workouts on Apple Watch or iPhone. Covers: HealthKit capability, usage descriptions, isHealthDataAvailable, requestAuthorization and healthDataAccessRequest, read privacy (denied looks like no data), authorizationStatus for writing; HKSampleQueryDescriptor, statistics and statistics collection queries, anchored and observer queries, background delivery; units; saving samples, metadata, sync identifiers, deleting; HKWorkoutSession, HKLiveWorkoutBuilder (watchOS, and iOS 26), HKWorkoutBuilder, activities, mirroring; Guest User on visionOS; testing. For iOS 27 changes (limited history, workout zones, menopause types), also load healthkit-whats-new-27."
---

This guidance is grounded in Apple's HealthKit documentation (as of the Xcode 27.2 SDK) and production experience. Prefer it over recalled patterns, and do not invent APIs, type identifiers or units that are not documented in the references below. Check the availability noted in each reference against the project's deployment target and platform.

Review HealthKit code following these references, and use them when writing new code. Only load a reference when its topic is actually in play.

When asked to review a whole codebase, start with `authorization-and-privacy.md`, then the queries in `reading-data.md`, then any writes and workouts. Track a full review as a TODO list.

Code samples in the references are independent: type and variable names differ between files.

# Guardrails

- **Public API only.**
- **Ground every symbol, type identifier and unit.** Use `HKQuantityTypeIdentifier`, `HKCategoryTypeIdentifier` and `HKUnit` values that exist in the SDK; check each type's availability.
- **Health data is sensitive.** Request only the types the feature needs, when the feature needs them; never send health data to third parties or use it for advertising (App Review Guideline 5.1.3); don't store it in iCloud outside HealthKit.
- **Read access is private by design.** The app can't know whether reading was denied: denied looks like "no data". Never treat empty results as proof of anything.
- **Use one `HKHealthStore` for the app's lifetime.**

# References

Ordered by value.

- `references/authorization-and-privacy.md`: **Anchor.** Use for setup and permissions. Covers the capability, usage descriptions, availability per device, requesting authorization (async and SwiftUI), what the app can and can't know, write status, and Guest User sessions.
- `references/reading-data.md`: Use for any query. Covers query descriptors, statistics and statistics collections (daily totals, averages), anchored queries for sync, sources and deduplication, units, and date handling.
- `references/writing-data.md`: Use when saving or deleting. Covers creating samples, metadata, sync identifiers and versions, deleting your own samples, and correlations.
- `references/workouts.md`: Use for workout tracking. Covers `HKWorkoutSession` and `HKLiveWorkoutBuilder` on watchOS and iOS 26, `HKWorkoutBuilder` for imported workouts, activities, events, Activity rings, recovery and mirroring.
- `references/background-and-observing.md`: Use to react to new data. Covers observer queries, background delivery and its entitlement, completion handlers, and frequency limits.
- `references/testing-and-debugging.md`: Use when data is missing or authorization misbehaves.
