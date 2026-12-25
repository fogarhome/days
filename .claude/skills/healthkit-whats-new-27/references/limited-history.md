# Limited history authorization

**SDK Version:** iOS, iPadOS, watchOS, visionOS, macOS, Mac Catalyst 27.0: limited history and `earliestAuthorizedSampleDate(for:)` (completion variant `getEarliestAuthorizedSampleDate(for:completion:)`). `com.apple.developer.healthkit.research` entitlement: iOS, iPadOS, watchOS, visionOS 27.2.

## What changed

After choosing data types, the permission sheet shows a second screen: people grant either **Past 30 Days and Future Data** or **All Recorded Data and Future Data**. Limited access applies to sample types only, and the app keeps receiving new data afterwards.

The app still can't tell full access from denied access. **Limited is the only state it can positively identify.**

## Detecting the window

```swift
let steps = HKQuantityType(.stepCount)
let sleep = HKCategoryType(.sleepAnalysis)
let windows = try await store.earliestAuthorizedSampleDate(for: [steps, sleep])

if let stepsStart = windows[steps] {
    // Limited: samples ending before stepsStart are unknown, not absent.
}
// No entry for a requested type: full access, no access, or limited without a specific date.
```

- Call it **after** requesting authorization, and again when the app returns to the foreground (people change permissions in Settings or Health).
- Results are **per type**; compute dates per type.
- HealthKit compares the boundary with a sample's **end date**: a sample that starts before the boundary but ends after it can be returned.
- Don't confuse it with `earliestPermittedSampleDate()`, which is the store-wide limit for any app, regardless of authorization.

## Adjust queries

Clamp each query's start to the later of the intended start and the authorized date:

```swift
let intended = Calendar.current.date(byAdding: .day, value: -90, to: .now)!
let start = max(intended, windows[steps] ?? intended)
let predicate = HKQuery.predicateForSamples(withStart: start, end: .now, options: .strictStartDate)
```

Anchored queries with a saved anchor are already scoped to changes since the last fetch.

## UX rules

- **Treat data before the boundary as unknown**: no "you didn't sleep in March", no zeroed chart bars, no "first workout" badges based on missing history.
- **Baselines, trends and anomaly detection must work from partial data**: require a minimum window and say when there isn't enough yet.
- If the feature is better with full history, **say so once**, and tell people where to change it: Settings › Privacy & Security › Health › the app. `UIApplication.openSettingsURLString` opens the app's own Settings page, which has no Health section.
- Re-read `earliestAuthorizedSampleDate(for:)` instead of assuming how the boundary moves. Calling `requestAuthorization` again won't show the history screen for types already requested.

## Research entitlement

`com.apple.developer.healthkit.research` (Boolean, 27.2) is for approved health research apps that need uninterrupted history: the sheet then offers only full access (approve or deny), and HealthKit reminds people about the app's access less often. Apple grants it individually through a request form; don't add it otherwise.
