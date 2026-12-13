import SwiftUI
import UIKit

enum AppTab: String, CaseIterable, Hashable, Identifiable {
    case test
    case stats
    case settings

    var id: String { rawValue }
}

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var engine: TypingEngine
    @State private var selectedTab: AppTab = .test
    @State private var isKeyboardFocused: Bool = false
    @State private var showLanguagePicker: Bool = false
    @State private var showResetConfirm: Bool = false

    var body: some View {
        let theme = AppTheme(oledBlack: store.settings.oledBlack)

        ZStack {
            mainTabView(theme: theme)

            if showResetConfirm {
                ResetConfirmSheet(
                    sessionsCount: store.sessions.count,
                    theme: theme,
                    onConfirm: {
                        store.resetAllStats()
                        showResetConfirm = false
                    },
                    onCancel: {
                        showResetConfirm = false
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            if let celebLang = store.celebrationLanguage {
                TrainingMasteryCelebrationView(
                    language: celebLang,
                    hapticsEnabled: store.settings.hapticKeypress,
                    theme: theme,
                    onDismiss: {
                        FeedbackManager.lightImpact()
                        store.celebrationLanguage = nil
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
                .zIndex(20)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: showResetConfirm)
        .animation(.spring(response: 0.34, dampingFraction: 0.85), value: store.celebrationLanguage)
        .sheet(isPresented: $showLanguagePicker) {
            LanguagePickerSheet()
                .environmentObject(store)
                .environmentObject(engine)
        }
        .onAppear {
            engine.attach(store: store)
        }
        .onChange(of: selectedTab) { _, newTab in
            FeedbackManager.lightImpact()
            if newTab != .test {
                isKeyboardFocused = false
            }
        }
        .onChange(of: engine.phase) { _, newPhase in
            if case .finished = newPhase {
                isKeyboardFocused = false
            }
        }
        .onChange(of: isKeyboardFocused) { _, focused in
            if !focused && engine.phase == .typing {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 60_000_000)
                    if !isKeyboardFocused && engine.phase == .typing {
                        engine.startNewTest(settings: store.settings)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func mainTabView(theme: AppTheme) -> some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $selectedTab) {
                Tab("test", systemImage: "keyboard", value: AppTab.test) {
                    TestView(
                        isKeyboardFocused: $isKeyboardFocused,
                        showLanguagePicker: $showLanguagePicker,
                        isActiveTab: selectedTab == .test
                    )
                }

                Tab("stats", systemImage: "clock", value: AppTab.stats) {
                    StatsView()
                }

                Tab("settings", systemImage: "gearshape", value: AppTab.settings) {
                    SettingsView(showResetConfirm: $showResetConfirm)
                }
            }
            .tint(theme.textPrimary)
        } else {
            TabView(selection: $selectedTab) {
                TestView(
                    isKeyboardFocused: $isKeyboardFocused,
                    showLanguagePicker: $showLanguagePicker,
                    isActiveTab: selectedTab == .test
                )
                .tabItem { Label("test", systemImage: "keyboard") }
                .tag(AppTab.test)

                StatsView()
                    .tabItem { Label("stats", systemImage: "clock") }
                    .tag(AppTab.stats)

                SettingsView(showResetConfirm: $showResetConfirm)
                    .tabItem { Label("settings", systemImage: "gearshape") }
                    .tag(AppTab.settings)
            }
            .tint(theme.textPrimary)
        }
    }
}
