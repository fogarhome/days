# Authorization and privacy

**SDK Version:** HealthKit: iOS 8, watchOS 2, iPadOS 17 (Health store on iPad), visionOS 1, macOS 13 (framework present; no Health store on Mac). `requestAuthorization(toShare:read:)` async: iOS 15. SwiftUI `healthDataAccessRequest(store:shareTypes:readTypes:trigger:completion:)`: iOS 17 (import SwiftUI and HealthKitUI).

## Setup

1. Add the **HealthKit** capability (`com.apple.developer.healthkit`). Clinical records and some types need extra access (`com.apple.developer.healthkit.access`).
2. Add `NSHealthShareUsageDescription` (reading) and `NSHealthUpdateUsageDescription` (writing) with specific explanations. Missing keys **crash the app** on the first request (an exception, not a thrown error; `do/catch` won't help).
3. Check `HKHealthStore.isHealthDataAvailable()` before any other call; it's `false` on Mac and some iPads.

## Requesting

```swift
import HealthKit

let store = HKHealthStore()      // one for the app's lifetime

func requestStepsAccess() async throws {
    guard HKHealthStore.isHealthDataAvailable() else { return }
    let steps = HKQuantityType(.stepCount)
    try await store.requestAuthorization(toShare: [], read: [steps])
}
```

- **Ask when the feature needs it**, for only the types it uses. The sheet appears once per type; later calls for the same types return immediately without UI.
- The call **succeeds even when the person denies everything**: success means the request was handled, not that access was granted.
- In SwiftUI, `healthDataAccessRequest(store:shareTypes:readTypes:trigger:completion:)` presents the sheet when `trigger` changes.
- People change permissions any time in Settings › Privacy & Security › Health or in the Health app. There's no deep link to that page; tell people where to go.

## What the app can know

| Question | Answer |
| --- | --- |
| Can I write this type? | `store.authorizationStatus(for: type)`: `.sharingAuthorized`, `.sharingDenied`, `.notDetermined` (sharing only) |
| Can I read this type? | **Unknown by design.** Denied reads return only samples your app saved |
| Would a request show the sheet? | `try await store.statusForAuthorizationRequest(toShare:read:)` (`.shouldRequest`, `.unnecessary`, `.unknown`) |

Design for that: show "no data yet" states that also suggest checking permissions, never "you have no steps".

## Rules

- **Don't block the app** behind Health permissions unless Health data is the app's purpose.
- **Writes before authorization** fail with `HKError.Code.errorAuthorizationNotDetermined`; denied writes with `.errorAuthorizationDenied`.
- **Guest User on Apple Vision Pro**: the guest can read data the owner authorized, can't authorize new types (the sheet doesn't appear, the request fails silently), and saves fail with `.errorNotPermissibleForGuestUserMode`. Ignore that error for passive saves; explain it for explicit ones. `authorizationStatus(for:)` still reports the owner's authorization during a Guest User session, so don't rely on it there. iPhone and iPad apps running on visionOS get `errorHealthDataRestricted` instead.
- **iOS 27 adds limited history** (people can grant only the last 30 days): see the healthkit-whats-new-27 skill.
- **App Review**: health data can't be used for advertising or sold, must not be stored in iCloud outside HealthKit, and requires a privacy policy.
