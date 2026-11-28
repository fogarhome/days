# days

App de iPhone y Watch para llevar el día a tu ritmo: planificación sin culpa, cuerpo y comida, y un agente que propone y deja decidir. Local-first, Swift 6 y SwiftUI (iOS 26, watchOS 26). Nombre de trabajo.

```bash
brew install xcodegen
xcodegen generate
open Days.xcodeproj
```

- Lógica pura (también en Linux): `cd Packages/DaysCore && swift test`
- Contrato de diseño: [DESIGN.md](DESIGN.md) · Specs: [docs/specs](docs/specs) · Cómo trabajan los agentes: [CLAUDE.md](CLAUDE.md)
