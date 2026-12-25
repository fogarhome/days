# Testing and debugging

**SDK Version:** Xcode previews for Live Activities (`#Preview(_:as:using:)` with content states): Xcode 15, iOS 17.

## Previews

```swift
#Preview("Lock Screen", as: .content, using: DeliveryAttributes.preview) {
    DeliveryLiveActivity()
} contentStates: {
    DeliveryAttributes.ContentState(status: .preparing, etaWindowStart: .now, eta: .now.addingTimeInterval(1800))
    DeliveryAttributes.ContentState(status: .onTheWay, etaWindowStart: .now, eta: .now.addingTimeInterval(600))
}
```

Use `.content` (Lock Screen), `.dynamicIsland(.compact)`, `.dynamicIsland(.expanded)` and `.dynamicIsland(.minimal)` to preview each presentation. `DeliveryAttributes.preview` is a static sample you define.

## Common failures

| Symptom | Likely cause |
| --- | --- |
| `request` throws | Live Activities disabled for the app, `NSSupportsLiveActivities` missing, too many activities, app in the background without a `LiveActivityIntent` |
| Activity starts but shows nothing | `ActivityConfiguration` not listed in the `@main` `WidgetBundle`, copies of the attributes type that diverge between app and extension (different type name, fields or field types), image asset larger than the presentation, crash in the extension (for example an inverted timer range) |
| Push updates ignored | Wrong `apns-topic` suffix or push type, `content-state` doesn't decode (custom encoding, wrong date format, renamed field), old `timestamp`, payload over 4 KB, activity already ended |
| Updates throttled | Too many priority-10 pushes; use priority 5 or enable frequent updates |
| Stale content after hours | No updates and no `staleDate` handling; the 8-hour limit was reached |
| Orphaned activities | App killed; no reconciliation of `Activity.activities` at launch |

## Rules

- **Test on device** for the Dynamic Island, StandBy, Apple Watch and the Always-On display.
- **Test two activities at once**, from your app and from another app, for minimal and reduced-width layouts.
- **Read device logs** in Console for `liveactivitiesd`, `apsd` and `chronod`.
