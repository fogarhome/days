# Controls

**SDK Version:** `ControlWidget`, `ControlWidgetButton`, `ControlWidgetToggle`, `StaticControlConfiguration`, `AppIntentControlConfiguration`: iOS 18, iPadOS 18. macOS 26 and watchOS 26.

Controls are small buttons and toggles people place in **Control Center**, on the **Lock Screen**, and on the **Action button**. They live in the widget extension (often in the same `WidgetBundle`) and run App Intents.

```swift
struct FocusTimerControl: ControlWidget {
    static let kind = "com.example.app.focus-timer"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: TimerValueProvider()) { isRunning in
            ControlWidgetToggle("Focus Timer", isOn: isRunning, action: SetTimerIntent()) { isOn in
                Label(isOn ? "Running" : "Stopped", systemImage: isOn ? "timer" : "timer.slash")
            }
        }
        .displayName("Focus Timer")
        .description("Start or stop the focus timer.")
    }
}

struct TimerValueProvider: ControlValueProvider {
    var previewValue: Bool { false }
    func currentValue() async throws -> Bool { await TimerState.isRunning() }   // read shared state
}
```

`SetTimerIntent` is a `SetValueIntent` with a `value` parameter; `TimerState` stands for your shared state.

## Rules

- **Button** (`ControlWidgetButton(action:)`) performs an action; **toggle** (`ControlWidgetToggle(isOn:action:)`) flips a state and needs a `SetValueIntent`.
- **Value providers** read the current state for display (`ControlValueProvider`, or `AppIntentControlValueProvider` for configurable controls with `AppIntentControlConfiguration`, whose intent is a `ControlConfigurationIntent`). Prefer shared state; a network fetch is allowed but must be short and fall back to the last known value.
- **Reload controls when state changes elsewhere**: `ControlCenter.shared.reloadControls(ofKind:)` or `reloadAllControls()`. Controls can also be updated by push (`ControlInfo.pushInfo`; see Apple's "Updating controls locally and remotely"); you don't need to reload them in response to a push. `ControlCenter.shared.currentControls()` lists the placed controls.
- **Opening the app**: use an intent conforming to `OpenIntent` (which requires a `target` parameter, an `AppEnum` or `AppEntity`), or one whose `supportedModes` includes a foreground mode (iOS 26+), and **set the intent's target membership to both the app and the widget extension**; otherwise the control does nothing.
- **The system re-queries the value when `perform()` returns**: finish and save the new state before returning. Don't set the `SetValueIntent`'s `value` yourself; the system sets it.
- **The `kind` is the control's identity**, like widgets: keep it stable.
- Controls show only a symbol and short title: pick SF Symbols with clear on/off variants.
- Check platform availability before adding controls to macOS or watchOS targets (26+).
