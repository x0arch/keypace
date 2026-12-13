import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct SessionCSVExport: Transferable {
    let csvData: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { item in
            item.csvData
        }
        .suggestedFileName("keypace-history.csv")
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var engine: TypingEngine
    @Binding var showResetConfirm: Bool

    var body: some View {
        let theme = AppTheme(oledBlack: store.settings.oledBlack)

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("settings")
                    .font(Theme.display(26))
                    .foregroundStyle(theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .padding(.top, 6)

                section("typing", theme: theme) {
                    optionRow(
                        icon: "rectangle.split.1x2",
                        label: "display",
                        options: DisplayMode.allCases,
                        selection: $store.settings.displayMode,
                        title: \.rawValue,
                        theme: theme
                    )
                    divider(theme)
                    toggleRow(icon: "waveform.path", label: "smooth caret", isOn: $store.settings.smoothCaret, theme: theme)
                    divider(theme)
                    optionRow(
                        icon: "character.cursor.ibeam",
                        label: "caret style",
                        options: CaretStyle.allCases,
                        selection: $store.settings.caretStyle,
                        title: \.rawValue,
                        theme: theme
                    )
                    divider(theme)
                    toggleRow(icon: "number", label: "live counter", isOn: $store.settings.liveCounter, theme: theme)
                }

                section("training", theme: theme) {
                    toggleRow(icon: "scope", label: "training mode", isOn: $store.settings.trainingMode, theme: theme)
                    if store.settings.trainingMode {
                        let lang = store.settings.language
                        let tState = store.trainingState(for: lang)
                        divider(theme)
                        toggleRow(icon: "wand.and.stars", label: "auto mode", isOn: $store.settings.trainingAutoMode, theme: theme)
                        divider(theme)
                        trainingActivePanel(lang: lang, state: tState, theme: theme)
                    } else {
                        Text("adaptive weak-key drills · all 10 languages")
                            .font(Theme.mono(11))
                            .foregroundStyle(theme.textDim)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                    }
                }

                section("feedback", theme: theme) {
                    toggleRow(icon: "hand.tap", label: "typing vibration", isOn: $store.settings.hapticKeypress, theme: theme)
                    divider(theme)
                    optionRow(
                        icon: "speaker.wave.2",
                        label: "key sound",
                        options: KeySound.allCases,
                        selection: $store.settings.keySound,
                        title: \.rawValue,
                        theme: theme
                    )
                }

                section("appearance", theme: theme) {
                    optionRow(
                        icon: "textformat.size",
                        label: "font size",
                        options: [24, 28, 32],
                        selection: $store.settings.fontSize,
                        title: { "\($0)" },
                        theme: theme
                    )
                    divider(theme)
                    toggleRow(icon: "moon.fill", label: "oled black (#000)", isOn: $store.settings.oledBlack, theme: theme)
                }

                section("data", theme: theme) {
                    ShareLink(
                        item: SessionCSVExport(csvData: Data(CSVExporter.makeCSV(from: store.sessions).utf8)),
                        preview: SharePreview("keypace-history.csv", image: Image(systemName: "doc.text"))
                    ) {
                        HStack(spacing: 10) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 14))
                                .foregroundStyle(store.sessions.isEmpty ? theme.textDim : theme.textPrimary)
                                .frame(width: 22)
                            Text("export history (.csv)")
                                .font(Theme.ui(15, weight: .regular))
                                .foregroundStyle(store.sessions.isEmpty ? theme.textDim : theme.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.textMuted)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.sessions.isEmpty)

                    divider(theme)

                    Button {
                        showResetConfirm = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "trash")
                                .font(.system(size: 14))
                                .foregroundStyle(theme.errorBright)
                                .frame(width: 22)
                            Text("reset all stats")
                                .font(Theme.ui(15, weight: .regular))
                                .foregroundStyle(theme.errorBright)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.textMuted)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .adaptiveSoftBottomScrollEdge()
        .background(AmbientCanvasBackground(oledBlack: store.settings.oledBlack))
        .onChange(of: store.settings.trainingMode) { _, enabled in
            if enabled {
                if !store.settings.language.supportsTraining {
                    store.settings.language = .english
                }
                store.applySmartTrainingModeIfNeeded()
            }
            engine.startNewTest(settings: store.settings)
        }
        .onChange(of: store.settings.trainingAutoMode) { _, enabled in
            if enabled && store.settings.isTrainingActive {
                store.applySmartTrainingModeIfNeeded()
                engine.startNewTest(settings: store.settings)
            }
        }
        .onChange(of: store.settings.language) { _, _ in
            if store.settings.isTrainingAutoModeActive {
                store.applySmartTrainingModeIfNeeded()
            }
            engine.startNewTest(settings: store.settings)
        }
        .onChange(of: store.settings.hapticKeypress) { _, enabled in
            if enabled {
                FeedbackManager.prepare()
                FeedbackManager.lightImpact()
            } else {
                FeedbackManager.stopHapticsIfRunning()
            }
        }
        .onChange(of: store.settings.keySound) { _, nextSound in
            if nextSound != .off {
                DispatchQueue.main.async {
                    FeedbackManager.previewSound(nextSound)
                }
            }
        }
    }

    private func section<Content: View>(
        _ title: String,
        theme: AppTheme,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.mono(11))
                .foregroundStyle(theme.textMuted)

            VStack(spacing: 0) {
                content()
            }
            .obsidianCard(theme, cornerRadius: 18)
        }
    }

    private func divider(_ theme: AppTheme) -> some View {
        Rectangle()
            .fill(theme.hairline)
            .frame(height: 1)
            .padding(.leading, 48)
            .padding(.trailing, 16)
    }

    @ViewBuilder
    private func trainingActivePanel(lang: TypingLanguage, state: LanguageTrainingState, theme: AppTheme) -> some View {
        let keys = state.focusKeys
        let pct = state.completionPercent(for: lang)
        let alphabet = lang.trainingAlphabet
        let colCount = alphabet.count <= 26 ? 9 : 8
        let rowCount = (alphabet.count + colCount - 1) / colCount

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("language")
                    .font(Theme.mono(11.5))
                    .foregroundStyle(theme.textMuted)
                Spacer()
                Menu {
                    ForEach(TypingLanguage.trainingLanguages) { option in
                        Button {
                            FeedbackManager.selectionTick()
                            store.settings.language = option
                        } label: {
                            if store.settings.language == option {
                                Label(option.rawValue, systemImage: "checkmark")
                            } else {
                                Text(option.rawValue)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(store.settings.language.rawValue)
                            .font(Theme.mono(12, medium: true))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(theme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                    )
                }
            }

            if !state.isCalibrated {
                let req = LanguageTrainingState.calibrationDrillsRequired
                let done = min(state.completedDrills, req)

                HStack(spacing: 6) {
                    Text("calibrating")
                        .font(Theme.mono(12))
                        .foregroundStyle(theme.textMuted)
                    Spacer()
                    Text("\(done)/\(req) drills")
                        .font(Theme.mono(14, medium: true))
                        .foregroundStyle(theme.textPure)
                        .monospacedDigit()
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.09))
                        Capsule()
                            .fill(theme.textPrimary)
                            .frame(width: max(done > 0 ? 6 : 0, geo.size.width * CGFloat(done) / CGFloat(req)))
                            .animation(.spring(response: 0.36, dampingFraction: 0.84), value: done)
                    }
                }
                .frame(height: 5)

                Text("complete \(state.remainingCalibrationDrills) more \(state.remainingCalibrationDrills == 1 ? "drill" : "drills") to unlock letter mastery & weak-key analysis")
                    .font(Theme.mono(11))
                    .foregroundStyle(theme.textDim)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 6) {
                    Text("all letters")
                        .font(Theme.mono(12))
                        .foregroundStyle(theme.textMuted)
                    Spacer()
                    Text("\(pct)/100%")
                        .font(Theme.mono(15, medium: true))
                        .foregroundStyle(theme.textPure)
                        .monospacedDigit()
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.09))
                        Capsule()
                            .fill(theme.textPrimary)
                            .frame(width: max(pct > 0 ? 6 : 0, geo.size.width * CGFloat(min(100, max(0, pct))) / 100.0))
                            .animation(.spring(response: 0.36, dampingFraction: 0.84), value: pct)
                    }
                }
                .frame(height: 5)

                VStack(spacing: 4) {
                    ForEach(0..<rowCount, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<colCount, id: \.self) { col in
                                let idx = row * colCount + col
                                if idx < alphabet.count {
                                    let letter = alphabet[idx]
                                    let stat = state.keyStats[letter]
                                    let mastered = pct == 100 || state.isLetterMastered(letter)
                                    let isWeak = !mastered && (stat?.weight ?? 0) >= 0.65 && (stat?.errors ?? 0) > 0
                                    let practiced = (stat?.hits ?? 0) > 0

                                    Text(letter)
                                        .font(Theme.mono(11, medium: mastered || isWeak))
                                        .foregroundStyle(
                                            mastered
                                                ? Color(hex: 0x111111)
                                                : (isWeak ? theme.textPure : (practiced ? theme.textSecondary : theme.textUpcoming))
                                        )
                                        .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22)
                                        .background(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .fill(
                                                    mastered
                                                        ? theme.textPrimary
                                                        : (practiced || isWeak ? Color.white.opacity(0.11) : Color.white.opacity(0.035))
                                                )
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .strokeBorder(isWeak ? theme.errorBright.opacity(0.75) : Color.clear, lineWidth: 0.9)
                                        )
                                } else {
                                    Color.clear.frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22)
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    Text("lvl \(state.level) · \(state.xp)/100 xp")
                        .font(Theme.mono(11.5))
                        .foregroundStyle(theme.textMuted)
                        .monospacedDigit()
                    Spacer()
                    if keys.isEmpty {
                        Text(pct == 100 ? "calibrated" : "ready")
                            .font(Theme.mono(11.5))
                            .foregroundStyle(theme.textDim)
                    } else {
                        Text("weak: \(keys.joined(separator: " "))")
                            .font(Theme.mono(11.5, medium: true))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                    }
                }

                if pct == 100 {
                    Button {
                        FeedbackManager.lightImpact()
                        store.celebrationLanguage = lang
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 13, weight: .medium))
                            Text("replay 100% animation")
                                .font(Theme.mono(12, medium: true))
                        }
                        .foregroundStyle(Color(hex: 0x111111))
                        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                        .background(Capsule().fill(theme.textPrimary))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)

        if state.level > 1 || state.completedDrills > 0 || !state.keyStats.isEmpty {
            divider(theme)
            Button {
                FeedbackManager.lightImpact()
                store.resetTrainingProgress(for: lang)
                if store.settings.isTrainingActive {
                    engine.startNewTest(settings: store.settings)
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.textMuted)
                        .frame(width: 22)
                    Text("reset training progress")
                        .font(Theme.ui(15, weight: .regular))
                        .foregroundStyle(theme.textMuted)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 46)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func toggleRow(icon: String, label: String, isOn: Binding<Bool>, theme: AppTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(theme.textMuted)
                .frame(width: 22)
            Text(label)
                .font(Theme.ui(15, weight: .regular))
                .foregroundStyle(theme.textPrimary)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(Color(hex: 0x8A8A8A))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
    }

    private func optionRow<T: Hashable>(
        icon: String,
        label: String,
        options: [T],
        selection: Binding<T>,
        title: @escaping (T) -> String,
        theme: AppTheme
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(theme.textMuted)
                .frame(width: 22)
            Text(label)
                .font(Theme.ui(15, weight: .regular))
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: 8)
            SegmentedPillPicker(
                options: options,
                selection: selection,
                title: title,
                theme: theme
            )
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
    }
}
