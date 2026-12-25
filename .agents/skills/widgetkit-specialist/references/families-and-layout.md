# Families and layout

**SDK Version:** `WidgetFamily`: iOS 14, macOS 11, watchOS 9, visionOS 26. Accessory families: iOS 16, watchOS 9; `accessoryCircular` and `accessoryRectangular` also visionOS 27. `systemExtraLarge`: iPadOS 15, macOS 14. `systemExtraLargePortrait`: visionOS 26; **iOS, iPadOS, macOS 27**. `containerBackground(for:)`: iOS 17.

## Families

| Family | Where |
| --- | --- |
| `systemSmall`, `systemMedium`, `systemLarge` | Home Screen, Today View, macOS desktop and Notification Center, StandBy (small), visionOS; `systemSmall` also in CarPlay (iOS 26) |
| `systemExtraLarge` | iPad Home Screen, macOS, visionOS |
| `systemExtraLargePortrait` | visionOS 26; iPhone Home Screen, iPhone and iPad Today View, macOS desktop from 27 |
| `accessoryCircular`, `accessoryRectangular`, `accessoryInline` | iPhone and iPad Lock Screen, watchOS complications and Smart Stack; circular and rectangular list visionOS 27 availability |
| `accessoryCorner` | watchOS watch face corners |

- Declare families with `.supportedFamilies([...])`; support as many as make sense, reusing one provider and switching the view on `@Environment(\.widgetFamily)`.
- **Adding `systemExtraLargePortrait`** for iOS or macOS 27 apps that deploy earlier: the case only exists on 27, so build the families array conditionally:

```swift
private var families: [WidgetFamily] {
    #if os(watchOS)
    // System families don't exist on watchOS.
    return [.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner]
    #else
    var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
    if #available(iOS 27.0, macOS 27.0, *) {
        families.append(.systemExtraLargePortrait)
    }
    return families
    #endif
}
// .supportedFamilies(families)
```

## Layout

- **Sizes vary by device**: never hard-code dimensions. Use flexible stacks, `ViewThatFits`, and `context.displaySize` in the provider when needed.
- **Content margins** (iOS 17+): the system adds margins around the content. Don't add your own outer padding on top; use `.contentMarginsDisabled()` on the configuration only for edge-to-edge content (images), and read `@Environment(\.widgetContentMargins)` to inset text.
- **`containerBackground(for: .widget) { … }` is required** from iOS 17 / macOS 14 for the background: without it, the widget shows an error placeholder in many contexts. It also lets the system remove the background (StandBy, tinted, clear, iPad Lock Screen).
- **Lock Screen accessory widgets** render monochrome: design with shapes and text, use `AccessoryWidgetBackground()` for the standard backdrop in circular and rectangular families.
- **Text**: keep it short, use `minimumScaleFactor` sparingly, support Dynamic Type sizes within reason.
- **Taps**: to open the app, `systemSmall` supports one URL (`widgetURL`); larger families can use several `Link`s. Interactive buttons and toggles work in every system family (see `interactivity.md`).
