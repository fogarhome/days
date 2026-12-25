# Reading data

**SDK Version:** Query descriptors (`HKSampleQueryDescriptor`, `HKStatisticsQueryDescriptor`, `HKStatisticsCollectionQueryDescriptor`, `HKAnchoredObjectQueryDescriptor`): iOS 15.4, watchOS 8.5. Classic `HKQuery` subclasses: iOS 8.

Prefer the async query descriptors in new code.

## Samples

```swift
let heartRate = HKQuantityType(.heartRate)
let lastDay = HKQuery.predicateForSamples(withStart: .now.addingTimeInterval(-86_400), end: .now)

let descriptor = HKSampleQueryDescriptor(
    predicates: [.quantitySample(type: heartRate, predicate: lastDay)],
    sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
    limit: 50
)
let samples = try await descriptor.result(for: store)
let bpm = samples.map { $0.quantity.doubleValue(for: .count().unitDivided(by: .minute())) }
```

## Totals and averages: use statistics

**Never sum raw samples for totals** (steps, distance, energy): iPhone and Apple Watch both record them, and summing double counts. Statistics queries merge sources the way the Health app does.

```swift
// Daily step totals for the last 7 days.
let steps = HKQuantityType(.stepCount)
let calendar = Calendar.current
let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: .now))!

let query = HKStatisticsCollectionQueryDescriptor(
    predicate: .quantitySample(type: steps, predicate: HKQuery.predicateForSamples(withStart: start, end: nil)),
    options: .cumulativeSum,
    anchorDate: calendar.startOfDay(for: .now),
    intervalComponents: DateComponents(day: 1)
)
let collection = try await query.result(for: store)
collection.enumerateStatistics(from: start, to: .now) { stats, _ in
    guard let sum = stats.sumQuantity() else { return }    // no data ≠ 0 (unknown, especially with limited history)
    print(stats.startDate, sum.doubleValue(for: .count()))
}
```

- Options must match the type's aggregation: **cumulative** types (steps, distance, energy) use `.cumulativeSum`; **discrete** types (heart rate, weight) use `.discreteAverage`, `.discreteMin`, `.discreteMax`, `.mostRecent`. The wrong one raises an exception (a crash, not a thrown error): check `quantityType.aggregationStyle` (`.cumulative` or `.discrete…`) when the type is chosen at runtime.
- `anchorDate` sets where intervals start (midnight in the person's calendar for daily buckets); build dates with `Calendar`, not by adding 86 400 seconds (daylight saving).
- With limited history (iOS 27), skip buckets before `earliestAuthorizedSampleDate(for:)` instead of drawing them as zero.
- For live-updating charts, use `results(for:)` (an async sequence) on the descriptor.

## Sync with anchored queries

To mirror Health data into your own store, use `HKAnchoredObjectQueryDescriptor`: it returns added samples and deleted objects since an anchor. Persist the `HKQueryAnchor` (it's `NSSecureCoding`) after applying each batch.

## Rules

- **Units**: an incompatible unit in `doubleValue(for:)` crashes; check `type.is(compatibleWith: unit)` when units come from data. Always convert with an explicit `HKUnit` (`.count()`, `.meter()`, `.kilocalorie()`, `.count().unitDivided(by: .minute())`). For display, respect the person's preferred units: `store.preferredUnits(for:)`.
- **Category samples** (sleep, mindful sessions) carry an enum raw value: decode with the matching `HKCategoryValue…` type and handle unknown values (new sleep stages were added in iOS 16).
- **Sleep**: `HKCategoryValueSleepAnalysis.asleepUnspecified`, `.asleepCore`, `.asleepDeep`, `.asleepREM`, `.inBed`, `.awake`. Group by source and don't add overlapping samples from several sources.
- **Queries don't fail when access is denied**: they return empty results.
- **Device lock**: Health data is protected while the iPhone is locked; queries started then fail with `errorDatabaseInaccessible`. Retry when the device unlocks.
- Use `HKSampleQueryDescriptor` limits and date predicates; never query "all samples" of a high-frequency type.
