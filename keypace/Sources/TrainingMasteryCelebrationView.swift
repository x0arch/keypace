import SwiftUI

struct TrainingMasteryCelebrationView: View {
    let language: TypingLanguage
    let hapticsEnabled: Bool
    let theme: AppTheme
    let onDismiss: () -> Void

    @State private var ringProgress: CGFloat = 0.0
    @State private var waveReady: Bool = false
    @State private var haloExpanded: Bool = false

    var body: some View {
        let alphabet = language.trainingAlphabet

        ZStack {
            Color.black.opacity(0.82)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            RadialGradient(
                colors: [Color.white.opacity(0.11), Color.clear],
                center: .center,
                startRadius: 20,
                endRadius: 260
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(haloExpanded ? 0.0 : 0.36), lineWidth: 1)
                        .frame(width: 136, height: 136)
                        .scaleEffect(haloExpanded ? 1.44 : 0.82)

                    Circle()
                        .stroke(Color.white.opacity(haloExpanded ? 0.0 : 0.22), lineWidth: 1)
                        .frame(width: 112, height: 112)
                        .scaleEffect(haloExpanded ? 1.32 : 0.78)

                    ForEach(0..<32, id: \.self) { i in
                        let threshold = CGFloat(i) / 32.0
                        let lit = ringProgress >= threshold
                        Rectangle()
                            .fill(Color.white.opacity(lit ? 0.82 : 0.12))
                            .frame(width: 1.5, height: i % 4 == 0 ? 7 : 4)
                            .offset(y: -60)
                            .rotationEffect(.degrees(Double(i) * (360.0 / 32.0)))
                    }

                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 3)
                        .frame(width: 100, height: 100)

                    Circle()
                        .trim(from: 0, to: ringProgress)
                        .stroke(
                            theme.textPure,
                            style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
                        )
                        .frame(width: 100, height: 100)
                        .rotationEffect(.degrees(-90))

                    VStack(spacing: 2) {
                        Text(waveReady ? "100%" : "0%")
                            .font(Theme.mono(28, medium: true))
                            .foregroundStyle(theme.textPure)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("complete")
                            .font(Theme.mono(10.5))
                            .foregroundStyle(theme.textMuted)
                    }
                }
                .frame(width: 144, height: 144)

                VStack(spacing: 6) {
                    Text("\(language.rawValue) mastery")
                        .font(Theme.mono(17, medium: true))
                        .foregroundStyle(theme.textPure)
                    Text("all \(alphabet.count) letters calibrated at 92%+ accuracy")
                        .font(Theme.mono(11.5))
                        .foregroundStyle(theme.textMuted)
                        .multilineTextAlignment(.center)
                }

                let colCount = language == .english ? 9 : 8
                let rowCount = (alphabet.count + colCount - 1) / colCount
                VStack(spacing: 4) {
                    ForEach(0..<rowCount, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<colCount, id: \.self) { col in
                                let idx = row * colCount + col
                                if idx < alphabet.count {
                                    let letter = alphabet[idx]
                                    Text(letter)
                                        .font(Theme.mono(10.5, medium: true))
                                        .foregroundStyle(waveReady ? Color(hex: 0x111111) : theme.textDim)
                                        .frame(maxWidth: .infinity, minHeight: 20, maxHeight: 20)
                                        .background(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .fill(waveReady ? theme.textPrimary : Color(hex: 0x1C1C1E))
                                        )
                                        .scaleEffect(waveReady ? 1.0 : 0.88)
                                        .animation(
                                            .spring(response: 0.42, dampingFraction: 0.78)
                                                .delay(0.12 + Double(idx) * 0.016),
                                            value: waveReady
                                        )
                                } else {
                                    Color.clear.frame(maxWidth: .infinity, minHeight: 20, maxHeight: 20)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 2)

                Button(action: onDismiss) {
                    Text("continue")
                        .font(Theme.mono(14, medium: true))
                        .foregroundStyle(Color(hex: 0x111111))
                        .frame(maxWidth: .infinity, minHeight: 48, maxHeight: 48)
                        .background(Capsule().fill(theme.textPrimary))
                        .contentShape(Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(24)
            .obsidianCard(theme, cornerRadius: 28)
            .padding(.horizontal, 24)
        }
        .onAppear {
            FeedbackManager.playMasteryHaptic(enabled: hapticsEnabled)
            withAnimation(.spring(response: 0.95, dampingFraction: 0.84)) {
                ringProgress = 1.0
            }
            withAnimation(.easeOut(duration: 0.35)) {
                waveReady = true
            }
            withAnimation(.easeOut(duration: 1.45).repeatForever(autoreverses: false)) {
                haloExpanded = true
            }
        }
    }
}
