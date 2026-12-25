# Writing data

**SDK Version:** iOS 8. `HKMetadataKeySyncIdentifier`, `HKMetadataKeySyncVersion`: iOS 11.

```swift
/// Throws when the app isn't allowed to write; the caller decides what to show.
func saveWater(milliliters: Double, at date: Date, entryID: UUID) async throws {
    let type = HKQuantityType(.dietaryWater)
    guard store.authorizationStatus(for: type) == .sharingAuthorized else {
        throw HKError(.errorAuthorizationDenied)      // also check Guest User errors on save
    }

    let sample = HKQuantitySample(
        type: type,
        quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: milliliters),
        start: date,
        end: date,
        metadata: [
            HKMetadataKeySyncIdentifier: entryID.uuidString,   // your stable ID
            HKMetadataKeySyncVersion: 1                         // increment to replace
        ]
    )
    try await store.save(sample)
}
```

## Rules

- **Use sync identifiers** for data that also lives in your app or server. Saving a sample with the same `HKMetadataKeySyncIdentifier` and a **greater** `HKMetadataKeySyncVersion` replaces the old one; always bump the version. A sync identifier without a sync version is invalid. Without them, retries and re-syncs create duplicates.
- **Write only what the person did or measured** in your app. Don't copy data your app read from Health back into Health.
- **Dates**: a sample's `start` and `end` describe when it happened, not when you saved it. Point-in-time samples use the same date for both.
- **Units must be compatible** with the type: an incompatible unit raises an exception (crash). Check `type.is(compatibleWith: unit)` when the unit isn't fixed in code.
- **Deleting**: an app can delete only samples it saved (`store.delete(_:)` or `deleteObjects(of:predicate:)`). Delete with a predicate on your sync identifier rather than keeping sample UUIDs.
- **Metadata**: use Apple's keys where they exist (`HKMetadataKeyWasUserEntered`, `HKMetadataKeyTimeZone`). Values must be `String`, `NSNumber` or `Date` (`HKQuantity` for some Apple keys); no arrays, dictionaries or `Data`. Don't prefix custom keys with `HK`.
- **Correlations** (food with several nutrients, blood pressure systolic and diastolic) are saved as `HKCorrelation` containing the samples.
- **Batch saves**: pass arrays to `save(_:)` instead of saving in a loop.
