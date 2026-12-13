import SwiftUI

struct ResetConfirmSheet: View {
    let sessionsCount: Int
    let theme: AppTheme
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(spacing: 12) {
                Text("reset all stats?")
                    .font(Theme.mono(17, medium: true))
                    .foregroundStyle(theme.textPrimary)

                Text("deletes \(sessionsCount) local \(sessionsCount == 1 ? "session" : "sessions") and all personal bests. this cannot be undone.")
                    .font(Theme.mono(12))
                    .foregroundStyle(theme.textMuted)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.bottom, 6)

                Button(action: {
                    FeedbackManager.lightImpact()
                    onConfirm()
                }) {
                    Text("reset stats")
                        .font(Theme.mono(14, medium: true))
                        .foregroundStyle(theme.errorBright)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(
                            Capsule()
                                .fill(Color(hex: 0x3A1616).opacity(0.85))
                                .overlay(Capsule().stroke(Color(hex: 0x6E2424), lineWidth: 1))
                        )
                }
                .buttonStyle(PressScaleButtonStyle())

                Button(action: {
                    FeedbackManager.lightImpact()
                    onCancel()
                }) {
                    Text("cancel")
                        .font(Theme.mono(14, medium: true))
                        .foregroundStyle(theme.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.09))
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(24)
            .adaptiveGlassRoundedRect(cornerRadius: 28, interactive: true)
            .padding(.horizontal, 28)
        }
    }
}
