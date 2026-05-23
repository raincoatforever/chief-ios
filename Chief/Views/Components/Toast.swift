import SwiftUI

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let check: Bool
}

struct ToastView: View {
    let toast: ToastMessage

    var body: some View {
        HStack(spacing: 8) {
            if toast.check {
                Text("✓")
                    .foregroundStyle(Color(hex: 0x9FD8B0))
                    .font(.system(size: 13, weight: .bold))
            }
            Text(toast.text)
                .font(ChiefFont.sans(12.5, weight: .semibold))
                .foregroundStyle(ChiefColors.paper)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(ChiefColors.ink)
        )
        .shadow(color: .black.opacity(0.4), radius: 18, x: 0, y: 10)
    }
}

struct ToastOverlay: ViewModifier {
    @Binding var toast: ToastMessage?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let t = toast {
                ToastView(toast: t)
                    .padding(.bottom, 100)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        Task {
                            try? await Task.sleep(nanoseconds: 1_900_000_000)
                            await MainActor.run {
                                withAnimation(.easeOut(duration: 0.28)) {
                                    if toast?.id == t.id { toast = nil }
                                }
                            }
                        }
                    }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.78), value: toast)
    }
}

extension View {
    func toastOverlay(_ toast: Binding<ToastMessage?>) -> some View {
        modifier(ToastOverlay(toast: toast))
    }
}
