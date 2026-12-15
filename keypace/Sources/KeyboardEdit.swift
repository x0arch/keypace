extension TypingEngine {
    // UIKit can commit a replacement or several keys in one editing event.
    // Compare graphemes so an edit never splits a composed letter.
    func applyKeyboardEdit(_ text: String, settings: AppSettings) {
        let prefix = zip(currentInput, text).prefix { $0 == $1 }.count
        let removed = currentInput.count - prefix
        for _ in 0..<removed {
            handleBackspace(settings: settings)
        }
        let inserted = text.dropFirst(prefix)
        if inserted == ". " {
            handleSpace(settings: settings)
            return
        }
        for ch in inserted {
            if ch == " " || ch.isNewline {
                handleSpace(settings: settings)
            } else if !ch.unicodeScalars.allSatisfy({ $0.value < 32 || $0.value == 127 }) {
                handleCharacter(String(ch).lowercased(), settings: settings)
            }
        }
    }
}
