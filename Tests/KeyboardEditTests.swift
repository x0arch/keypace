import XCTest
@testable import keypace

final class KeyboardEditTests: XCTestCase {
    @MainActor
    func testFastRussianTyping() async {
        var settings = AppSettings()
        settings.modeKind = .words
        settings.language = .russian
        settings.hapticKeypress = false
        settings.hapticError = false
        let engine = TypingEngine()
        for edits in [
            ["ч", "чт", "что", "что ", "с", "св", "све", "свет", "свет ",
             "р", "ре", "реш", "реше", "решен", "решени", "решение", "решение "],
            ["что свет ре", "решен", "решение "],
            ["что свет решер", "решени", "решени", "решение "]
        ] {
            engine.startNewTest(with: ["что", "свет", "решение", "польза"], settings: settings)
            for edit in edits {
                engine.applyKeyboardEdit(edit, settings: settings)
            }
            XCTAssertEqual(engine.typedWords, ["что", "свет", "решение"])
            XCTAssertEqual(engine.currentInput, "")
            XCTAssertEqual(engine.makeSnapshot().cursorCharCount, "что свет решение ".count)
        }
    }

    @MainActor
    func testEarlySpaceDoesNotSilentlyCorrectAMistake() async {
        var settings = AppSettings()
        settings.modeKind = .words
        settings.language = .russian
        settings.hapticKeypress = false
        settings.hapticError = false
        let engine = TypingEngine()
        engine.startNewTest(with: ["решение", "польза"], settings: settings)
        engine.applyKeyboardEdit("решери е", settings: settings)
        XCTAssertEqual(engine.typedWords, ["решери"])
        XCTAssertEqual(engine.currentInput, "е")
        engine.applyKeyboardEdit("", settings: settings)
        engine.handleBackspace(settings: settings)
        XCTAssertEqual(engine.currentInput, "решери")
        engine.applyKeyboardEdit("решение ", settings: settings)
        XCTAssertEqual(engine.typedWords, ["решение"])
    }
}
