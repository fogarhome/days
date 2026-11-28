import ActivityKit
import SwiftUI
import WidgetKit

/// Lo que está en marcha. El tiempo avanza solo con `timerInterval`, sin push (DESIGN.md §4, Isla).
struct EnCursoAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var desde: Date
        var enPausa: Bool
    }
    var titulo: String
}

@main
struct DaysWidgets: WidgetBundle {
    var body: some Widget {
        EnCursoLiveActivity()
    }
}

struct EnCursoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EnCursoAttributes.self) { context in
            HStack {
                Text(context.attributes.titulo)
                Spacer()
                Text(timerInterval: context.state.desde...Date.distantFuture, countsDown: false)
                    .monospacedDigit()
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { Text(context.attributes.titulo) }
            } compactLeading: {
                Image(systemName: "circle")
            } compactTrailing: {
                Text(timerInterval: context.state.desde...Date.distantFuture, countsDown: false)
                    .monospacedDigit()
                    .frame(width: 44)
            } minimal: {
                Image(systemName: "circle")
            }
        }
    }
}
