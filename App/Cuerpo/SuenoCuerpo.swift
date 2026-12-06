#if !TIENDA
import DesignSystem
import SwiftUI

/// Placeholder de Cuerpo › Sueño (c1.md, tarea 5). La tarea 6 lo llena.
struct SuenoCuerpo: View {
    let modelo: ModeloCuerpo

    var body: some View {
        ScrollView {
            Text("Sueño")
                .font(.title2)
                .foregroundStyle(Color(DaysColor.tx2))
                .frame(maxWidth: .infinity, minHeight: 200)
        }
        .background(Color(DaysColor.bg))
        .navigationTitle("Cuerpo")
    }
}
#endif
