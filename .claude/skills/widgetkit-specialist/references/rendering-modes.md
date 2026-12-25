# Rendering modes, tinted and clear appearances

**SDK Version:** `widgetRenderingMode`: iOS 16, macOS 13, watchOS 9, visionOS 26. `widgetAccentable(_:)`: iOS 16, macOS 13 (accenting on iOS Home Screen from iOS 18). `widgetAccentedRenderingMode(_:)`: iOS 18, macOS 15, watchOS 11, visionOS 26. Liquid Glass tinted and clear Home Screen appearances: iOS 26, macOS 26. `showsWidgetContainerBackground`: iOS 17.

| Mode (`@Environment(\.widgetRenderingMode)`) | When |
| --- | --- |
| `.fullColor` | Default Home Screen, desktop |
| `.accented` | Tinted or clear Home Screen (iOS 18+, Liquid Glass in 26), tinted watch faces, macOS 26 tinted and clear desktop appearances |
| `.vibrant` | iPhone and iPad Lock Screen, macOS desktop widgets when not in focus (windows in front), StandBy at night |

In accented mode, the system splits the view into a **primary** group and an **accent** group, tints each, removes the container background and replaces it with a themed glass or tinted material.

## Adopting

- Put the background in `containerBackground(for: .widget)` so it can be removed.
- Mark the elements that should take the accent color with `.widgetAccentable()`. `widgetAccentable(false)` on a subview doesn't take it back out of an accented parent.
- For images, choose how they render in accented mode with `Image.widgetAccentedRenderingMode(_:)`: it is declared on `Image`, so call it on the image itself (after `.resizable()`, before modifiers that return `some View`), and don't put it inside a `widgetAccentable()` group. Passing `nil` keeps the default. `WidgetAccentedRenderingMode` has exactly four values: `.fullColor` (keeps the image's colors, for photos and artwork such as book covers; **takes effect only on iOS and iPadOS**), `.accented`, `.desaturated` and `.accentedDesaturated`. Without it, an opaque image renders as a flat tinted shape.
- Adapt the layout when needed:

```swift
@Environment(\.widgetRenderingMode) private var renderingMode
var body: some View {
    VStack(alignment: .leading) {
        Text(entry.title).font(.headline).widgetAccentable()
        if renderingMode == .fullColor {
            Text(entry.detail)            // decorative colors only in full color
                .foregroundStyle(.orange)
        } else {
            Text(entry.detail)
        }
    }
}
```

## Rules

- **Test every mode**: full color, tinted, clear, dark, Lock Screen, StandBy, and on macOS where iPhone widgets also appear.
- **Don't encode meaning in color alone**: in accented mode, colors disappear.
- **`containerBackgroundRemovable(false)`** keeps the background, but excludes the widget from contexts that require removable backgrounds (for example, a small widget without a removable background doesn't appear in the iPad Lock Screen gallery). Use it only when the background is the content.
- In custom elements, Liquid Glass effects (`glassEffect`) follow the SwiftUI rules; keep them minimal in widgets.
