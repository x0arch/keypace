import SwiftUI
import UIKit

struct HiddenKeyboardInput: UIViewRepresentable {
    @Binding var isFocused: Bool
    let engine: TypingEngine
    let settings: () -> AppSettings

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> DirectKeyInputView {
        let view = DirectKeyInputView()
        let coordinator = context.coordinator
        view.engine = engine
        view.settings = { coordinator.parent.settings() }
        view.onFocusChanged = { focused in
            MainActor.assumeIsolated {
                coordinator.lastDesiredFocus = focused
                if coordinator.parent.isFocused != focused {
                    coordinator.parent.isFocused = focused
                }
            }
        }
        return view
    }

    func updateUIView(_ uiView: DirectKeyInputView, context: Context) {
        context.coordinator.parent = self
        uiView.desiredFocus = isFocused
        uiView.syncWord()

        guard context.coordinator.lastDesiredFocus != isFocused else { return }
        context.coordinator.lastDesiredFocus = isFocused

        if isFocused && !uiView.isFirstResponder {
            DispatchQueue.main.async {
                if uiView.window != nil && uiView.desiredFocus && !uiView.isFirstResponder {
                    uiView.becomeFirstResponder()
                }
            }
        } else if !isFocused && uiView.isFirstResponder {
            DispatchQueue.main.async {
                if !uiView.desiredFocus && uiView.isFirstResponder {
                    uiView.resignFirstResponder()
                }
            }
        }
    }

    final class Coordinator: NSObject {
        var parent: HiddenKeyboardInput
        var lastDesiredFocus: Bool?

        init(_ parent: HiddenKeyboardInput) {
            self.parent = parent
        }
    }
}

final class DirectKeyInputView: UITextField, UITextFieldDelegate {
    weak var engine: TypingEngine?
    var settings: (() -> AppSettings)?
    var onFocusChanged: ((Bool) -> Void)?
    var desiredFocus = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        addTarget(self, action: #selector(wordChanged), for: .editingChanged)
        autocorrectionType = .no
        autocapitalizationType = .none
        spellCheckingType = .no
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no
        inlinePredictionType = .no
        if #available(iOS 18.0, *) {
            writingToolsBehavior = .none
            mathExpressionCompletionType = .no
        }
        keyboardAppearance = .dark
        textColor = .clear
        tintColor = .clear
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboardWillHide),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil && desiredFocus && !isFirstResponder {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window != nil, self.desiredFocus, !self.isFirstResponder else { return }
                self.becomeFirstResponder()
            }
        }
    }

    @discardableResult
    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder()
        if result {
            onFocusChanged?(true)
        }
        return result
    }

    @discardableResult
    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        if result {
            onFocusChanged?(false)
        }
        return result
    }

    @objc private func handleKeyboardWillHide() {
        if isFirstResponder {
            resignFirstResponder()
        } else {
            onFocusChanged?(false)
        }
    }

    // Keep only the active word as keyboard context, including after a restart.
    func syncWord() {
        guard markedTextRange == nil, let engine, text != engine.currentInput else { return }
        text = engine.currentInput
    }

    @objc private func wordChanged() {
        guard markedTextRange == nil, let engine, let settings else { return }
        engine.applyKeyboardEdit(text ?? "", settings: settings())
        syncWord()
    }

    override func deleteBackward() {
        if hasText || markedTextRange != nil {
            super.deleteBackward()
        } else if let settings {
            // Backspace at a word boundary can reopen the preceding mistake.
            engine?.handleBackspace(settings: settings())
            syncWord()
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let settings {
            engine?.handleSpace(settings: settings())
            syncWord()
        }
        return false
    }
}
