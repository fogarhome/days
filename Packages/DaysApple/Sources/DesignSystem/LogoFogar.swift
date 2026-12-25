import SwiftUI

/// La F de Fogar, en trazo. Coordenadas del logo original (lado 303,16).
public struct LogoFogar: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let e = min(rect.width, rect.height) / 303.16
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + (x + 90.96) * e, y: rect.minY + (y - 19.67) * e)
        }
        var t = Path()
        t.move(to: p(-57.86, 162.25))
        t.addCurve(to: p(-74.8, 130.53), control1: p(-68.72, 154.43), control2: p(-76.54, 143.57))
        t.addCurve(to: p(-16.59, 97.95), control1: p(-72.2, 110.98), control2: p(-51.34, 98.82))
        t.addCurve(to: p(105.05, 121.84), control1: p(22.51, 97.08), control2: p(70.3, 115.33))
        t.addCurve(to: p(191.93, 115.33), control1: p(139.8, 128.36), control2: p(174.56, 129.23))
        t.addCurve(to: p(178.9, 91), control1: p(200.62, 106.64), control2: p(196.28, 92.74))
        t.addCurve(to: p(124.6, 128.36), control1: p(152.84, 88.39), control2: p(131.11, 106.64))
        t.addCurve(to: p(118.08, 197.87), control1: p(118.95, 147.91), control2: p(120.69, 176.15))
        t.addCurve(to: p(46.4, 251.74), control1: p(113.74, 232.62), control2: p(87.67, 250.87))
        t.addCurve(to: p(-30.49, 205.69), control1: p(9.48, 252.17), control2: p(-20.93, 232.62))
        t.move(to: p(58.13, 175.71))
        t.addCurve(to: p(165, 172.24), control1: p(92.02, 172.67), control2: p(131.11, 170.93))
        return t.strokedPath(StrokeStyle(lineWidth: 24 * e, lineCap: .round, lineJoin: .round))
    }
}
