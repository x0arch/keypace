import XCTest
@testable import keypace

final class SessionHistoryTests: XCTestCase {
    @MainActor
    func testTimedResultSurvivesReopeningHistory() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        var time = 0.0
        let engine = TypingEngine(now: { time })
        var settings = AppSettings()
        settings.modeKind = .time
        settings.timeSeconds = 15
        settings.hapticKeypress = false
        settings.hapticError = false
        engine.startNewTest(with: ["train"], settings: settings)
        engine.handleCharacter("t", settings: settings)
        time = 15
        engine.handleSpace(settings: settings)
        let result = try XCTUnwrap(engine.lastSession)

        let store = AppStore(directory: directory)
        store.recordSession(result)
        // The store writes a snapshot on a background queue.
        let file = directory.appendingPathComponent("keypace-sessions.json")
        for _ in 0..<100 {
            if FileManager.default.fileExists(atPath: file.path) { break }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        let restored = AppStore(directory: directory)
        XCTAssertEqual(restored.sessions.map(\.id), [result.id])
        XCTAssertEqual(restored.sessions.first?.wordResults.first?.typed, "t")
    }
}
