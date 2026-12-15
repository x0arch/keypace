import UIKit
import XCTest
@testable import keypace

final class KeyboardFieldTests: XCTestCase {
    @MainActor
    func testWordContextAndBackspaceAcrossSpace() async {
        var settings = AppSettings()
        settings.modeKind = .words
        settings.language = .russian
        settings.hapticKeypress = false
        settings.hapticError = false
        let engine = TypingEngine()
        let field = DirectKeyInputView(frame: .zero)
        field.engine = engine
        field.settings = { settings }
        engine.startNewTest(with: ["решение", "польза"], settings: settings)

        for text in ["реше", "решер", "решер "] {
            field.text = text
            field.sendActions(for: .editingChanged)
        }
        XCTAssertEqual(engine.typedWords, ["решер"])
        XCTAssertEqual(field.text, "")
        field.deleteBackward()
        XCTAssertEqual(field.text, "решер")

        field.text = "решение"
        field.sendActions(for: .editingChanged)
        XCTAssertFalse(field.textFieldShouldReturn(field))
        XCTAssertEqual(engine.typedWords, ["решение"])
        XCTAssertEqual(field.text, "")
    }
}
