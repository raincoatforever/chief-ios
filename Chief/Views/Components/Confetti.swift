import SwiftUI

struct ConfettiPiece: Identifiable {
    let id = UUID()
    let color: Color
    let isCircle: Bool
    let dx: CGFloat
    let dy: CGFloat
    let rotation: Double
    let duration: Double
}

@MainActor
@Observable
final class ConfettiController {
    var pieces: [ConfettiPiece] = []

    func burst(count: Int = 16) {
        let palette: [Color] = [
            ChiefColors.accent,
            Color(hex: 0xC8741E),
            Color(hex: 0x7A9B7E),
            Color(hex: 0xD8B35F),
            ChiefColors.cardHi,
        ]
        var new: [ConfettiPiece] = []
        for i in 0..<count {
            let ang = Double.random(in: 0...Double.pi) - Double.pi / 2
            let dist = CGFloat.random(in: 70...190)
            let dxSign: CGFloat = Bool.random() ? 1 : -1
            new.append(ConfettiPiece(
                color: palette[i % palette.count],
                isCircle: Bool.random(),
                dx: CGFloat(cos(ang)) * dist * dxSign,
                dy: -abs(CGFloat(sin(ang)) * dist) - 40,
                rotation: Double.random(in: -270...270),
                duration: Double.random(in: 1.1...1.6)
            ))
        }
        pieces.append(contentsOf: new)
        for piece in new {
            let toRemove = piece.id
            Task {
                try? await Task.sleep(nanoseconds: UInt64(piece.duration * 1_000_000_000) + 50_000_000)
                await MainActor.run { pieces.removeAll { $0.id == toRemove } }
            }
        }
    }
}

struct ConfettiPieceView: View {
    let piece: ConfettiPiece
    @State private var phase: CGFloat = 0

    var body: some View {
        Group {
            if piece.isCircle {
                Circle().fill(piece.color).frame(width: 8, height: 8)
            } else {
                Rectangle().fill(piece.color).frame(width: 8, height: 8)
            }
        }
        .offset(x: piece.dx * phase, y: piece.dy * phase + (phase > 0.5 ? (phase - 0.5) * 520 : 0))
        .rotationEffect(.degrees(piece.rotation * Double(phase)))
        .opacity(Double(1 - phase))
        .onAppear {
            withAnimation(.timingCurve(0.2, 0.6, 0.3, 1, duration: piece.duration)) {
                phase = 1
            }
        }
    }
}

struct ConfettiLayer: View {
    let controller: ConfettiController

    var body: some View {
        ZStack {
            ForEach(controller.pieces) { piece in
                ConfettiPieceView(piece: piece)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}
