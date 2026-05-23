import SwiftUI

struct AccountCard: View {
    @Environment(AppState.self) private var state
    @State private var signingIn = false
    @State private var refreshing = false

    var body: some View {
        if let user = state.auth.currentUser {
            signedIn(user)
        } else if state.googleConfigured {
            notSignedIn
        } else {
            notConfigured
        }
    }

    @ViewBuilder
    private func signedIn(_ user: GoogleAuth.CurrentUser) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Avatar(initials: initials(user), color: ChiefColors.accent, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.displayName ?? user.email)
                        .font(ChiefFont.sans(14, weight: .semibold))
                        .foregroundStyle(ChiefColors.ink)
                    Text(user.email)
                        .font(ChiefFont.sans(12))
                        .foregroundStyle(ChiefColors.inkSoft)
                }
                Spacer()
                connectedDot
            }
            .padding(.bottom, 14)

            HStack(spacing: 8) {
                ChiefButton(title: refreshing ? "Refreshing…" : "Refresh inbox", kind: .secondary) {
                    Task {
                        refreshing = true
                        try? await state.refreshGmail()
                        refreshing = false
                    }
                }
                ChiefButton(title: "Sign out", kind: .ghost) {
                    state.signOut()
                }
            }

            if let last = state.lastIngestAt {
                Text("Last ingest \(last.formatted(date: .omitted, time: .shortened))")
                    .font(ChiefFont.sans(11))
                    .foregroundStyle(ChiefColors.inkFaint)
                    .padding(.top, 8)
            }
            if let err = state.ingestError {
                Text(err)
                    .font(ChiefFont.sans(11.5))
                    .foregroundStyle(ChiefColors.signal)
                    .padding(.top, 6)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(ChiefColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
    }

    private var notSignedIn: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "envelope")
                    .font(.system(size: 14))
                    .foregroundStyle(ChiefColors.accent)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(ChiefColors.accentSoft))
                Text("Not connected to Gmail")
                    .font(ChiefFont.sans(13.5, weight: .semibold))
                    .foregroundStyle(ChiefColors.ink)
                Spacer()
            }
            Text("Chief is running on seeded preview data. Connect to fill the Brief, Queue and Ledger with your real inbox.")
                .font(ChiefFont.sans(12))
                .foregroundStyle(ChiefColors.inkSoft)
                .lineSpacing(3)

            Button {
                Task {
                    signingIn = true
                    await state.signIn()
                    signingIn = false
                }
            } label: {
                HStack(spacing: 8) {
                    if signingIn {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "envelope.fill")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Text(signingIn ? "Connecting…" : "Sign in with Google")
                        .font(ChiefFont.sans(13, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ChiefColors.accent)
                )
            }
            .disabled(signingIn)
            .pressable(0.97)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(ChiefColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
    }

    private var notConfigured: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .semibold))
                Text("Google OAuth not configured")
                    .font(ChiefFont.sans(12.5, weight: .semibold))
            }
            .foregroundStyle(ChiefColors.signal)
            Text("Set googleClientID in Config.swift and the reversed-client URL scheme in Info.plist, then rebuild.")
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

    private var connectedDot: some View {
        HStack(spacing: 4) {
            Circle().fill(ChiefColors.accent).frame(width: 6, height: 6)
            Text("Live")
                .font(ChiefFont.sans(10, weight: .heavy))
                .tracking(0.6)
                .foregroundStyle(ChiefColors.accent)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule().fill(ChiefColors.accentSoft)
        )
    }

    private func initials(_ user: GoogleAuth.CurrentUser) -> String {
        if let name = user.displayName {
            let parts = name.split(separator: " ").prefix(2)
            return parts.compactMap { $0.first.map(String.init) }.joined().uppercased()
        }
        return String(user.email.prefix(2)).uppercased()
    }
}
