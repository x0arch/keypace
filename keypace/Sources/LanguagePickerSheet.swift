import SwiftUI
import UIKit

struct LanguagePickerSheet: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var engine: TypingEngine
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let theme = AppTheme(oledBlack: store.settings.oledBlack)
        let availableLanguages = store.settings.trainingMode
            ? TypingLanguage.trainingLanguages
            : TypingLanguage.allCases

        VStack(alignment: .leading, spacing: 14) {
            Text("language")
                .font(Theme.display(18))
                .foregroundStyle(theme.textPrimary)
                .padding(.horizontal, 20)
                .padding(.top, 20)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(availableLanguages) { lang in
                        let selected = store.settings.language == lang
                        Button {
                            FeedbackManager.selectionTick()
                            if store.settings.language != lang {
                                store.settings.language = lang
                                if store.settings.isTrainingAutoModeActive {
                                    store.applySmartTrainingModeIfNeeded()
                                }
                                engine.startNewTest(settings: store.settings)
                            }
                            dismiss()
                        } label: {
                            HStack {
                                Text(lang.rawValue)
                                    .font(Theme.mono(13.5, medium: selected))
                                    .foregroundStyle(selected ? Color(hex: 0x111111) : theme.textPrimary)
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Color(hex: 0x111111))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 46)
                            .background(
                                Capsule()
                                    .fill(selected ? theme.textPrimary : Color.clear)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if store.settings.trainingMode {
                        Text("adaptive weak-key drills enabled")
                            .font(Theme.mono(11))
                            .foregroundStyle(theme.textDim)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 10)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
        .background(AmbientCanvasBackground(oledBlack: store.settings.oledBlack))
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.bg)
    }
}
