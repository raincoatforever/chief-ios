import SwiftUI

struct ConnectGmailView: View {
    @Environment(AppState.self) private var state
    @State private var signingIn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer().frame(height: 24)

            wordmark
                .padding(.bottom, 28)

            Text("Connect your Gmail.")
                .font(ChiefFont.serif(30, weight: .regular))
                .tracking(-0.5)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 12)

            Text("Chief reads, sorts and drafts replies so you only spend attention on the decisions that are genuinely yours.")
                .font(ChiefFont.serif(16))
                .lineSpacing(4)
                .foregroundStyle(ChiefColors.bodySerif)
                .padding(.bottom, 28)

            scopesCard
                .padding(.bottom, 22)

            promiseCard
                .padding(.bottom, 28)

            Spacer()

            VStack(spacing: 12) {
                if !state.googleConfigured {
                    setupNeededBanner
                }

                Button {
                    Task {
                        signingIn = true
                        await state.signIn()
                        signingIn = false
                    }
                } label: {
                    HStack(spacing: 10) {
                        if signingIn {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.white)
                        } else {
                            Image(systemName: "envelope.fill")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        Text(signingIn ? "Connecting…" : "Sign in with Google")
                            .font(ChiefFont.sans(15, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(state.googleConfigured ? ChiefColors.accent : ChiefColors.inkFaint)
                    )
                }
                .disabled(!state.googleConfigured || signingIn)
                .pressable(0.97)

                Button {
                    state.skippedOnboarding = true
                } label: {
                    Text("Preview the design without connecting")
                        .font(ChiefFont.sans(12.5, weight: .semibold))
                        .foregroundStyle(ChiefColors.inkSoft)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ChiefColors.paper.ignoresSafeArea())
    }

    private var wordmark: some View {
        HStack(spacing: 0) {
            Text("Chief")
                .font(ChiefFont.serif(22, weight: .semibold))
                .foregroundStyle(ChiefColors.ink)
            Text(".")
                .font(ChiefFont.serif(22, weight: .semibold))
                .foregroundStyle(ChiefColors.accent)
        }
    }

    private var scopesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            scopeRow(icon: "tray", title: "Read your mail",
                     desc: "So Chief can sort, summarize, and draft for you.")
            scopeRow(icon: "paperplane", title: "Send on your approval",
                     desc: "Only after you tap Send. Nothing goes out in your name automatically.")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(ChiefColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
    }

    private func scopeRow(icon: String, title: String, desc: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(ChiefColors.accent)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(ChiefColors.accentSoft)
                )
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(ChiefFont.sans(13.5, weight: .semibold))
                    .foregroundStyle(ChiefColors.ink)
                Text(desc)
                    .font(ChiefFont.sans(12))
                    .foregroundStyle(ChiefColors.inkSoft)
                    .lineSpacing(2)
            }
            Spacer()
        }
    }

    private var promiseCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "hand.raised")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(ChiefColors.accentDeep)
            Text("First five minutes I'll only read and draft. Nothing sends until you tell me otherwise.")
                .font(ChiefFont.serif(14, italic: true))
                .lineSpacing(3)
                .foregroundStyle(ChiefColors.accentDeep)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ChiefColors.accentSoft)
        )
    }

    private var setupNeededBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .semibold))
                Text("Google OAuth isn't configured yet")
                    .font(ChiefFont.sans(12.5, weight: .semibold))
            }
            .foregroundStyle(ChiefColors.signal)
            Text("Open Chief/App/Config.swift — paste your iOS OAuth client ID and the reversed-client URL scheme into Info.plist.")
                .font(ChiefFont.sans(11.5))
                .foregroundStyle(ChiefColors.inkSoft)
                .lineSpacing(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ChiefColors.signalSoft.opacity(0.6))
        )
    }
}
