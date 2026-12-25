---
name: healthkit-whats-new-27
description: "What changed in HealthKit with the iOS 27, iPadOS 27, watchOS 27, visionOS 27 and macOS 27 SDKs. Consult when an app built with the 27 SDK reads Health data, tracks workouts or records reproductive health, or when users report missing history after updating to iOS 27. Covers: limited history authorization (people can grant only the past 30 days), earliestAuthorizedSampleDate(for:) and adjusting query start dates, the research entitlement (27.2); workout zones for heart rate and cycling power (HKWorkoutZoneConfiguration, HKWorkoutZoneGroup, preferredWorkoutZoneConfiguration(for:), setCustomZoneConfiguration(_:for:), live zone updates through HKLiveWorkoutBuilderDelegate); menopausal state and bleeding after menopause types; resolved issues. Use with healthkit-specialist for general HealthKit guidance."
---

This guidance covers the HealthKit changes in the 27 SDKs (as of Xcode 27.2), grounded in Apple's documentation and release notes. Do not invent APIs beyond those listed in the references. Gate every new symbol with `#available` when the deployment target is lower than 27.

For general HealthKit guidance (authorization, queries, writes, workouts), load the healthkit-specialist skill.

# Guardrails

- **Every app reading Health data is affected** by limited history, even without code changes: re-check charts, baselines and "first use" logic against partial history.
- **The app can identify only the limited state.** Full access and denied access still look the same.
- **Zones are read-only for the person's settings**: an app can override zones for one workout, never change the person's preferred zones.

# References

Ordered by value.

- `references/limited-history.md`: **Anchor.** Use for any app that reads Health data. Covers the two-step permission sheet, `earliestAuthorizedSampleDate(for:)`, adjusting predicates, partial-data UX, and the research entitlement.
- `references/workout-zones.md`: Use for workout apps showing heart rate or power zones. Covers zone configuration types, preferred and custom zones, time in zone on saved workouts, and live zone updates.
- `references/menopause-types.md`: Use for cycle and reproductive health apps. Covers the menopausal state point-in-time samples, bleeding after menopause, and timeline interpretation.
- `references/resolved-issues.md`: Use when debugging unit conversion behavior that changed in 27.
