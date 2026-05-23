import SwiftUI

enum ChiefAnim {
    static let snap = Animation.spring(response: 0.35, dampingFraction: 0.85)
    static let soft = Animation.easeOut(duration: 0.34)
    static let sheetIn = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.38)
    static let decision = Animation.timingCurve(0.5, 0, 0.2, 1, duration: 0.45)
}

struct PressableScale: ButtonStyle {
    var scale: CGFloat = 0.96
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

extension View {
    func pressable(_ scale: CGFloat = 0.96) -> some View {
        self.buttonStyle(PressableScale(scale: scale))
    }
}
