# Menopausal state and bleeding after menopause

**SDK Version:** iOS, iPadOS, watchOS, visionOS, macOS 27.0: `HKCategoryTypeIdentifier.menopausalState`, `HKCategoryValueMenopausalState`, `HKCategoryTypeIdentifier.bleedingAfterMenopause`.

Both types are read/write, classified under Reproductive Health, with the standard category authorization.

## Menopausal state

- Values: `.menopause`, `.perimenopause`, `.none`. `.none` is a **confirmed** absence of menopausal state, not "unknown".
- Samples are **point-in-time**: start and end dates must be identical, or saving throws.

```swift
let type = HKCategoryType(.menopausalState)
let date = Date.now
let sample = HKCategorySample(type: type,
                              value: HKCategoryValueMenopausalState.perimenopause.rawValue,
                              start: date, end: date)
try await store.save(sample)
```

## Interpreting a timeline

Query sorted by `startDate`; each sample's state applies until the next sample. When several sources record different states on the same day, prefer menopause, then perimenopause, then none (the Health app's order). Decode with `HKCategoryValueMenopausalState(rawValue:)` and handle `@unknown default`.

**Limited history makes old samples invisible.** Before deriving the current state, call `earliestAuthorizedSampleDate(for: [HKCategoryType(.menopausalState)])`. If there's a boundary and no sample after it, the current state is **unknown**, not `.none`: don't change predictions; ask the person or invite them to log their state.

**Don't `switch` on the Optional** from `HKCategoryValueMenopausalState(rawValue:)`: `case .none` would match `nil`, not the menopausal value. Unwrap first (`guard let state = …`), or write `HKCategoryValueMenopausalState.none`.

Typical uses: stop period and fertility predictions after menopause, widen prediction ranges in perimenopause, surface relevant symptom logging.

## Bleeding after menopause

`HKCategoryType(.bleedingAfterMenopause)` uses the existing `HKCategoryValueVaginalBleeding` values (`unspecified`, `light`, `medium`, `heavy`).

## Rules

- Request these types only in apps whose feature is reproductive health tracking, with usage descriptions that say so.
- Older OS versions don't have the types: gate with `#available`.
