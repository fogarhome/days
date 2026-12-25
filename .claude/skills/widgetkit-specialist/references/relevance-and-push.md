# Relevance and push updates

**SDK Version:** `TimelineEntryRelevance`: iOS 14. `TimelineProvider.relevance()` and `WidgetRelevance`: declared from iOS 18, macOS 15, watchOS 11, but functional on watchOS only. `RelevanceConfiguration`: watchOS 26 only. `WidgetPushHandler` and `pushHandler(_:)`: iOS, iPadOS, macOS, watchOS, visionOS 26.

## Relevance in Smart Stacks

People put widgets in Smart Stacks (iPhone, iPad) and every watchOS widget can appear in the watch Smart Stack. Relevance hints help the system show yours at the right time. The mechanisms differ per platform:

**iOS and iPadOS**
- Per entry: `TimelineEntry.relevance` returns a `TimelineEntryRelevance(score:duration:)`; higher scores mean more relevant (scores compare within your own widgets). Not used on watchOS.
- Donate the app actions people perform, as App Intents conforming to `PredictableIntent` (with `IntentDonationManager` or `intent.donate()`). For configurable widgets, give those intents a `predictionConfiguration` that maps their parameters to the widget's configuration parameters. Don't donate the `WidgetConfigurationIntent` itself.

**watchOS**
- watchOS 11+: implement `relevance()` in the timeline provider, and update `RelevantIntent`s with `RelevantIntentManager.shared.updateRelevantIntents(_:)` whenever the data changes.
- watchOS 26+: `RelevanceConfiguration` for widgets that exist only to surface at relevant moments (a dated event, a place). It takes a `RelevanceEntriesProvider` (`placeholder(context:)`, `entry(configuration:context:)`, `relevance()`), not a timeline provider. With no relevance it never appears, and people can't add or pin it; use `associatedKind(_:)` to let it stand in for a timeline widget.
- After relevance changes, call `WidgetCenter.shared.invalidateRelevance(ofKind:)`. `WidgetPushHandler` tokens also drive relevance refreshes.
- Relevance is optional and best effort: never rely on it for something time-critical.

## WidgetKit push notifications

Push notifications that ask WidgetKit to reload timelines, **in addition to** timelines (they are budgeted and delivered opportunistically too).

1. Add the Push Notifications capability so the `aps-environment` entitlement is present (Apple's article mentions both the widget extension and the app; check that the extension's entitlements include it).
2. Implement a `WidgetPushHandler` (the app can also read the current token with `WidgetCenter.shared.currentPushInfo`); in `pushTokenDidChange(_:widgets:)` send `pushInfo.token` and the widget configurations to your server. It's called for the first token and every change.
3. Attach it: `.pushHandler(MyPushHandler.self)` on the widget configuration.
4. Send from the server with header `apns-push-type: widgets`, `apns-topic: <containing app's bundle ID>.push-type.widgets`, and payload `{"aps": {"content-changed": true}}`.

## Rules

- **You can't register widgets with User Notifications**; tokens come only from `WidgetPushHandler`.
- **Broadcast (channel) pushes can't update widgets.**
- A push reloads all timelines, like `reloadAllTimelines()`: the provider must then fetch or read fresh data.
- Keep timelines correct on their own; treat pushes as a way to be fresher, not as the only update path.
