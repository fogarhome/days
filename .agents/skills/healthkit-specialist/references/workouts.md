# Workouts

**SDK Version:** `HKWorkoutSession`: watchOS 2; iOS 17 (mirrored sessions only); iOS and iPadOS 26 (sessions started on the phone). `HKLiveWorkoutBuilder`, `HKLiveWorkoutBuilderDelegate`, `HKLiveWorkoutDataSource`: watchOS 5; iOS and iPadOS 26. `recoverActiveWorkoutSession()`: watchOS 5, iOS 26. `HKWorkoutBuilder`: iOS 12. `HKWorkoutActivity` (multisport, intervals): iOS 16, watchOS 9. Mirroring: iOS 17, watchOS 10.

| Case | Use |
| --- | --- |
| Live workout on Apple Watch | `HKWorkoutSession` + `HKLiveWorkoutBuilder` with `HKLiveWorkoutDataSource` |
| Live workout on iPhone or iPad (iOS 26+) | The same API |
| Import a finished workout (from your server, a bike computer) | `HKWorkoutBuilder` (no session) |

## Live workout

```swift
#if os(iOS) || os(watchOS)          // live builders don't exist on macOS or visionOS
@available(iOS 26.0, watchOS 10.0, *)
@MainActor
final class WorkoutController: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    private let store: HKHealthStore
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    init(store: HKHealthStore) { self.store = store }

    /// Create and prepare; show a countdown, then call start().
    func prepare(_ activity: HKWorkoutActivityType) throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activity
        configuration.locationType = .outdoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        attach(session)
        session.prepare()                                 // warms up sensors during the countdown
    }

    func start() async throws {
        let start = Date.now
        session?.startActivity(with: start)
        try await builder?.beginCollection(at: start)
    }

    /// Ask to stop; finishing happens when the session reaches .stopped.
    func stop() { session?.stopActivity(with: .now) }

    /// After a crash or relaunch: re-attach the running session.
    func recover() async throws {
        if let session = try await store.recoverActiveWorkoutSession() { attach(session) }
    }

    private func attach(_ session: HKWorkoutSession) {
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: session.workoutConfiguration)
        session.delegate = self
        builder.delegate = self
        self.session = session
        self.builder = builder
    }

    private func finish(at date: Date) async {
        do {
            try await builder?.endCollection(at: date)            // the stop date, not .now
            guard try await builder?.finishWorkout() != nil else {
                /* report: workout not saved (can return nil without an error) */
                session?.end(); return
            }
        } catch { /* report */ }
        session?.end()
    }

    // Delegates are called on background queues: methods are nonisolated; hop to the main actor.
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState,
                                    from: HKWorkoutSessionState, date: Date) {
        guard to == .stopped else { return }
        Task { @MainActor in await self.finish(at: date) }
    }
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: any Error) {}
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
        // Read b.statistics(for:) for each type, then update UI on the main actor.
    }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
}
#endif
```

## Rules

- **Authorization**: request share access for `HKObjectType.workoutType()` and every type the builder collects (heart rate, energy, distance), and read access for what you display.
- **Sequence**: `prepare()` → countdown → `startActivity` + `beginCollection` → `stopActivity` → on `.stopped`: `endCollection`, `finishWorkout`, then `end()`.
- **watchOS**: enable the Workout Processing background mode; an active session keeps the app running and raises the sensor rate. Always end the session; a leaked session drains battery.
- **iPhone (iOS 26)**: the phone usually locks during a workout. On the first session the system asks the person to allow workout data while locked; if they allow it, show live metrics in a Live Activity, otherwise show only the duration. iPhone and iPad have no heart-rate sensor (heart rate needs a paired external sensor), and the collected types may differ from those requested.
- **Recovery**: call `store.recoverActiveWorkoutSession()` from `handleActiveWorkoutRecovery()` (watchOS app delegate) or, on iOS and iPadOS 26, when `UIScene.ConnectionOptions.shouldHandleActiveWorkoutRecovery` is true in `application(_:configurationForConnecting:options:)` (declared in HealthKitUI: `import HealthKitUI` in that file). Then set the delegates and a new `HKLiveWorkoutDataSource` again (`attach` above). Without it, the workout is lost.
- **Pause and resume** with `session.pause()` / `resume()`; the builder records the events and excludes paused time from `elapsedTime(at:)`.
- **Activity rings**: on watchOS, energy samples collected by the live builder fill the Move ring; on iOS, saved workouts contribute automatically.
- **Multisport and intervals**: use `HKWorkoutActivity` (`beginNewActivity` / `endCurrentActivity` on the session) instead of separate workouts.
- **Mirroring** (iOS 17, watchOS 10): `startMirroringToCompanionDevice()` on watchOS and `workoutSessionMirroringStartHandler` on iOS let the phone show and control the watch workout; send custom data with `sendToRemoteWorkoutSession(data:)`.
- **Imported workouts**: build with `HKWorkoutBuilder`, add the samples that make up the totals, then `finishWorkout()`; totals without samples are inconsistent in Health.
- **iOS 27 adds workout zones** (heart rate, cycling power): see the healthkit-whats-new-27 skill.
