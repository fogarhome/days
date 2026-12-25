# Widgets on visionOS

**SDK Version:** visionOS 26.

Widgets on Apple Vision Pro are objects people place in their space, on walls or tables. Compatible iPhone and iPad widgets can also appear; a native visionOS widget extension can use the features below.

| Modifier | Values |
| --- | --- |
| `.supportedMountingStyles([...])` | `.elevated` (sits on a surface; default for horizontal surfaces), `.recessed` (set into a wall). Default: both |
| `.widgetTexture(_:)` | `.glass` (default), `.paper` (poster-like, good for extra large) |

- A widget that supports only `.recessed` can't be placed on horizontal surfaces.
- **Proximity:** read `@Environment(\.levelOfDetail)`: `.default` up close, `.simplified` from a distance. Show fewer, larger elements when simplified; the system animates between the two.
- **Families:** `systemSmall`, `systemMedium`, `systemLarge`, and `systemExtraLargePortrait` for extra large in native visionOS widgets (`systemExtraLarge` is for compatible iPhone and iPad apps). `accessoryCircular` and `accessoryRectangular` list visionOS 27 availability.
- **Shared iOS and visionOS code:** `widgetTexture(_:)` exists only on visionOS: wrap it in `#if os(visionOS)`. `supportedMountingStyles(_:)` exists on iOS, iPadOS and visionOS 26 only: in code shared with macOS or watchOS, guard it with `#if os(iOS) || os(visionOS)` (plus `#available(iOS 26, *)` when deploying earlier). `levelOfDetail` also exists on iOS 26, where it is always `.default`.
- **Rendering modes:** full color and accented apply as on iOS; keep the background in `containerBackground(for: .widget)` and check `showsWidgetContainerBackground`.

## Rules

- Design for distance: large type, high contrast, little text.
- Test both mounting styles and both detail levels in the simulator.
