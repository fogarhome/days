# Observing changes and background delivery

**SDK Version:** `HKObserverQuery`, `enableBackgroundDelivery(for:frequency:)`: iOS 8, watchOS 8 (background delivery). Background delivery entitlement `com.apple.developer.healthkit.background-delivery`: required from iOS 15.

## Pattern

1. Register an `HKObserverQuery` for each type **at every launch** (in `application(_:didFinishLaunchingWithOptions:)` or the `App` initializer): background delivery wakes the app, and the query must exist again to receive it. Never register in a scene delegate or a view: background launches have no scene (apps built with the 27 SDK must use the scene life cycle, but observer registration stays in the app delegate or `App.init`).
2. Call `enableBackgroundDelivery(for:frequency:)` once per type.
3. In the observer's handler, fetch what changed with an **anchored query**, then call the **completion handler**.

```swift
func startObservingSteps() {
    let steps = HKQuantityType(.stepCount)
    let query = HKObserverQuery(sampleType: steps, predicate: nil) { _, completionHandler, error in
        nonisolated(unsafe) let done = completionHandler   // HealthKit's handler type isn't Sendable
        guard error == nil else { done(); return }
        Task {
            await StepSync.shared.fetchChanges()     // anchored query + persist the anchor
            done()                                   // always, or delivery backs off
        }
    }
    store.execute(query)

    Task {
        do {
            try await store.enableBackgroundDelivery(for: steps, frequency: .hourly)
        } catch {
            // Missing entitlement fails here (errorAuthorizationDenied): log it.
        }
    }
}
```

`StepSync` stands for your code (an actor, or otherwise `Sendable`).

## Rules

- **Add the HealthKit Background Delivery capability** (`com.apple.developer.healthkit.background-delivery`) or `enableBackgroundDelivery` fails.
- **Always call the observer's completion handler**; after three missed calls, HealthKit stops background deliveries to the app.
- **Frequency is a maximum.** iOS: `.immediate` is honored except for types with an hourly cap, such as steps. watchOS: most types are hourly at most; the app gets about four wakes an hour, shared with background refresh, and only with a complication on the active watch face.
- **The device must be unlocked** for Health data to be readable; deliveries can be deferred.
- **Keep the work short**: the app has seconds of background time. Fetch with an anchor, persist, end.
- **Not in the Simulator**: background delivery isn't supported there; test on a device.
