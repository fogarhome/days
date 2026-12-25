# Attributes and content

**SDK Version:** `ActivityAttributes`: iOS 16.1. `ActivityContent` with `staleDate` and `relevanceScore`: iOS 16.2.

```swift
import ActivityKit

struct DeliveryAttributes: ActivityAttributes {
    // Dynamic data: changes with every update.
    struct ContentState: Codable, Hashable {
        var status: Status
        var etaWindowStart: Date     // when the ETA was computed (start of the countdown)
        var eta: Date
    }

    enum Status: String, Codable, Hashable {
        case preparing, readyForPickup, onTheWay, delivered, collected
    }

    // Static data: set once at start.
    let orderID: String
    let restaurant: String
}
```

## Rules

- **4 KB, static and dynamic combined**, for starts, updates and push payloads. Send identifiers and short strings, never images or large text.
- **Put the type in a target both the app and the widget extension compile** (a shared framework or both target memberships). The type name is also the `attributes-type` used by push-to-start: keep it stable.
- **The push payload is decoded with the default JSON strategies.** No custom date or key decoding strategies (`JSONDecoder` settings), and no `CodingKeys` that the server doesn't mirror. A custom `init(from:)` that keeps the same JSON shape is fine. Dates in a pushed `content-state` must use the default `Date` decoding (seconds since 2001-01-01, a `Double`): send that from the server, or model the field as a number you convert yourself.
- **Keep `ContentState` backward compatible**: activities started by an older app version, and payloads from your server, must still decode. Add optional fields; don't rename or remove.
- **Never send an enum case that older app versions don't know**: synthesized decoding throws on unknown raw values, so the update (or push-to-start) is silently dropped for everyone on that version. Gate new values by app version on the server, or give the enum an `unknown` case with a tolerant `init(from:)`.
- **Images**: reference assets bundled in the widget extension by name. They must not exceed the presentation size, or the activity may fail to start.

## Stale date and relevance

- `staleDate`: when the content becomes outdated. At that date `activityState` becomes `.stale` and `context.isStale` is `true`; show "last updated" or a muted UI. Advance it with each update.
- `relevanceScore`: when the app has several activities, the highest score shows in the Dynamic Island and orders them on the Lock Screen. Equal or missing scores: the first started wins. Use relative values (for example 100 vs 50) and keep track of what you assigned.
