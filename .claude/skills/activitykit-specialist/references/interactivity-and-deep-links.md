# Interactivity and deep links

**SDK Version:** buttons and toggles with App Intents in Live Activities: iOS 17. `LiveActivityIntent`: iOS 17.

## Buttons and toggles

Use `Button(intent:)` and `Toggle(isOn:intent:)` in Lock Screen and expanded presentations, as in widgets (see the widgetkit-specialist skill, interactivity).

- An intent that changes a Live Activity should conform to **`LiveActivityIntent`**: it runs in the **app's** process (launched in the background if needed), where it can call `activity.update(…)` or `end(…)`.
- Find the activity in `perform()` through `Activity<…>.activities`, matched by an ID passed as an intent parameter.
- Add the intent to both the app and the widget extension targets. Everything `perform()` references must then compile in both: put it in a shared framework, or hide the app-only work behind a protocol the app target provides.
- Buttons and toggles don't perform actions in CarPlay.

```swift
/// Takeout: the person collected the order themselves, so the task is over.
struct MarkCollectedIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Collected"
    @Parameter(title: "Order ID") var orderID: String

    init() {}
    init(orderID: String) { self.orderID = orderID }

    func perform() async throws -> some IntentResult {
        try await OrderService.shared.markCollected(orderID)
        if let activity = Activity<DeliveryAttributes>.activities.first(where: { $0.attributes.orderID == orderID }) {
            var finalState = activity.content.state
            finalState.status = .collected
            await activity.end(ActivityContent(state: finalState, staleDate: nil), dismissalPolicy: .default)
        }
        return .result()
    }
}
```

`OrderService` stands for your app code. An intent for an intermediate step (for example "ready") calls `activity.update(…)` instead, and only the final step ends the activity.

## Starting from an intent

A `LiveActivityIntent` can also **start** an activity while the app is in the background (from Siri, Shortcuts, a control or a widget button). Call `Activity.request` in `perform()`.

## Deep links

- With no deep link, tapping opens the app with an `NSUserActivity` whose `activityType` is `NSUserActivityTypeLiveActivity`; handle it in `onContinueUserActivity`.
- Set `widgetURL(_:)` both on the Lock Screen view (the `View` modifier) and on the `DynamicIsland` (compact, minimal, expanded). Compact leading and trailing must open the same screen.
- In the expanded presentation, `Link` can provide several destinations.
- In CarPlay, tapping opens the app only if it supports CarPlay.

## Apple Watch

Tapping an activity on the watch offers to open the iPhone app. To open the watchOS app instead, add `Supports Launch for Live Activity Attribute Types` (`WKSupportsLiveActivityLaunchAttributeTypes`) to the watchOS app's Info.plist: empty for all attribute types, or list the types.
