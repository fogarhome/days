# Changes in the 27 SDKs

**SDK Version:** `isDynamicIslandLimitedInWidth`: iOS 27, iPadOS 27, Mac Catalyst 27.3, macOS 27.3. ActivityKit on macOS and Mac Catalyst: 27.3 (beta at the time of writing; check the release status before shipping).

These changes come from the symbol documentation and Apple's articles; verify against the current ActivityKit documentation for anything newer.

## Reduced-width Dynamic Island (iOS 27)

The system can render compact and minimal presentations with limited width: iPhone in landscape, iPhone Duo, and iPhone 18 Pro, which shows **two Live Activities side by side** in the Dynamic Island, each in compact leading and trailing at reduced width.

```swift
@available(iOS 27.0, *)          // multiplatform extension: add macOS 27.3, macCatalyst 27.3
struct ETACompactView: View {
    @Environment(\.isDynamicIslandLimitedInWidth) private var isLimited
    let eta: Date

    var body: some View {
        if isLimited {
            Image(systemName: "clock")                      // short, graphic
        } else {
            Text(eta, style: .time)
        }
    }
}
```

- The property only exists on iOS 27+. At the call site:

```swift
if #available(iOS 27.0, *) {
    ETACompactView(eta: context.state.eta)
} else {
    Text(context.state.eta, style: .time)
}
```
- If no compact layout fits, use the minimal view as compact leading and an empty compact trailing view; the system hides the empty view.
- Test with two activities from different apps.

## Live Activities started by Mac apps (macOS 27.3)

- On macOS 26 to 27.2, Live Activities that start on a paired iPhone or iPad appear automatically in the Mac menu bar (people open the app through iPhone Mirroring), using the unchanged compact, minimal and expanded presentations.
- From macOS 27.3, `Activity`, `ActivityAuthorizationInfo`, scheduled requests and the related WidgetKit APIs list macOS 27.3 and Mac Catalyst 27.3: Mac apps can start their own activities, shown in the menu bar.
- Guard Mac code with `#available(macOS 27.3, macCatalyst 27.3, *)` (Catalyst otherwise evaluates the iOS version); check that every API you use (for example `LiveActivityIntent` on Catalyst) lists your platform; keep iPhone mirroring in mind (a universal app's iPhone activity may already appear on the Mac).
- Details such as menu bar sizes and interaction rules were still being documented in the beta: verify against the current ActivityKit documentation before relying on them.

## API label

The scheduled request is `request(attributes:content:pushType:style:alertConfiguration:start:)` (iOS 26, macOS 27.3). A `startDate:` variant appears in the documentation as iOS 26.0 only: don't use it.
