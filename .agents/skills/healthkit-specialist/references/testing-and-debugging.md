# Testing and debugging

**SDK Version:** HealthKit in the iOS Simulator: Xcode 9+ (no sensors; add data with the Health app or your code).

- **Simulator**: the Health store works; add sample data in the Health app or write it from a debug build. Background delivery doesn't work there. Workouts with live sensor data need a device (Apple Watch, or iPhone on iOS 26).
- **Reset permissions** by deleting the app (permissions are tied to the bundle ID) or in Settings › Privacy & Security › Health.
- **Seed data in previews and tests** behind a protocol over your Health access, so views and logic can be tested without a real store.

## Common failures

| Symptom | Likely cause |
| --- | --- |
| Crash on `requestAuthorization` | Missing `NSHealthShareUsageDescription` / `NSHealthUpdateUsageDescription` |
| Authorization sheet never appears | Types already requested, missing capability, Guest User session, `isHealthDataAvailable()` false |
| Queries return nothing | Read access denied (looks identical), device locked, predicate dates wrong, limited history on iOS 27 |
| Totals higher than the Health app | Summing raw samples instead of a statistics query |
| Duplicates after sync | No `HKMetadataKeySyncIdentifier` / version |
| Crash in a statistics query | Option doesn't match the type's aggregation (sum on a discrete type) |
| Crash converting or saving a quantity | Unit incompatible with the type |
| Background delivery stops | Testing in the Simulator, completion handler not called, observer not re-registered at launch, missing entitlement |
| Workout lost after crash | No session recovery |

## Rules

- **Test on a device with real data** before release: Simulator data is too clean.
- **Test denied and partial permissions**; the UI must still make sense.
