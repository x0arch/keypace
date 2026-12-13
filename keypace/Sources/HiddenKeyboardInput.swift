import SwiftUI
import UIKit

struct HiddenKeyboardInput: UIViewRepresentable {
    @Binding var isFocused: Bool
    var onCharacter: (String) -> Void
    var onBackspace: () -> Void
    var onSpace: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> DirectKeyInputView {
        let view = DirectKeyInputView()
        let coordinator = context.coordinator
        view.onCharacter = { ch in
            MainActor.assumeIsolated {
                coordinator.parent.onCharacter(ch)
            }
        }
        view.onBackspace = {
            MainActor.assumeIsolated {
                coordinator.parent.onBackspace()
            }
        }
        view.onSpace = {
            MainActor.assumeIsolated {
                coordinator.parent.onSpace()
            }
        }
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

final class DirectKeyInputView: UIView, UIKeyInput, UITextInputTraits {
    var onCharacter: ((String) -> Void)?
    var onBackspace: (() -> Void)?
    var onSpace: (() -> Void)?
    var onFocusChanged: ((Bool) -> Void)?
    var desiredFocus: Bool = false

    // MARK: - UITextInputTraits
    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var smartQuotesType: UITextSmartQuotesType = .no
    var smartDashesType: UITextSmartDashesType = .no
    var smartInsertDeleteType: UITextSmartInsertDeleteType = .no
    var inlinePredictionType: UITextInlinePredictionType = .no
    @available(iOS 18.0, *)
    var writingToolsBehavior: UIWritingToolsBehavior {
        get { .none }
        set {}
    }

    @available(iOS 18.0, *)
    var mathExpressionCompletionType: UITextMathExpressionCompletionType {
        get { .no }
        set {}
    }
    var keyboardType: UIKeyboardType = .default
    var keyboardAppearance: UIKeyboardAppearance = .dark
    var returnKeyType: UIReturnKeyType = .default

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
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

    override var canBecomeFirstResponder: Bool { true }

    var hasText: Bool { true }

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

    func insertText(_ text: String) {
        if text.utf8.count == 1, let byte = text.utf8.first {
            if byte == 32 || byte == 10 || byte == 13 {
                onSpace?()
            } else if byte >= 65 && byte <= 90 {
                onCharacter?(String(UnicodeScalar(byte + 32)))
            } else if byte >= 33 && byte < 127 {
                onCharacter?(text)
            }
            return
        }
        if text == ". " {
            onSpace?()
            return
        }
        for ch in text {
            if ch == " " || ch == "\n" || ch == "\r" {
                onSpace?()
            } else if !ch.unicodeScalars.allSatisfy({ $0.value < 32 }) {
                onCharacter?(String(ch).lowercased())
            }
        }
    }

    func deleteBackward() {
        onBackspace?()
    }
}
