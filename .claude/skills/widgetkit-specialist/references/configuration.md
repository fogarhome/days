# Configuration

**SDK Version:** `StaticConfiguration`: iOS 14. `AppIntentConfiguration`, `WidgetConfigurationIntent`, `AppIntentTimelineProvider`: iOS 17, macOS 14, watchOS 10. `IntentConfiguration` (SiriKit intents): iOS 14, superseded by App Intents.

## Static or configurable

| Widget | Use |
| --- | --- |
| No options | `StaticConfiguration(kind:provider:content:)` with a `TimelineProvider` |
| People choose what it shows | `AppIntentConfiguration(kind:intent:provider:content:)` with an `AppIntentTimelineProvider` |

```swift
struct SelectListIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Select List"

    @Parameter(title: "List")
    var list: ListEntity?                     // an AppEntity with a query
}

struct ListProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ListEntry { .placeholder }

    func snapshot(for configuration: SelectListIntent, in context: Context) async -> ListEntry {
        await ListEntry.load(configuration.list, preview: context.isPreview)
    }

    func timeline(for configuration: SelectListIntent, in context: Context) async -> Timeline<ListEntry> {
        let entry = await ListEntry.load(configuration.list, preview: false)
        return Timeline(entries: [entry], policy: .never)   // the app reloads when the list changes
    }
}

struct ListWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ListWidget", intent: SelectListIntent.self, provider: ListProvider()) { entry in
            ListWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("List")
        .description("Shows the items of a list.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
```

`ListEntity`, `ListEntry` and `ListWidgetView` are your own types.

## Rules

- **The `kind` string is the widget's identity.** Changing it removes every placed instance from people's screens. Keep it stable forever.
- **Configuration identity is persisted too.** Every placed widget stores its intent type, parameter names and selected entity IDs. Renaming or moving the `WidgetConfigurationIntent` type, renaming or retyping a `@Parameter`, or changing an `AppEntity`'s ID scheme resets placed widgets to defaults; `EntityQuery.entities(for:)` must keep resolving old IDs.
- **Keep configuration to one or two parameters with good defaults.** A configurable widget must render something useful before anyone edits it (`nil` parameter → a sensible default).
- **Parameters that pick app data are `AppEntity` values** with an `EntityQuery`; the query runs in the extension, so it must read from the app group.
- **Placeholder is synchronous and does no I/O.** Snapshot is what the gallery shows: return quickly with realistic sample data when `context.isPreview` is true.
- **Group widgets in a `WidgetBundle`** marked `@main`; a bundle can also contain controls and Live Activities.
- **Migrating from SiriKit `IntentConfiguration`:** adopt `AppIntentConfiguration` with `CustomIntentMigratedAppIntent` so existing placed widgets keep their configuration. Keep the same `kind`.
- **Recommendations (watchOS):** `recommendations()` offers preconfigured variants on platforms without a configuration UI. Before watchOS 26, a configurable watchOS widget with no recommendations doesn't appear in the picker; on watchOS 26+, return `[]` from `recommendations()` to make the widget configurable on the watch; keep returning recommendations for earlier watchOS versions, gated with `#available`.
