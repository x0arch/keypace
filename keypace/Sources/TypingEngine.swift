import Foundation
import SwiftUI
import UIKit

enum TypingPhase: Equatable {
    case idle
    case typing
    case finished(UUID)
}

struct TapeSnapshot {
    let words: [String]
    let typedWords: [String]
    let currentWordIndex: Int
    let currentInput: String
    let cursorCharCount: Int
    let resetToken: Int
    let isIdleAtStart: Bool
}

@MainActor
final class TypingEngine: ObservableObject {
    @Published private(set) var phase: TypingPhase = .idle
    private(set) var counterText: String = "1/10"
    private(set) var progressFraction: Double = 0.0

    private(set) var words: [String] = []
    private(set) var typedWords: [String] = []
    private(set) var currentWordIndex: Int = 0
    private(set) var currentInput: String = ""
    private(set) var lastSession: TestSession?

    weak var boundTapeReceiver: AnyObject?
    var onTapeChanged: ((TapeSnapshot, Bool) -> Void)?
    weak var boundCounterReceiver: AnyObject?
    var onCounterChanged: ((String, Double) -> Void)?

    private var timer: Timer?
    private let now: () -> TimeInterval
    private var startTime: TimeInterval?
    private var lastSampledSecond: Int = 0
    private var timeline: [TestSecondPoint] = []
    private var totalKeystrokes: Int = 0
    private var correctKeystrokes: Int = 0
    private var errorsThisSecond: Int = 0
    private var perSecondRaw: [Double] = []
    private var activeSettings = AppSettings()
    private var resetToken: Int = 0
    private var cursorCharCount: Int = 0
    private var committedCorrect: Int = 0
    private var committedIncorrect: Int = 0
    private var committedExtra: Int = 0
    private var committedMissed: Int = 0
    private var committedWpmCorrect: Int = 0
    private var committedWpmSpaces: Int = 0
    private var committedRawSpaces: Int = 0
    private var drillCharHits: [Character: Int] = [:]
    private var drillCharErrors: [Character: Int] = [:]
    private var lastSampledTotalChars: Int = 0
    private var resignObserver: NSObjectProtocol?
    private weak var store: AppStore?

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.now = now
        resignObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.phase == .typing else { return }
                self.startNewTest(settings: self.activeSettings)
            }
        }
    }

    deinit {
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
    }

    func attach(store: AppStore) {
        self.store = store
        if words.isEmpty {
            startNewTest(settings: store.settings)
        }
    }

    func makeSnapshot() -> TapeSnapshot {
        TapeSnapshot(
            words: words,
            typedWords: typedWords,
            currentWordIndex: currentWordIndex,
            currentInput: currentInput,
            cursorCharCount: cursorCharCount,
            resetToken: resetToken,
            isIdleAtStart: phase == .idle && currentWordIndex == 0 && currentInput.isEmpty
        )
    }

    func startNewTest(settings: AppSettings) {
        let count = settings.modeKind == .words ? settings.wordsCount : max(80, settings.timeSeconds * 3)
        let generated = store?.generateWords(for: settings, count: count)
            ?? WordBank.generateWords(for: settings.language, count: count)
        startNewTest(with: generated, settings: settings)
    }

    func repeatSameWords(settings: AppSettings) {
        let seed = lastSession?.wordResults.map(\.target) ?? words
        let nextWords: [String]
        if seed.isEmpty {
            nextWords = store?.generateWords(for: settings, count: settings.wordsCount)
                ?? WordBank.generateWords(for: settings.language, count: settings.wordsCount)
        } else {
            nextWords = seed
        }
        startNewTest(with: nextWords, settings: settings)
    }

    func startNewTest(with newWords: [String], settings: AppSettings) {
        stopTimer()
        activeSettings = settings
        words = newWords
        typedWords = []
        currentWordIndex = 0
        currentInput = ""
        cursorCharCount = 0
        committedCorrect = 0
        committedIncorrect = 0
        committedExtra = 0
        committedMissed = 0
        committedWpmCorrect = 0
        committedWpmSpaces = 0
        committedRawSpaces = 0
        drillCharHits.removeAll(keepingCapacity: true)
        drillCharErrors.removeAll(keepingCapacity: true)
        resetToken &+= 1
        startTime = nil
        lastSampledSecond = 0
        timeline = []
        totalKeystrokes = 0
        correctKeystrokes = 0
        errorsThisSecond = 0
        perSecondRaw = []
        lastSampledTotalChars = 0
        lastSession = nil
        if phase != .idle {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                phase = .idle
            }
        }
        updateCounterText()
        onTapeChanged?(makeSnapshot(), true)
        if settings.hapticKeypress {
            FeedbackManager.prepare()
        }
        if settings.keySound != .off {
            FeedbackManager.prepareAudioIfNeeded()
        }
    }

    // MARK: - Input Handling

    func handleCharacter(_ ch: String, settings: AppSettings) {
        tick()
        activeSettings = settings
        if case .finished = phase { return }
        guard currentWordIndex < words.count else { return }

        if ch == " " || ch == "\n" {
            handleSpace(settings: settings)
            return
        }

        beginTypingIfNeeded(settings: settings)

        let target = words[currentWordIndex]
        guard currentInput.count < target.count + 8 else { return }

        let idx = currentInput.count
        var effectiveCh = ch
        let isCorrect: Bool
        if idx < target.count {
            let targetChar = target[target.index(target.startIndex, offsetBy: idx)]
            if let typedChar = ch.first {
                let norm = Self.normalizedInputChar(typedChar, expected: targetChar, language: settings.language)
                isCorrect = (norm == targetChar)
                if norm != typedChar {
                    effectiveCh = String(norm)
                }
            } else {
                isCorrect = false
            }
            if settings.isTrainingActive && targetChar.isLetter {
                if isCorrect {
                    drillCharHits[targetChar, default: 0] &+= 1
                } else {
                    drillCharErrors[targetChar, default: 0] &+= 1
                }
            }
        } else {
            isCorrect = false
        }

        currentInput.append(effectiveCh)
        cursorCharCount += 1
        totalKeystrokes += 1
        if isCorrect {
            correctKeystrokes += 1
        } else {
            errorsThisSecond += 1
        }

        onTapeChanged?(makeSnapshot(), false)

        FeedbackManager.keyPressed(isError: !isCorrect, settings: settings)

        if settings.modeKind == .words,
           currentWordIndex == words.count - 1,
           currentInput == target {
            commitWord(target: target, typed: currentInput, followedBySpace: false)
            currentInput = ""
            currentWordIndex += 1
            finishTest()
        }
    }

    private static let latinBaseMap: [Character: Character] = [
        "é": "e", "è": "e", "ê": "e", "ë": "e", "ę": "e",
        "á": "a", "à": "a", "â": "a", "ä": "a", "ã": "a", "ą": "a",
        "í": "i", "ì": "i", "î": "i", "ï": "i", "ı": "i",
        "ó": "o", "ò": "o", "ô": "o", "ö": "o", "õ": "o",
        "ú": "u", "ù": "u", "û": "u", "ü": "u",
        "ç": "c", "ć": "c",
        "ñ": "n", "ń": "n",
        "ś": "s", "ş": "s", "ß": "s",
        "ź": "z", "ż": "z",
        "ł": "l", "ğ": "g"
    ]

    private static func normalizedInputChar(_ typed: Character, expected: Character, language: TypingLanguage) -> Character {
        if typed == expected { return expected }
        switch language {
        case .russian:
            if expected == "ъ" && typed == "ь" { return "ъ" }
            if expected == "ё" && typed == "е" { return "ё" }
        case .ukrainian:
            if expected == "ґ" && typed == "г" { return "ґ" }
        case .english:
            break
        default:
            if latinBaseMap[expected] == typed { return expected }
        }
        return typed
    }

    func handleSpace(settings: AppSettings) {
        tick()
        activeSettings = settings
        guard phase == .typing else { return }
        guard currentWordIndex < words.count else { return }
        guard !currentInput.isEmpty else { return }

        let target = words[currentWordIndex]
        if currentInput != target {
            if currentInput.count < target.count {
                errorsThisSecond += (target.count - currentInput.count)
                if settings.isTrainingActive {
                    for missedChar in target.dropFirst(currentInput.count) where missedChar.isLetter {
                        drillCharErrors[missedChar, default: 0] &+= 1
                    }
                }
            }
        } else {
            correctKeystrokes += 1
        }
        totalKeystrokes += 1

        commitWord(target: target, typed: currentInput, followedBySpace: true)
        currentInput = ""
        currentWordIndex += 1
        cursorCharCount += 1

        if settings.modeKind == .words {
            updateCounterText()
        }

        if settings.modeKind == .words && currentWordIndex >= words.count {
            finishTest()
            return
        } else if settings.modeKind == .time && currentWordIndex >= words.count - 20 {
            let more = store?.generateWords(for: settings, count: 40)
                ?? WordBank.generateWords(for: settings.language, count: 40)
            words.append(contentsOf: more)
        }

        onTapeChanged?(makeSnapshot(), false)

        FeedbackManager.keyPressed(isError: false, settings: settings)
    }

    func handleBackspace(settings: AppSettings) {
        tick()
        activeSettings = settings
        guard phase == .typing else { return }

        if !currentInput.isEmpty {
            currentInput.removeLast()
            cursorCharCount = max(0, cursorCharCount - 1)
            onTapeChanged?(makeSnapshot(), false)
            FeedbackManager.keyPressed(isError: false, settings: settings)
        } else if currentWordIndex > 0, !typedWords.isEmpty {
            let prevIndex = currentWordIndex - 1
            if typedWords[prevIndex] != words[prevIndex] {
                currentWordIndex = prevIndex
                let popped = typedWords.removeLast()
                let diff = Self.wordDiffCounts(target: words[prevIndex], typed: popped)
                committedCorrect = max(0, committedCorrect - diff.correct)
                committedIncorrect = max(0, committedIncorrect - diff.incorrect)
                committedExtra = max(0, committedExtra - diff.extra)
                committedMissed = max(0, committedMissed - diff.missed)
                committedRawSpaces = max(0, committedRawSpaces - 1)
                currentInput = popped
                cursorCharCount = max(0, cursorCharCount - 1)
                if settings.modeKind == .words {
                    updateCounterText()
                }
                onTapeChanged?(makeSnapshot(), false)
                FeedbackManager.keyPressed(isError: false, settings: settings)
            }
        }
    }

    private func beginTypingIfNeeded(settings: AppSettings) {
        guard phase == .idle else { return }
        startTime = now()
        withAnimation(.easeOut(duration: 0.15)) {
            phase = .typing
        }
        updateCounterText(elapsed: 0)
        startTimer()
    }

    // MARK: - Timer & Sampling

    private func startTimer() {
        stopTimer()
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // Sample before editing too: the main run loop can deliver a key before a delayed timer.
    private func tick() {
        guard phase == .typing, let start = startTime else { return }
        let elapsed = now() - start

        let wholeSec = Int(floor(elapsed))
        let targetSec = activeSettings.modeKind == .time
            ? min(wholeSec, activeSettings.timeSeconds)
            : wholeSec
        if targetSec > lastSampledSecond {
            while lastSampledSecond < targetSec {
                lastSampledSecond += 1
                recordSecondSample(second: lastSampledSecond)
            }
            if activeSettings.modeKind == .time {
                updateCounterText(elapsed: targetSec)
            }
        }

        if activeSettings.modeKind == .time && elapsed >= Double(activeSettings.timeSeconds) {
            if !currentInput.isEmpty && currentWordIndex < words.count {
                commitWord(
                    target: words[currentWordIndex],
                    typed: currentInput,
                    followedBySpace: false,
                    isPartialTimeEnd: true
                )
                currentInput = ""
                currentWordIndex += 1
            }
            finishTest()
        }
    }

    private func updateCounterText(elapsed: Int = 0) {
        let next: String
        let nextProgress: Double
        switch activeSettings.modeKind {
        case .words:
            let total = max(1, activeSettings.wordsCount)
            let shownIndex = min(max(1, words.count), currentWordIndex + 1)
            next = "\(shownIndex)/\(activeSettings.wordsCount)"
            nextProgress = min(1.0, max(0.0, Double(currentWordIndex) / Double(total)))
        case .time:
            let total = max(1, activeSettings.timeSeconds)
            let left = max(0, activeSettings.timeSeconds - elapsed)
            next = "\(left)"
            nextProgress = phase == .idle ? 0.0 : min(1.0, max(0.0, Double(elapsed) / Double(total)))
        }
        if counterText != next || progressFraction != nextProgress {
            counterText = next
            progressFraction = nextProgress
            onCounterChanged?(next, nextProgress)
        }
    }

    private func recordSecondSample(second: Int) {
        let stats = currentCharCounts(includeCurrent: true)
        let totalNow = stats.correct + stats.incorrect + stats.extra + stats.rawSpaces
        let correctNow = stats.wpmCorrect + stats.wpmSpaces

        let minuteFactor = 60.0 / Double(max(1, second)) / 5.0
        let cumWpm = Int(round(Double(correctNow) * minuteFactor))
        let cumRaw = Int(round(Double(totalNow) * minuteFactor))

        let deltaRaw = max(0, totalNow - lastSampledTotalChars)
        lastSampledTotalChars = totalNow
        perSecondRaw.append(Double(deltaRaw) * 12.0)

        timeline.append(
            TestSecondPoint(
                second: second,
                wpm: max(0, cumWpm),
                rawWpm: max(0, cumRaw),
                errors: errorsThisSecond
            )
        )
        errorsThisSecond = 0
    }

    private func finishTest() {
        stopTimer()
        let elapsed = max(0.5, startTime.map { now() - $0 } ?? 1.0)
        let durationSec = activeSettings.modeKind == .time
            ? activeSettings.timeSeconds
            : max(1, Int(round(elapsed)))

        if timeline.isEmpty || lastSampledSecond < durationSec {
            recordSecondSample(second: max(1, durationSec))
        }

        let counts = currentCharCounts(includeCurrent: false)
        let effectiveCorrect = counts.wpmCorrect + counts.wpmSpaces
        let effectiveTotal = counts.correct + counts.incorrect + counts.extra + counts.rawSpaces

        let effectiveSeconds: Double = activeSettings.modeKind == .time
            ? Double(activeSettings.timeSeconds)
            : elapsed
        let minutes = max(1.0 / 60.0, effectiveSeconds / 60.0)
        let finalWpm = Int(round(Double(effectiveCorrect) / 5.0 / minutes))
        let finalRaw = Int(round(Double(effectiveTotal) / 5.0 / minutes))
        if timeline.count == 1, let only = timeline.first {
            timeline = [
                TestSecondPoint(second: 0, wpm: finalWpm, rawWpm: finalRaw, errors: 0),
                only
            ]
        }
        let acc = totalKeystrokes > 0
            ? max(0, min(100, Int(round(Double(correctKeystrokes) / Double(totalKeystrokes) * 100.0))))
            : 100
        let cons = computeConsistency()

        var results: [WordResult] = []
        results.reserveCapacity(typedWords.count)
        for i in 0..<typedWords.count where i < words.count {
            results.append(WordResult(target: words[i], typed: typedWords[i]))
        }

        let trainingEval: TrainingEvaluation?
        if activeSettings.isTrainingActive {
            trainingEval = store?.applyTrainingDrill(
                language: activeSettings.language,
                charHits: drillCharHits,
                charErrors: drillCharErrors,
                accuracy: acc,
                totalKeystrokes: totalKeystrokes
            )
        } else {
            trainingEval = nil
        }

        let session = TestSession(
            id: UUID(),
            date: Date(),
            modeKind: activeSettings.modeKind,
            modeValue: activeSettings.activeModeValue,
            displayMode: activeSettings.displayMode,
            language: activeSettings.language,
            wpm: max(0, finalWpm),
            rawWpm: max(0, finalRaw),
            accuracy: acc,
            consistency: cons,
            correctChars: counts.correct,
            incorrectChars: counts.incorrect,
            extraChars: counts.extra,
            missedChars: counts.missed,
            durationSeconds: durationSec,
            timeline: timeline,
            wordResults: results,
            isTraining: activeSettings.isTrainingActive ? true : nil,
            trainingLevel: trainingEval?.levelAfter,
            trainingLeveledUp: trainingEval?.leveledUp,
            trainingXpGain: trainingEval?.xpGain,
            trainingXpAfter: trainingEval?.xpAfter,
            trainingFocusKeys: trainingEval?.focusKeys,
            trainingCompletion: trainingEval?.completionPercent
        )

        lastSession = session
        progressFraction = 1.0
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            phase = .finished(session.id)
        }
        store?.recordSession(session)
    }

    private func commitWord(
        target: String,
        typed: String,
        followedBySpace: Bool,
        isPartialTimeEnd: Bool = false
    ) {
        let diff = Self.wordDiffCounts(target: target, typed: typed)
        committedCorrect &+= diff.correct
        committedIncorrect &+= diff.incorrect
        committedExtra &+= diff.extra
        if !isPartialTimeEnd {
            committedMissed &+= diff.missed
        }
        if followedBySpace {
            committedRawSpaces &+= 1
        }
        if isPartialTimeEnd {
            if diff.incorrect == 0 && diff.extra == 0 {
                committedWpmCorrect &+= diff.correct
            }
        } else if typed == target {
            committedWpmCorrect &+= diff.correct
            if followedBySpace {
                committedWpmSpaces &+= 1
            }
        }
        typedWords.append(typed)
    }

    private static func wordDiffCounts(target: String, typed: String) -> (correct: Int, incorrect: Int, extra: Int, missed: Int) {
        var correct = 0
        var incorrect = 0
        var tIdx = target.startIndex
        var pIdx = typed.startIndex
        while tIdx < target.endIndex && pIdx < typed.endIndex {
            if typed[pIdx] == target[tIdx] {
                correct &+= 1
            } else {
                incorrect &+= 1
            }
            target.formIndex(after: &tIdx)
            typed.formIndex(after: &pIdx)
        }
        let extra = typed.distance(from: pIdx, to: typed.endIndex)
        let missed = target.distance(from: tIdx, to: target.endIndex)
        return (correct, incorrect, extra, missed)
    }

    private func currentCharCounts(includeCurrent: Bool) -> (
        correct: Int,
        incorrect: Int,
        extra: Int,
        missed: Int,
        wpmCorrect: Int,
        wpmSpaces: Int,
        rawSpaces: Int
    ) {
        var correct = committedCorrect
        var incorrect = committedIncorrect
        var extra = committedExtra
        let missed = committedMissed
        var wpmCorrect = committedWpmCorrect
        let wpmSpaces = committedWpmSpaces
        let rawSpaces = committedRawSpaces

        if includeCurrent && !currentInput.isEmpty && currentWordIndex < words.count {
            let cur = Self.wordDiffCounts(target: words[currentWordIndex], typed: currentInput)
            correct &+= cur.correct
            incorrect &+= cur.incorrect
            extra &+= cur.extra
            if cur.incorrect == 0 && cur.extra == 0 {
                wpmCorrect &+= cur.correct
            }
        }

        return (correct, incorrect, extra, missed, wpmCorrect, wpmSpaces, rawSpaces)
    }

    private func computeConsistency() -> Int {
        guard perSecondRaw.count >= 2 else { return 100 }
        let mean = perSecondRaw.reduce(0, +) / Double(perSecondRaw.count)
        guard mean > 0 else { return 0 }
        let variance = perSecondRaw.reduce(0) { $0 + pow($1 - mean, 2) } / Double(perSecondRaw.count)
        let cov = sqrt(variance) / mean
        let kogasa = 100.0 * (1.0 - tanh(cov + pow(cov, 3) / 3.0 + pow(cov, 5) / 5.0))
        return max(0, min(100, Int(round(kogasa))))
    }
}
