# Resolved issues in 27

**SDK Version:** iOS 27.0 release notes.

- **Null unit conversion** (171273931, FB22066297): a null unit could incorrectly convert to `count` and `percent` units. Fixed. If older code relied on that conversion (for example reading a unitless value as `.count()` or `.percent()`), check conversions with `HKQuantity.is(compatibleWith:)` and use the type's documented unit.
- Limited history also explains "missing" older data on 27 devices: check `earliestAuthorizedSampleDate(for:)` before suspecting a query bug.
