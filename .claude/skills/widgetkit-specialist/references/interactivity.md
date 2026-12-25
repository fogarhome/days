# Interactivity

**SDK Version:** interactive `Button` and `Toggle` with App Intents: iOS 17, macOS 14; interactive in watchOS widgets from watchOS 11 (the initializers compile from watchOS 10). `invalidatableContent()`: iOS 17. `widgetURL(_:)` and `Link`: iOS 14.

## Buttons and toggles

Only `Button` and `Toggle` initialized with an **App Intent** are interactive in widgets:

```swift
struct ToggleTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Task"

    @Parameter(title: "Task ID") var taskID: String
    @Parameter(title: "Done") var isDone: Bool

    init() {}
    init(taskID: String, isDone: Bool) {
        self.taskID = taskID
        self.isDone = isDone
    }

    func perform() async throws -> some IntentResult {
        // Set the target state, don't flip: repeated or overlapping taps stay correct.
        try await TaskStore.shared.setDone(id: taskID, isDone: isDone)   // writes to the app group
        return .result()
    }
}

// In the widget view:
Toggle(isOn: task.isDone, intent: ToggleTaskIntent(taskID: task.id, isDone: !task.isDone)) {
    Text(task.title)
}
```

`TaskStore` stands for your shared data layer.

- After `perform()` returns, WidgetKit **reloads the widget's timeline automatically** (not counted against the budget). Don't call `reloadTimelines` yourself for the same widget.
- `perform()` runs in the **widget extension's process** by default: it must read and write the app group, not the app's in-memory state. It runs in the **app's** process instead when the intent's `supportedModes` includes a foreground mode (iOS 26+; before 26, `openAppWhenRun`, now deprecated and an error when set in an extension) or it conforms to `AudioPlaybackIntent`, `ForegroundContinuableIntent`, `LiveActivityIntent` or `PushToTalkTransmissionIntent`: adding one of these moves where the code runs.
- **Widgets don't resolve parameters**: every `@Parameter` must be filled by the initializer you call in the view, as in the sample.
- **On a locked device, buttons and toggles are inactive.**
- Keep `perform()` fast; a long operation delays the update.
- `.invalidatableContent()` marks views that show state the intent is about to change, so the system can dim them until the new timeline arrives.
- A `Toggle`'s displayed state comes from the timeline entry; it flips optimistically, then the new entry confirms it.

## Where interactivity works

- All `system*` families; `accessoryCircular` and `accessoryRectangular` on iPhone and iPad (not `accessoryInline`); all families on watchOS 11+.
- On watchOS 11, `AccessoryWidgetGroup` shows up to three (optionally interactive) views in one widget.

## Opening the app

- `widgetURL(_:)`: one URL for the whole widget (the usual way to open a specific screen from `systemSmall` and accessory families; a button whose intent opens the app also works).
- `Link(destination:)`: several tap targets in medium and larger widgets.
- Handle the URL in the app with `onOpenURL` and route to the right screen. Use a custom scheme or universal link you own.

## Rules

- **No other gestures or controls work** (no `onTapGesture`, sliders, text fields, scroll views).
- **Add the intent to both the widget extension target and the app target** (Apple's guidance). If intents live in a shared framework or package, register its App Intents metadata (`AppIntentsPackage`) so the system finds them.
- **Make intents idempotent**: a tap can be delivered while a previous one is still running.
