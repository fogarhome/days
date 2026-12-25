---
name: native-ios-design
description: Rules for making a SwiftUI screen look and behave like a polished native iOS 26+ app - Dynamic Type up to AX5, where Liquid Glass belongs, colour roles and contrast, SF Symbols, reduced motion. Use when building or polishing SwiftUI views, together with ios-design-guidelines.
---

# Native iOS design

Partial copy of [yapsgg/native-ios-design](https://github.com/yapsgg/native-ios-design): only the
parts our other skills do not cover. Read the reference you need, not all of them.

- `references/typography.md`: text styles, roles, and what breaks at accessibility sizes.
- `references/liquid-glass.md`: glass is for controls and navigation; content stays opaque.
- `references/color-and-icons.md`: colour roles, contrast, SF Symbols, app icon.
- `references/accessibility.md`: VoiceOver, motion, contrast settings, haptics.
- `templates/*.swift`: examples. They assume a chat app: take the pattern, not the names or colours.

The repo's own design system wins: use its tokens and components instead of the templates.
For the full HIG, use `ios-design-guidelines`; for the glass API, `swiftui-liquid-glass`.
Touch targets are 44 x 44 pt.
