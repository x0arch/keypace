import XCTest
@testable import keypace

final class TypingEngineTests: XCTestCase {
    @MainActor
    func testDeadlineBeforeTimerFires() async throws {
        for action in ["letter", "space", "backspace"] {
            var time = 0.0
            let engine = TypingEngine(now: { time })
            var settings = AppSettings()
            settings.modeKind = .time
            settings.timeSeconds = 15
            settings.hapticKeypress = false
            settings.hapticError = false
            engine.startNewTest(with: ["train"], settings: settings)

            engine.handleCharacter("t", settings: settings)
            engine.handleCharacter("r", settings: settings)
            time = 14.99
            engine.handleCharacter("a", settings: settings)
            XCTAssertNil(engine.lastSession)
            XCTAssertEqual(engine.currentInput, "tra")

            time = action == "space" ? 15.0 : 15.01
            switch action {
            case "letter": engine.handleCharacter("!", settings: settings)
            case "space": engine.handleSpace(settings: settings)
            default: engine.handleBackspace(settings: settings)
            }
            let session = try XCTUnwrap(engine.lastSession)
            XCTAssertEqual(session.wordResults.first?.typed, "tra")
            XCTAssertEqual(session.wpm, 2)
            XCTAssertEqual(session.rawWpm, session.wpm)
            XCTAssertEqual(session.accuracy, 100)
            XCTAssertEqual(session.timeline.last?.wpm, session.wpm)
        }
    }

    @MainActor
    func testIncorrectPrefixDoesNotScore() async throws {
        var time = 0.0
        let engine = TypingEngine(now: { time })
        var settings = AppSettings()
        settings.modeKind = .time
        settings.timeSeconds = 15
        settings.hapticError = false
        engine.startNewTest(with: ["train"], settings: settings)
        engine.handleCharacter("!", settings: settings)
        time = 15
        engine.handleBackspace(settings: settings)
        let session = try XCTUnwrap(engine.lastSession)
        XCTAssertEqual(session.wpm, 0)
        XCTAssertEqual(session.rawWpm, 1)
    }
}
