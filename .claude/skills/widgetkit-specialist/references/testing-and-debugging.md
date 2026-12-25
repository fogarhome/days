# Testing and debugging

**SDK Version:** `#Preview(_:as:widget:timeline:)` and related widget preview macros: Xcode 15, iOS 17.

## Previews

```swift
#Preview(as: .systemSmall) {
    GoalWidget()
} timeline: {
    GoalEntry(date: .now, progress: 0.2)
    GoalEntry(date: .now, progress: 0.9)
}
```

- Preview every supported family, light and dark, and the rendering modes (the canvas has a rendering mode control).
- Add previews for empty and error states, not only the happy path.

## Running and debugging

- Run the **widget extension scheme**: Xcode shows the widget on the iPhone Home Screen, the iPad Today View, or in the WidgetKit Simulator app on Mac, and attaches the debugger. Choose what it shows with the scheme's environment variables `_XCWidgetKind` (which widget in a bundle), `_XCWidgetFamily` (`small`, `medium`, `large`, `extralarge`) and `_XCWidgetDefaultView` (WidgetKit Simulator). For accessory and Lock Screen widgets and complications, build and run the app target, then add the widget by hand.
- **The reload budget isn't enforced while the extension runs under Xcode's debugger.** Verify refresh behavior from a normal launch, with developer mode off.
- **WidgetKit developer mode** (Settings › Developer on device) relaxes system limits such as Smart Stack rotation and suggestions while testing (and, from experience, reload throttling). Don't conclude from developer-mode behavior that refresh rates will hold in production.
- Log with `Logger` in the extension and read the logs in Console, filtering by the extension's process.

## Common failures

| Symptom | Likely cause |
| --- | --- |
| Widget never appears in the gallery | Extension not embedded in the app, missing `@main` `WidgetBundle`, deployment target higher than the device |
| Blank or "unable to load" widget | Missing `containerBackground`, crash or memory limit exceeded in the extension, provider never called its completion |
| Data never updates | App group not shared or wrong identifier, no `reloadTimelines` after app writes, `.never` policy without reloads |
| Widgets disappeared after an update | The `kind` string changed |
| Configured widgets reset to defaults after an update | The intent type, a parameter name or an entity ID scheme changed |
| App Store upload flags the extension's version | Extension's `CFBundleShortVersionString` / `CFBundleVersion` don't match the app's |
| Interactive button does nothing | Intent not in a target the extension links, `perform()` writes somewhere the provider doesn't read |
| Image turns into a flat shape in tinted or clear mode | Image without `widgetAccentedRenderingMode(_:)` (`.fullColor` on iOS and iPadOS) |

## Rules

- **Test on device** for reload timing, memory limits and Lock Screen rendering; the simulator is lenient.
- **Test after a fresh install** (no shared data yet) and after an app update (old shared data, possibly an old store schema).
