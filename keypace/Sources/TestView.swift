import SwiftUI
import UIKit

struct TestView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var engine: TypingEngine
    @Binding var isKeyboardFocused: Bool
    @Binding var showLanguagePicker: Bool
    let isActiveTab: Bool

    @Namespace private var topGlassNS

    @State private var isPressingKind: Bool = false
    @State private var isPressingVal: Bool = false
    @State private var restartSpin: Double = 0
    @State private var renderedDisplayMode: DisplayMode = .tape

    var body: some View {
        let theme = AppTheme(oledBlack: store.settings.oledBlack)
        let isFinished: Bool = {
            if case .finished = engine.phase { return true }
            return false
        }()

        ZStack {
            AmbientCanvasBackground(oledBlack: store.settings.oledBlack)

            if case .finished = engine.phase, let session = engine.lastSession {
                ResultsView(
                    session: session,
                    onNextTest: {
                        store.applySmartTrainingModeIfNeeded(lastAccuracy: session.accuracy)
                        engine.startNewTest(settings: store.settings)
                        isKeyboardFocused = true
                    },
                    onRepeatSameWords: {
                        engine.repeatSameWords(settings: store.settings)
                        isKeyboardFocused = true
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.985)))
            } else {
                typingCanvas(theme: theme)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: isFinished)
        .onAppear {
            renderedDisplayMode = store.settings.displayMode
        }
        .onChange(of: isActiveTab) { _, active in
            if active && renderedDisplayMode != store.settings.displayMode {
                renderedDisplayMode = store.settings.displayMode
            }
        }
        .onChange(of: store.settings.displayMode) { _, next in
            if isActiveTab && renderedDisplayMode != next {
                renderedDisplayMode = next
            }
        }
    }

    @ViewBuilder
    private func typingCanvas(theme: AppTheme) -> some View {
        let isTyping = engine.phase == .typing

        ZStack {
            HiddenKeyboardInput(
                isFocused: $isKeyboardFocused,
                onCharacter: { engine.handleCharacter($0, settings: store.settings) },
                onBackspace: { engine.handleBackspace(settings: store.settings) },
                onSpace: { engine.handleSpace(settings: store.settings) }
            )
            .frame(width: 1, height: 1)
            .opacity(0.01)
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                ZStack {
                    if !isTyping {
                        interactiveTopControls(theme: theme)
                            .transition(.opacity)
                    }
                }
                .frame(height: 98)
                .padding(.top, 10)
                .animation(.easeOut(duration: 0.15), value: isTyping)

                Spacer(minLength: 16)

                LiveCounterView(engine: engine)
                    .frame(height: 48)
                    .opacity(isTyping && store.settings.liveCounter ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: isTyping)
                    .padding(.bottom, 10)

                if renderedDisplayMode == .tape {
                    SmoothTapeView(
                        engine: engine,
                        fontSize: CGFloat(store.settings.fontSize),
                        caretStyle: store.settings.caretStyle,
                        smoothCaret: store.settings.smoothCaret,
                        oledBlack: store.settings.oledBlack,
                        springDuration: store.settings.tapeSpringDuration,
                        springBounce: store.settings.springBounce
                    )
                    .frame(height: 68)
                    .allowsHitTesting(false)
                } else {
                    SmoothLinesView(
                        engine: engine,
                        fontSize: CGFloat(store.settings.fontSize),
                        caretStyle: store.settings.caretStyle,
                        smoothCaret: store.settings.smoothCaret,
                        oledBlack: store.settings.oledBlack,
                        springDuration: store.settings.linesSpringDuration,
                        springBounce: store.settings.springBounce
                    )
                    .frame(height: SmoothLinesUIView.preferredHeight(for: CGFloat(store.settings.fontSize)))
                    .padding(.horizontal, 24)
                    .allowsHitTesting(false)
                }

                hintSlot(theme: theme, showHint: engine.phase == .idle && !isKeyboardFocused)
                    .padding(.top, 18)

                Spacer(minLength: isKeyboardFocused ? 14 : 44)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                isKeyboardFocused = true
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 28)
                    .onEnded { value in
                        if value.translation.height > 40 && abs(value.translation.height) > abs(value.translation.width) {
                            dismissTyping()
                        }
                    }
            )
        }
        .overlay(alignment: .bottomTrailing) {
            if isTyping || isKeyboardFocused {
                HStack(spacing: 10) {
                    Button {
                        dismissTyping()
                    } label: {
                        Image(systemName: "keyboard.chevron.compact.down")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(theme.textSecondary)
                            .frame(width: 44, height: 44)
                            .background(
                                Circle()
                                    .fill(Color(hex: 0x1A1A1C).opacity(0.94))
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                                    )
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("dismiss keyboard")

                    Button {
                        FeedbackManager.lightImpact()
                        withAnimation(.easeOut(duration: 0.28)) {
                            restartSpin += 360
                        }
                        engine.startNewTest(settings: store.settings)
                        isKeyboardFocused = true
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(theme.textPrimary)
                            .rotationEffect(.degrees(restartSpin))
                            .frame(width: 44, height: 44)
                            .background(
                                Circle()
                                    .fill(Color(hex: 0x1A1A1C).opacity(0.94))
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                                    )
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("restart test")
                }
                .padding(.trailing, 18)
                .padding(.bottom, 12)
                .transition(.opacity.combined(with: .scale(scale: 0.90)))
            }
        }
        .animation(.easeOut(duration: 0.18), value: isTyping || isKeyboardFocused)
    }

    // MARK: - Top Interactive Liquid Glass Controls

    private func interactiveTopControls(theme: AppTheme) -> some View {
        AdaptiveGlassContainer(spacing: 10) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    modeKindCapsule(theme: theme)
                    modeValueCapsule(theme: theme)
                }
                .opacity(store.settings.isTrainingAutoModeActive ? 0.62 : 1.0)
                .allowsHitTesting(!store.settings.isTrainingAutoModeActive)
                .padding(.horizontal, 18)

                HStack(spacing: 8) {
                    languageButton(theme: theme)
                    if store.settings.isTrainingActive {
                        trainingBadge(theme: theme)
                    }
                }
            }
        }
    }

    private func modeKindCapsule(theme: AppTheme) -> some View {
        let kinds = ModeKind.allCases
        let count = max(1, kinds.count)
        let activeIndex = kinds.firstIndex(of: store.settings.modeKind) ?? 0
        let segW: CGFloat = 56
        let totalW = segW * CGFloat(count)

        return ZStack(alignment: .leading) {
            PillTrackIndicator(
                selectedIndex: activeIndex,
                count: count,
                pillHeight: 36,
                fillColor: UIColor(white: 1.0, alpha: 0.16),
                borderColor: UIColor(white: 1.0, alpha: 0.24),
                borderWidth: 0.5
            )
            .frame(width: totalW, height: 36)
            .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(kinds) { kind in
                    let active = store.settings.modeKind == kind
                    Text(kind.rawValue)
                        .font(Theme.mono(12, medium: active))
                        .foregroundStyle(active ? theme.textPure : theme.textMuted)
                        .frame(width: segW, height: 36)
                        .contentShape(Rectangle())
                }
            }
        }
        .frame(width: totalW, height: 36)
        .padding(4)
        .frame(height: 44)
        .adaptiveGlassCapsule(interactive: true, id: "modeKindCapsule", in: topGlassNS)
        .scaleEffect(isPressingKind ? 1.055 : 1.0)
        .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isPressingKind)
        .overlay {
            GeometryReader { geo in
                Color.clear
                    .contentShape(Capsule())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if !isPressingKind {
                                    isPressingKind = true
                                }
                                let segW = max(1, geo.size.width / CGFloat(count))
                                let idx = min(count - 1, max(0, Int(value.location.x / segW)))
                                let picked = kinds[idx]
                                if store.settings.modeKind != picked {
                                    FeedbackManager.selectionTick()
                                    store.settings.modeKind = picked
                                    let nextSettings = store.settings
                                    DispatchQueue.main.async {
                                        engine.startNewTest(settings: nextSettings)
                                    }
                                }
                            }
                            .onEnded { _ in
                                isPressingKind = false
                            }
                    )
            }
        }
    }

    private func modeValueCapsule(theme: AppTheme) -> some View {
        let options = store.settings.modeKind.options
        let count = max(1, options.count)
        let activeIndex = options.firstIndex(of: store.settings.activeModeValue) ?? 0

        return ZStack(alignment: .leading) {
            PillTrackIndicator(
                selectedIndex: activeIndex,
                count: count,
                pillHeight: 36,
                fillColor: UIColor(white: 1.0, alpha: 0.16),
                borderColor: UIColor(white: 1.0, alpha: 0.24),
                borderWidth: 0.5
            )
            .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
            .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(options, id: \.self) { (val: Int) in
                    modeValueLabel(val, active: store.settings.activeModeValue == val, theme: theme)
                }
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
        .adaptiveGlassCapsule(interactive: true, id: "modeValCapsule", in: topGlassNS)
        .scaleEffect(isPressingVal ? 1.055 : 1.0)
        .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isPressingVal)
        .overlay {
            GeometryReader { geo in
                Color.clear
                    .contentShape(Capsule())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if !isPressingVal {
                                    isPressingVal = true
                                }
                                let segW = max(1, geo.size.width / CGFloat(count))
                                let idx = min(count - 1, max(0, Int(value.location.x / segW)))
                                let picked = options[idx]
                                if store.settings.activeModeValue != picked {
                                    FeedbackManager.selectionTick()
                                    store.settings.activeModeValue = picked
                                    let nextSettings = store.settings
                                    DispatchQueue.main.async {
                                        engine.startNewTest(settings: nextSettings)
                                    }
                                }
                            }
                            .onEnded { _ in
                                isPressingVal = false
                            }
                    )
            }
        }
    }

    private func modeValueLabel(_ val: Int, active: Bool, theme: AppTheme) -> some View {
        Text("\(val)")
            .font(Theme.mono(12, medium: active))
            .foregroundStyle(active ? theme.textPure : theme.textMuted)
            .monospacedDigit()
            .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
            .contentShape(Rectangle())
    }

    private func languageButton(theme: AppTheme) -> some View {
        Button {
            FeedbackManager.lightImpact()
            isKeyboardFocused = false
            showLanguagePicker = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.system(size: 12, weight: .medium))
                Text(store.settings.language.rawValue)
                    .font(Theme.mono(12.5, medium: true))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(theme.textDim)
            }
            .foregroundStyle(theme.textPrimary)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .adaptiveGlassCapsule(interactive: true)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func trainingBadge(theme: AppTheme) -> some View {
        let state = store.trainingState(for: store.settings.language)
        let autoTag = store.settings.trainingAutoMode ? " · auto" : ""
        let label: String
        if !state.isCalibrated {
            label = "calibrating · \(state.completedDrills)/\(LanguageTrainingState.calibrationDrillsRequired)\(autoTag)"
        } else {
            let pct = state.completionPercent(for: store.settings.language)
            let keys = state.focusKeys.isEmpty ? (store.settings.trainingAutoMode ? "auto" : "ready") : state.focusKeys.joined(separator: " ")
            label = "lvl \(state.level) · \(pct)% · \(keys)"
        }

        return HStack(spacing: 5) {
            Image(systemName: "scope")
                .font(.system(size: 11, weight: .medium))
            Text(label)
                .font(Theme.mono(11.5, medium: true))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(theme.textPrimary)
        .padding(.horizontal, 13)
        .frame(height: 36)
        .adaptiveGlassCapsule(interactive: false)
        .frame(minHeight: 44)
    }

    // MARK: - Non-Jumping Center Slots

    private func hintSlot(theme: AppTheme, showHint: Bool) -> some View {
        Text("tap anywhere to type")
            .font(Theme.mono(12))
            .foregroundStyle(theme.textDim)
            .frame(height: 36)
            .opacity(showHint ? 0.85 : 0)
            .animation(.easeOut(duration: 0.22), value: showHint)
    }

    private func dismissTyping() {
        FeedbackManager.lightImpact()
        isKeyboardFocused = false
        if engine.phase == .typing {
            engine.startNewTest(settings: store.settings)
        }
    }
}
