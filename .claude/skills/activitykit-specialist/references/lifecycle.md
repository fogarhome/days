# Lifecycle

**SDK Version:** ActivityKit: iOS 16.1, iPadOS 16.1. `ActivityContent`, `staleDate`, `relevanceScore`: iOS 16.2. `LiveActivityIntent`: iOS 17. `request(…style:)` with `ActivityStyle.transient`: iOS 18. Scheduled start (`request(…style:alertConfiguration:start:)`): iOS 26. Mac apps: macOS 27.3 (see `changes-in-27.md`).

## Setup

- Live Activity UI lives in the **widget extension** (`ActivityConfiguration` in the `WidgetBundle`); the **app** starts, updates and ends activities with ActivityKit.
- Add `NSSupportsLiveActivities` = `YES` to the **app's** Info.plist.
- Define the `ActivityAttributes` type in code shared by the app and the extension (see `attributes-and-content.md`).

## Authorization

```swift
let info = ActivityAuthorizationInfo()
showLiveActivityOption(info.areActivitiesEnabled)      // initial state

Task {
    // Observe unconditionally: people can turn Live Activities back on in Settings.
    for await enabled in info.activityEnablementUpdates {
        showLiveActivityOption(enabled)
    }
}
```

People can turn Live Activities off per app in Settings. Starting can still fail: catch every error, and map `ActivityAuthorizationError` cases such as `.denied`, `.visibility` (app not in the foreground), `.attributesTooLarge`, `.targetMaximumExceeded`, `.globalMaximumExceeded`, `.unentitled`, `.unsupported` and `.unsupportedTarget` to clear UI.

## Starting

```swift
func startTracking(order: Order) throws -> Activity<DeliveryAttributes> {
    let attributes = DeliveryAttributes(orderID: order.id, restaurant: order.restaurantName)
    let state = DeliveryAttributes.ContentState(status: .preparing, etaWindowStart: .now, eta: order.eta)
    return try Activity.request(
        attributes: attributes,
        content: ActivityContent(state: state, staleDate: order.eta.addingTimeInterval(15 * 60)),
        pushType: .token                                  // nil if only the app updates it
    )
}
```

`Order` and `DeliveryAttributes` are your own types.

- **Start from the foreground only**, in response to something the person did. From the background, the only ways are a `LiveActivityIntent` (Shortcuts, Siri, a control, a widget button) or push-to-start (see `push-notifications.md`).
- **Scheduled (iOS 26+)**: `request(attributes:content:pushType:style:alertConfiguration:start:)` is called like any request (in the foreground, or from a `LiveActivityIntent`); the system then starts the activity at `start` even if the app is in the background. It requires an `AlertConfiguration`, stays `.pending` until then, and counts toward the activity limit.
- **Transient (iOS 18+)**: `style: .transient` shows the activity only in the extended Dynamic Island while the person is in the task; it ends when they lock the device, collapse it, or leave the app. Use `.standard` otherwise.

## Updating

- `await activity.update(content)` for routine changes; `update(_:alertConfiguration:)` for important ones (it lights the screen, expands the Dynamic Island, shows a banner without it, and an alert on Apple Watch using `title` and `body`).
- Updates can come from the app in the background (for example from a `BackgroundTasks` task) or from push. Use both: pushes can be missed.
- Advance `staleDate` with each update so the UI can mark outdated data.

## Ending

```swift
await activity.end(ActivityContent(state: finalState, staleDate: nil), dismissalPolicy: .default)
```

- **Always pass the final state**: the ended activity stays on the Lock Screen.
- Dismissal: `.default` (up to 4 hours after it ends), `.immediate`, or `.after(date)` within that 4-hour window.
- **Durations:** an activity can be active for up to **8 hours**; the system then ends it and removes it from the Dynamic Island. It can stay on the Lock Screen up to **4 more hours** (12 hours maximum).
- A person can remove it from the Lock Screen at any time (`activityState == .dismissed`): this doesn't cancel their order or task.

## Reconciling after relaunch

The app can be killed while activities run. At launch:

- Iterate `Activity<DeliveryAttributes>.activities`, match each to your data by an ID stored in the attributes, update or end it, and restart observers (`activityStateUpdates`, `contentUpdates`, `pushTokenUpdates`).
- Observe `Activity<…>.activityUpdates` to learn about activities started outside the app (push-to-start, intents). Start these observers in `App.init` or the app delegate, not in a view: background launches have no UI (see `push-notifications.md`).
- End activities whose task is finished. Never leave orphans.

## Rules

- **Don't start duplicates**: check `activities` for an existing activity for the same task whose `activityState` is `.active`, `.stale` or `.pending`. Ended activities stay in `activities` while they remain on the Lock Screen and must not block a new one.
- **Limits exist per app and per device, include scheduled activities, and aren't documented as numbers**: handle failures gracefully.
- **States**: `.pending` (scheduled, iOS 26+), `.active`, `.stale`, `.ended`, `.dismissed`. Switch with `@unknown default`. React to `.ended` and `.dismissed` by stopping server pushes for that activity.
