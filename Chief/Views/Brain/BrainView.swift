import SwiftUI

struct BrainView: View {
    @Environment(AppState.self) private var state
    @State private var showKeySheet = false
    @State private var showProviderMenu = false
    @State private var pendingKey: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeader(title: "Chief’s brain", subtitle: "how much it does · what powers it")

                Text("Account".uppercased())
                    .font(ChiefFont.label)
                    .tracking(2.0)
                    .foregroundStyle(ChiefColors.inkFaint)
                    .padding(.bottom, 8)

                AccountCard()
                    .padding(.bottom, 22)

                Text("Autonomy — tap to set the dial".uppercased())
                    .font(ChiefFont.label)
                    .tracking(2.0)
                    .foregroundStyle(ChiefColors.inkFaint)
                    .padding(.bottom, 8)

                AutonomyDial()
                    .padding(.bottom, 10)

                Text(state.autonomy.caption)
                    .font(ChiefFont.sans(12.5))
                    .lineSpacing(3)
                    .foregroundStyle(ChiefColors.inkSoft)
                    .padding(.horizontal, 2)
                    .padding(.bottom, 8)

                if let note = state.autonomy.trustNote, state.autonomy.rawValue >= 2 {
                    HStack(spacing: 7) {
                        Text(state.autonomy.trustEmoji)
                        Text(note)
                            .font(ChiefFont.sans(12))
                    }
                    .foregroundStyle(ChiefColors.accentDeep)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(ChiefColors.accentSoft)
                    )
                    .padding(.bottom, 20)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Text("Engine".uppercased())
                    .font(ChiefFont.label)
                    .tracking(2.0)
                    .foregroundStyle(ChiefColors.inkFaint)
                    .padding(.bottom, 2)

                engineRows
                modelTable
                onDeviceCard
                privacyFooter
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: state.autonomy)
        }
        .scrollIndicators(.hidden)
        .background(ChiefColors.paper)
        .sheet(isPresented: $showKeySheet) {
            APIKeySheet(initialValue: state.maskedKey.isEmpty ? "" : "") { newKey in
                state.saveAPIKey(newKey)
            } onClear: {
                state.clearAPIKey()
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .presentationBackground(ChiefColors.paper)
        }
    }

    private var engineRows: some View {
        VStack(spacing: 0) {
            settingsRow(label: "Provider") {
                Menu {
                    ForEach(LLMProviderKind.allCases) { kind in
                        Button(kind.rawValue) { state.setProvider(kind) }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(state.provider.rawValue)
                            .font(ChiefFont.sans(13, weight: .semibold))
                            .foregroundStyle(ChiefColors.inkSoft)
                        Text("▾").foregroundStyle(ChiefColors.inkFaint)
                    }
                }
            }
            settingsRow(label: "API key") {
                Button {
                    showKeySheet = true
                } label: {
                    Text(state.hasAPIKey ? state.maskedKey : "Add key")
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(ChiefColors.inkSoft)
                }
                .buttonStyle(.plain)
            }
            HStack {
                Text("Stored in iPhone Keychain · billed to your account")
                    .font(ChiefFont.sans(11.5))
                    .foregroundStyle(ChiefColors.inkFaint)
                Spacer()
            }
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func settingsRow<Trailing: View>(label: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Text(label)
                .font(ChiefFont.sans(13.5, weight: .medium))
                .foregroundStyle(ChiefColors.ink)
            Spacer()
            trailing()
        }
        .padding(.vertical, 13)
        .overlay(alignment: .bottom) {
            Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
        }
    }

    private var modelTable: some View {
        VStack(spacing: 0) {
            ForEach(SeedData.modelAssignments) { row in
                HStack {
                    Text(row.job)
                        .font(ChiefFont.sans(12.5))
                        .foregroundStyle(ChiefColors.inkSoft)
                    Spacer()
                    Text(row.model)
                        .font(ChiefFont.sans(12.5, weight: .semibold))
                        .foregroundStyle(ChiefColors.ink)
                }
                .padding(.vertical, 9)
                .overlay(alignment: .bottom) {
                    if row.id != SeedData.modelAssignments.last?.id {
                        Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(ChiefColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
        .padding(.vertical, 16)
    }

    private var onDeviceCard: some View {
        Button {
            state.showToast("On-device mode — joined the waitlist", check: true)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    HStack(spacing: 7) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("On-device".uppercased())
                            .font(ChiefFont.sans(9.5, weight: .heavy))
                            .tracking(1.5)
                    }
                    .foregroundStyle(Color(hex: 0xA9CDC3))
                    Spacer()
                    Text("Coming".uppercased())
                        .font(ChiefFont.sans(9, weight: .heavy))
                        .tracking(0.6)
                        .foregroundStyle(Color(hex: 0xEAF3EF))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.white.opacity(0.13))
                        )
                }
                Text("Run Chief privately on your iPhone")
                    .font(ChiefFont.serif(17, weight: .medium))
                    .foregroundStyle(Color(hex: 0xEAF3EF))
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                Text("Foundation models on-device — including dictation. No key, no cloud; your voice and mail never leave the phone.")
                    .font(ChiefFont.sans(12.5))
                    .lineSpacing(3)
                    .foregroundStyle(Color(hex: 0xC9DDD6))
                    .multilineTextAlignment(.leading)
            }
            .padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(colors: [Color(hex: 0x23463F), ChiefColors.accent],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
        }
        .buttonStyle(.plain)
        .pressable(0.98)
    }

    private var privacyFooter: some View {
        Text("Personal details are stripped before anything is sent to a provider.")
            .font(ChiefFont.sans(11.5))
            .foregroundStyle(ChiefColors.inkFaint)
            .multilineTextAlignment(.center)
            .padding(.top, 16)
            .frame(maxWidth: .infinity)
    }
}

struct AutonomyDial: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AutonomyTier.allCases) { tier in
                let on = state.autonomy == tier
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        state.autonomy = tier
                    }
                } label: {
                    Text(tier.label)
                        .font(ChiefFont.sans(11.5, weight: .heavy))
                        .tracking(0.4)
                        .foregroundStyle(on ? .white : ChiefColors.inkFaint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(on ? ChiefColors.accent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(ChiefColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
    }
}

struct APIKeySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var initialValue: String
    @State private var key: String = ""
    let onSave: (String) -> Void
    let onClear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(ChiefColors.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)

            Text("Your API key")
                .font(ChiefFont.sheetTitle)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 5)
            Text("Stored only on this device in the iOS Keychain. Chief never sends it anywhere except your chosen provider.")
                .font(ChiefFont.sans(12.5))
                .foregroundStyle(ChiefColors.inkSoft)
                .lineSpacing(3)
                .padding(.bottom, 16)

            SecureField("sk-...", text: $key)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 14, design: .monospaced))
                .padding(13)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ChiefColors.cardHi)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ChiefColors.line, lineWidth: 1)
                )
                .padding(.bottom, 14)

            HStack(spacing: 8) {
                ChiefButton(title: "Save", kind: .primary) {
                    onSave(key)
                    dismiss()
                }
                ChiefButton(title: "Cancel", kind: .secondary) {
                    dismiss()
                }
            }

            Button {
                onClear()
                dismiss()
            } label: {
                Text("Remove stored key")
                    .font(ChiefFont.sans(12, weight: .semibold))
                    .foregroundStyle(ChiefColors.signal)
                    .padding(.top, 14)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
    }
}
