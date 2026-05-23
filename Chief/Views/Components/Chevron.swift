import SwiftUI

struct Chevron: View {
    var body: some View {
        Text("›")
            .font(.system(size: 18))
            .foregroundStyle(ChiefColors.inkFaint)
    }
}

struct Pill: View {
    let text: String
    var color: Color = ChiefColors.accent

    var body: some View {
        Text(text)
            .font(ChiefFont.pill)
            .tracking(0.4)
            .foregroundStyle(color)
    }
}

struct Avatar: View {
    let initials: String
    let color: Color
    var size: CGFloat = 34

    var body: some View {
        Text(initials)
            .font(.system(size: 11.5, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
    }
}
