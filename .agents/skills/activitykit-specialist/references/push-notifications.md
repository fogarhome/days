# ActivityKit push notifications

**SDK Version:** update and end by push: iOS 16.1. `NSSupportsLiveActivitiesFrequentUpdates`, `frequentPushesEnabled`: iOS 16.2. Push-to-start (`pushToStartToken`, `pushToStartTokenUpdates`): iOS 17.2. Channels (broadcast) and `input-push-token` / `input-push-channel` in start payloads: iOS 18.

Add the **Push Notifications** capability to the app. Live Activity tokens come only from ActivityKit, never from User Notifications registration.

## Tokens

- **Per activity**: start with `pushType: .token`, then observe `activity.pushTokenUpdates` (the token isn't available right after `request`). The token can change during the activity: send each new one to the server and invalidate the old one.
- **Encode tokens as hex** before sending them (update and push-to-start tokens are `Data`): `token.map { String(format: "%02x", $0) }.joined()`. `description` or base64 gives `BadDeviceToken`. Send the activity's `id` and your own identifier (the order ID) with each token so the server can map them.
- **Start the observers in `App.init` or `application(_:didFinishLaunchingWithOptions:)`**, as long-lived tasks: push-to-start and `LiveActivityIntent` launch the app in the background with no UI, so observers in a view's `.task` or `onAppear` never run, the update token is never sent, and the activity can't be updated or ended remotely.
- **Push-to-start (17.2+)**: observe `Activity<DeliveryAttributes>.pushToStartTokenUpdates` at launch, without starting an activity, and keep the server's copy current. When a push starts an activity, the app is woken in the background: observe `Activity<…>.activityUpdates` to get the new activity and its update token.
- **Channels (18+)**: create a channel per event on your server (broadcast capability, enabled on developer.apple.com), send the channel ID to the app, and start with `pushType: .channel(channelID)`. One push updates every subscribed device. Broadcast pushes can't start activities. Starting with an invalid channel ID fails. Channels are per environment (development and production can't share one), limited to 10,000 per app per environment (delete each one when its event ends), and their message storage policy is chosen at creation and can't change (No Message Stored for frequent updates; Most Recent keeps the latest message up to 8 hours).

## Request

**Token pushes** (`POST /3/device/<push token>` on the APNs host):

| Header | Value |
| --- | --- |
| `apns-push-type` | `liveactivity` |
| `apns-topic` | `<app bundle ID>.push-type.liveactivity` |
| `apns-priority` | `5` (doesn't count toward the budget) or `10` (immediate, counts) |
| `apns-expiration` | optional; whether APNs stores the push if the device is offline |

**Channel (broadcast) pushes** go to a different path and need different headers:

| Header or path | Value |
| --- | --- |
| path | `POST /4/broadcasts/apps/<app bundle ID>` on the broadcast host |
| `apns-channel-id` | the channel ID (base64) |
| `apns-push-type` | `liveactivity` |
| `apns-expiration` | **required**; `0` for channels created with No Message Stored |
| `apns-priority` | **required**: `5` or `10` |
| `apns-topic` | not used |

Hosts and channel management (create, list, delete) are described in Apple's "Sending broadcast push notification requests to APNs" and "Sending channel management requests to APNs": use the hosts and ports listed there rather than hard-coding them from memory (the broadcast page's text and its sample request name different hosts: check the current page). Channel management uses its own host and ports. Broadcast payloads can be up to 5 KB, but the 4 KB ActivityKit data limit still applies. Token-based auth (`authorization: bearer <JWT>`) applies to all of these requests.

```json
{
  "aps": {
    "timestamp": 1765440000,
    "event": "update",
    "content-state": { "status": "onTheWay", "etaWindowStart": 787132200.0, "eta": 787134000.0 },
    "stale-date": 1765443600,
    "relevance-score": 100
  }
}
```

- The numbers above are examples: always send the current time. Here `timestamp` and `stale-date` are Unix seconds, and the two `content-state` dates are seconds since 2001 (`eta` is 2025-12-11 08:20 UTC).
- **Two epochs**: `timestamp`, `stale-date` and `dismissal-date` are Unix seconds (since 1970). Only `Date` values inside `content-state` and `attributes` use the default `Date` decoding (seconds since 2001-01-01).
- `timestamp`: current time; the system keeps the newest.
- `event`: `update`, `end` or `start`.
- `content-state`: must decode into your `ContentState` with the **default** JSON decoding.
- `end`: include the final `content-state`, optionally `dismissal-date` (a past date dismisses immediately).
- `alert` (`title`, `body`, `sound`, localizable): for important updates; **required to start**. A custom `sound` file must be in the app bundle.
- `start` also needs `attributes-type` (the Swift type name) and `attributes`; on iOS 18+ include `"input-push-token": 1` (to receive an update token) or `"input-push-channel": "<id>"` (to subscribe to a channel). Apple presents them as options, but in practice an activity started without either can't be updated or ended by push. On 17.2–17.x the update token arrives through `activityUpdates` and the activity's `pushTokenUpdates`.

## Budget

- Priority `10` pushes count toward an hourly budget; exceeding it throttles updates. Use `5` for routine changes and `10` for what needs attention now.
- For many updates per minute (live sports), add `NSSupportsLiveActivitiesFrequentUpdates` = `YES` (one Apple overview page spells it `NSSupportsFrequentLiveActivityUpdates`; the Info.plist reference uses `NSSupportsLiveActivitiesFrequentUpdates`); people can turn it off: check `ActivityAuthorizationInfo().frequentPushesEnabled` and `frequentPushEnablementUpdates`, and tell the server.

## Rules

- **Pushes can be missed or arrive after the end** (ignored). Also update from the app when it runs, and set `stale-date`.
- **Each push wakes the widget extension to render**: keep views cheap.
- **Match the APNs host to the token's environment**: development builds use `api.sandbox.push.apple.com`, TestFlight and App Store builds `api.push.apple.com`; a mismatch returns `BadDeviceToken`.
- Priority-5 pushes can be delivered opportunistically or coalesced.
- **Stop sending** when the activity ends or is dismissed (report `activityStateUpdates` to the server).
- Test locally with `curl` against `api.sandbox.push.apple.com` or the Push Notifications Console, using a logged token. Logs: `liveactivitiesd`, `apsd`, `chronod` in Console. Simulator testing needs an Apple silicon or T2 Mac.
