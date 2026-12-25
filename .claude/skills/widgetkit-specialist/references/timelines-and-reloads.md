# Timelines and reloads

**SDK Version:** `TimelineProvider`: iOS 14, macOS 11, watchOS 9. `AppIntentTimelineProvider` (async): iOS 17, macOS 14, watchOS 10.

WidgetKit asks the provider for a **timeline**: an array of entries (each with a `date` and the data to render) plus a **reload policy**. The system renders each entry's view at its date. The extension doesn't run in between.

```swift
struct GoalEntry: TimelineEntry {
    let date: Date
    let progress: Double
}

struct GoalProvider: TimelineProvider {
    func placeholder(in context: Context) -> GoalEntry {
        GoalEntry(date: .now, progress: 0.5)                // synchronous, no I/O
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (GoalEntry) -> Void) {
        completion(GoalEntry(date: .now, progress: context.isPreview ? 0.7 : SharedStore.progress()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<GoalEntry>) -> Void) {
        let now = Date.now
        // One entry per hour for the next 6 hours, then ask again.
        let entries = (0..<6).map { hour in
            GoalEntry(date: now.addingTimeInterval(Double(hour) * 3600),
                      progress: SharedStore.projectedProgress(at: hour))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
```

`SharedStore` stands for your own reader of app group data (see `architecture-and-data.md`).

## Reload policies

| Policy | Use |
| --- | --- |
| `.atEnd` | Ask for a new timeline after the last entry (default) |
| `.after(date)` | Ask at a known date (market opens Monday, end of day) |
| `.never` | Don't ask; the app reloads with `WidgetCenter` or a push |

With `.after(date)` at a fixed time, every device may reload at once: if the reload hits your server, add jitter.

## The budget

- Each widget instance has a **daily budget**, typically **40 to 70 reloads** for a frequently viewed widget, roughly every 15 to 60 minutes. Rarely seen widgets get fewer.
- Keep entries **at least about 5 minutes apart**, and as far apart as the content allows. Generate as many future entries as you can predict.
- **Not counted** against the budget: the app is in the foreground; the app has an active audio or navigation session or is the Now Playing app; an App Intent ran from the widget (button or toggle); the widget animates; the locale, Dynamic Type or accessibility settings change. StandBy refreshes at a system rate that doesn't count either.
- Don't reload for appearance or locale changes: the system re-renders automatically.

## Reloading from the app

- `WidgetCenter.shared.reloadTimelines(ofKind:)` when data that a widget shows changes; `reloadAllTimelines()` for global changes (sign-out).
- Reload when the data actually changed, not on every app launch or every save. Coalesce bursts.
- For configurable widgets, `WidgetCenter.shared.currentConfigurations()` (async: iOS 18, macOS 15, watchOS 11) or `getCurrentConfigurations(_:)` on earlier systems tells you which configurations exist, so you only reload kinds that show the changed item.

## Showing time without reloading

Use SwiftUI's live date formats, which update without reloads: `Text(date, style: .timer)`, `.relative`, `.offset`, `Text(timerInterval:countsDown:)`, `ProgressView(timerInterval:countsDown:)`. Never create an entry per second or per minute for a countdown. Timer and relative text take their maximum width: constrain them with a frame or `multilineTextAlignment`, or on iOS 18+ use `Text(.currentDate, format: .timer(...))` and the `.reference` / `.stopwatch` formats.

**Never call `Date()` or `.now` in a widget view's body**: views are rendered ahead of time. Use `entry.date`.

## Network

The extension can use `URLSession` in `getTimeline`, but it has limited time: fetch with a short timeout, fall back to cached data, and call the completion handler on every path. Prefer having the app (or a background task) prefetch into the app group. For downloads that may outlive the provider call, use a background `URLSession` and attach `.onBackgroundURLSessionEvents(matching:_:)` to the widget configuration; in `urlSessionDidFinishEvents(forBackgroundURLSession:)`, store the data, reload with `WidgetCenter`, and call the stored completion handler. For server-driven changes, see `relevance-and-push.md`.

## Rules

- **Always call the completion handler**, exactly once, including on errors (with cached or placeholder data). A provider that never completes leaves the widget stale.
- **Live, ephemeral content** (a delivery, a game score) belongs in a Live Activity, not in frequent widget reloads.
- **Use `context.family`** and `context.displaySize` to prepare per-size data, and `context.isPreview` for the gallery.
