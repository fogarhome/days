import DesignSystem
import SwiftUI

@main
struct DaysWatchApp: App {
    var body: some Scene {
        WindowGroup {
            // Ahora, En curso, foco y entreno llegan en sus fases.
            Text("Ahora")
                .foregroundStyle(Color(DaysColor.tx))
                .containerBackground(Color(DaysColor.bg), for: .navigation)
        }
    }
}
