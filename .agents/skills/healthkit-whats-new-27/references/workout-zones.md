# Workout zones

**SDK Version:** iOS, iPadOS, watchOS, visionOS, macOS 27.0 (not Mac Catalyst): `HKWorkoutZoneConfiguration`, `HKWorkoutZone`, `HKWorkoutZoneDuration`, `HKWorkoutZoneGroup`, `preferredWorkoutZoneConfiguration(for:)`, `HKWorkoutBuilder.setCustomZoneConfiguration(_:for:)`, `HKWorkoutBuilder.zoneConfiguration(for:)`, `HKWorkoutBuilder.zoneGroup(for:)`, `HKWorkout.zoneGroupsByType`, `HKWorkout.zoneGroup(for:)`, `HKWorkoutActivity.zoneGroupsByType`, `HKWorkoutActivity.zoneGroup(for:)`. iOS, iPadOS, watchOS, Mac Catalyst 27.0: `HKLiveWorkoutZoneUpdate` and `workoutBuilder(_:didUpdateWorkoutZone:)`.

Zones exist for **heart rate** (`HKQuantityType(.heartRate)`) and **cycling power** (`HKQuantityType(.cyclingPower)`).

## Types

| Type | Holds |
| --- | --- |
| `HKWorkoutZoneConfiguration` | `quantityType`, `zones` (lowest to highest), `source` (`.system`, `.user`, `.app`) |
| `HKWorkoutZone` | `index` (zero-based), `minimum`, `maximum` (`HKQuantity?`: the first has no minimum, the last no maximum) |
| `HKWorkoutZoneDuration` | `zone`, `duration` (seconds) |
| `HKWorkoutZoneGroup` | `configuration`, `zoneDurations` |

## Read the person's zones

```swift
let heartRate = HKQuantityType(.heartRate)
if let config = try await store.preferredWorkoutZoneConfiguration(for: heartRate) {
    let bpm = HKUnit.count().unitDivided(by: .minute())
    for zone in config.zones {
        let low = zone.minimum?.doubleValue(for: bpm)
        let high = zone.maximum?.doubleValue(for: bpm)
        print(zone.index + 1, low as Any, high as Any)
    }
}
```

`nil` means the person has no zones for that type. System-generated zones update as health metrics change; zones the person set are kept.

## Custom zones for one workout

```swift
let power = HKQuantityType(.cyclingPower)
let watts = HKUnit.watt()
let boundaries = [150.0, 200, 250, 300].map { HKQuantity(unit: watts, doubleValue: $0) }
let custom = try HKWorkoutZoneConfiguration(quantityType: power, zoneBoundaries: boundaries)

try await builder.setCustomZoneConfiguration(custom, for: power)   // before beginCollection
try await builder.beginCollection(at: .now)
```

- `zoneBoundaries` are the **upper** bounds of each zone, ascending; the last zone is open-ended, so 4 boundaries make 5 zones. The initializer throws on invalid input.
- Call `setCustomZoneConfiguration` **before** `beginCollection`. Pass `nil` to go back to the preferred zones. It never changes the person's settings.

## Time in zone

- **Live**: implement `workoutBuilder(_:didUpdateWorkoutZone:)`; the `HKLiveWorkoutZoneUpdate` carries `currentZoneDuration`, `previousZoneDuration`, `zoneGroup` and `lastSampleProcessedDate`. Don't assume the main thread; hop to the main actor for UI. Or poll `builder.zoneGroup(for:)`.
- **Saved workouts**: `workout.zoneGroup(for: heartRate)` or `workout.zoneGroupsByType`; per activity (multisport, intervals): `activity.zoneGroup(for:)`.
- Both can be `nil` (no zones configured, no matching samples): handle it.
