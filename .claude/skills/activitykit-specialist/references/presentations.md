# Presentations

**SDK Version:** `ActivityConfiguration`, `DynamicIsland`: iOS 16.1. `contentMargins(_:_:for:)` on `DynamicIsland`: iOS 16.1. `supplementalActivityFamilies(_:)` and `activityFamily`: iOS 18 (macOS and Mac Catalyst 27.3); rendered in the watchOS 11+ Smart Stack. `isDynamicIslandLimitedInWidth`: iOS 27 (see `changes-in-27.md`).

**Support every presentation.** The system picks the right one per place and device: the Lock Screen view (also the banner on devices without a Dynamic Island, and StandBy), the Dynamic Island compact leading and trailing, minimal and expanded views, the Apple Watch Smart Stack and CarPlay (compact by default), and the Mac menu bar.

```swift
struct DeliveryLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DeliveryAttributes.self) { context in
            DeliveryContentView(context: context)          // switches on activityFamily, below
                .widgetURL(URL(string: "myapp://order/\(context.attributes.orderID)"))   // Lock Screen
                .activityBackgroundTint(Color.black.opacity(0.4))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { RestaurantLogo(name: context.attributes.restaurant) }
                DynamicIslandExpandedRegion(.trailing) { ETAView(eta: context.state.eta) }
                DynamicIslandExpandedRegion(.bottom) { StatusBar(status: context.state.status) }
            } compactLeading: {
                StatusIcon(status: context.state.status)
            } compactTrailing: {
                ETACountdown(start: context.state.etaWindowStart, eta: context.state.eta)
            } minimal: {
                StatusIcon(status: context.state.status)
            }
            .widgetURL(URL(string: "myapp://order/\(context.attributes.orderID)"))   // Dynamic Island
            .keylineTint(.orange)
        }
        .supplementalActivityFamilies([.small, .medium])      // iOS 18+: see below
    }
}

/// The content closure renders the Lock Screen (.medium), and the Apple Watch and CarPlay
/// layout (.small) once supplementalActivityFamilies declares it.
struct DeliveryContentView: View {
    @Environment(\.activityFamily) private var family
    let context: ActivityViewContext<DeliveryAttributes>

    var body: some View {
        switch family {
        case .small:
            CompactDeliveryView(state: context.state)
        case .medium:
            DeliveryLockScreenView(state: context.state, isStale: context.isStale)
        @unknown default:
            DeliveryLockScreenView(state: context.state, isStale: context.isStale)
        }
    }
}

/// A timer range must never be inverted: an ETA in the past would crash the extension.
struct ETACountdown: View {
    let start: Date          // stored in ContentState when the ETA was computed
    let eta: Date

    var body: some View {
        if eta > start {
            Text(timerInterval: start...eta, countsDown: true)
                .monospacedDigit()
                .frame(maxWidth: 44)
        } else {
            Text("Late")
        }
    }
}
```

The views are your own; `etaWindowStart` is defined in `attributes-and-content.md`. This sample uses iOS 18 APIs (`supplementalActivityFamilies`, `activityFamily`): it doesn't compile with a lower deployment target unless split as described under Apple Watch and CarPlay. The countdown stops at zero on its own once `eta` passes.

## Dynamic Island

- **Compact leading and trailing** together describe one piece of information. Keep them tiny: an icon and a short value.
- **Minimal**: one glyph, used on most devices when several apps have activities (on iPhone 18 Pro, two apps get reduced-width compact instead).
- **Expanded**: regions `.leading`, `.trailing`, `.center` (below the camera), `.bottom`. `DynamicIslandExpandedRegion(_:priority:content:)` lets one region take full width; `.dynamicIsland(verticalPlacement: .belowIfTooWide)` moves wide leading or trailing content below the camera.
- **Reduced width** (iPhone landscape, iPhone Duo, or two activities side by side on iPhone 18 Pro): adapt with `isDynamicIslandLimitedInWidth` on iOS 27; if nothing fits, show the minimal view as compact leading and an empty compact trailing view (the system hides it).
- The Dynamic Island background is always black: tint the border with `keylineTint(_:)`, not the background.

## Lock Screen

- Height above **160 points** may be truncated.
- Background: `activityBackgroundTint(_:)` (choose a tint that reads in both light and dark, or vary it by color scheme), and `activitySystemActionForegroundColor(_:)` for the system end button.
- StandBy scales this view to full screen: detect it with `@Environment(\.isActivityFullscreen)` and provide high-resolution assets.
- Always-On displays render it dimmed, as if in dark mode: check `isLuminanceReduced`.

## Apple Watch and CarPlay

- By default they use the compact leading and trailing views. Declare `.supplementalActivityFamilies([.small])` to provide a custom small layout, and `.medium` to adapt the Lock Screen view. The `.small` layout is rendered by the **Lock Screen (content) closure**: switch on `@Environment(\.activityFamily)` there, not in the compact closures. Without that switch, the full Lock Screen layout renders on the watch and in CarPlay.
- The modifier is iOS 18+: with a lower deployment target, provide the configuration with and without it (for example two `Widget` types chosen in the `WidgetBundle` behind `#available`). CarPlay presentation arrived with iOS 26.
- Buttons and toggles don't perform actions in CarPlay.

## Animations and time

- System timing applies: `withAnimation` and `.animation(_:value:)` don't drive Live Activity updates (Apple's article also mentions custom timing curves; test before relying on them). The system animates content changes. Use transitions (`.opacity`, `.move(edge:)`, `.slide`, `.push(from:)`) and `.contentTransition(.numericText(countsDown:))`.
- For countdowns use `Text(timerInterval:countsDown:)` or `ProgressView(timerInterval:countsDown:)`, which run without updates. Constrain their width, and **never build an inverted range** (`Date.now...eta` traps once `eta` is past): store a start date, and branch when the end is in the past.
- Margins: prefer the defaults; `DynamicIsland.contentMargins(_:_:for:)` adjusts them per mode.
- Add accessibility labels to every presentation.
