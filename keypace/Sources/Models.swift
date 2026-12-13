import Foundation

enum ModeKind: String, Codable, CaseIterable, Identifiable {
    case time
    case words

    var id: String { rawValue }

    var options: [Int] {
        switch self {
        case .time: return [15, 30, 60, 120]
        case .words: return [10, 25, 50, 100]
        }
    }
}

enum DisplayMode: String, Codable, CaseIterable, Identifiable {
    case tape
    case lines
    var id: String { rawValue }
}

enum CaretStyle: String, Codable, CaseIterable, Identifiable {
    case line
    case block
    case under
    var id: String { rawValue }
}

enum KeySound: String, Codable, CaseIterable, Identifiable {
    case off
    case click
    case soft
    var id: String { rawValue }
}

enum TypingLanguage: String, Codable, CaseIterable, Identifiable {
    case english
    case russian
    case german
    case french
    case spanish
    case italian
    case portuguese
    case polish
    case ukrainian
    case turkish

    var id: String { rawValue }

    static let trainingLanguages: [TypingLanguage] = TypingLanguage.allCases

    var supportsTraining: Bool {
        true
    }

    var trainingAlphabet: [String] {
        switch self {
        case .english:
            return ["a","b","c","d","e","f","g","h","i","j","k","l","m",
                    "n","o","p","q","r","s","t","u","v","w","x","y","z"]
        case .russian:
            return ["а","б","в","г","д","е","ж","з","и","й","к","л","м","н","о","п",
                    "р","с","т","у","ф","х","ц","ч","ш","щ","ъ","ы","ь","э","ю","я"]
        case .german:
            return ["a","b","c","d","e","f","g","h","i","j","k","l","m","n","o","p",
                    "r","s","t","u","v","w","z","ö","ü","ß"]
        case .french:
            return ["a","b","c","d","e","f","g","h","i","j","l","m","n","o","p","q",
                    "r","s","t","u","v","x","y","è","é"]
        case .spanish:
            return ["a","b","c","d","e","g","h","i","j","l","m","n","o","p","q","r",
                    "s","t","u","v","y","z","á","é","í","ñ"]
        case .italian:
            return ["a","b","c","d","e","f","g","h","i","l","m","n","o","p","q","r",
                    "s","t","u","v","ù"]
        case .portuguese:
            return ["a","b","c","d","e","f","g","h","i","j","l","m","n","o","p","q",
                    "r","s","t","u","v","x","z","à","á","ã","é","ó"]
        case .polish:
            return ["a","b","c","d","e","g","h","i","j","k","l","m","n","o","p","r",
                    "s","t","u","w","y","z","ó","ć","ę","ł","ń","ś","ż"]
        case .ukrainian:
            return ["а","б","в","г","д","е","ж","з","и","й","к","л","м","н","о","п",
                    "р","с","т","у","х","ц","ч","ш","щ","ь","я","і"]
        case .turkish:
            return ["a","b","c","d","e","g","h","i","k","l","m","n","o","p","r","s",
                    "t","u","v","y","z","ç","ö","ü","ı","ş"]
        }
    }
}

enum StatsPeriod: String, CaseIterable, Identifiable {
    case day = "day"
    case week = "week"
    case month = "month"
    case allTime = "all time"

    var id: String { rawValue }
}

enum PBMode: String, CaseIterable, Identifiable {
    case words
    case time
    var id: String { rawValue }
}

enum HistoryFilter: String, CaseIterable, Identifiable {
    case tests
    case training
    var id: String { rawValue }
}

struct KeyMistakeStat: Codable, Equatable {
    var hits: Int = 0
    var errors: Int = 0
    var weight: Double = 0.0
}

struct LanguageTrainingState: Codable, Equatable {
    var level: Int = 1
    var xp: Int = 0 // 0..<100
    var completedDrills: Int = 0
    var keyStats: [String: KeyMistakeStat] = [:]
    var masteryCompleted: Bool? = nil

    static let targetHitsPerLetter: Int = 12
    static let calibrationDrillsRequired: Int = 3

    var isCalibrated: Bool {
        completedDrills >= Self.calibrationDrillsRequired
    }

    var remainingCalibrationDrills: Int {
        max(0, Self.calibrationDrillsRequired - completedDrills)
    }

    var targetAccuracy: Int {
        switch level {
        case 1...2: return 92
        case 3...4: return 94
        case 5...7: return 95
        default: return 96
        }
    }

    var focusLimit: Int {
        level <= 2 ? 3 : 4
    }

    var focusKeys: [String] {
        guard isCalibrated else { return [] }
        return keyStats
            .filter { $0.value.weight >= 0.35 && $0.value.errors > 0 }
            .sorted {
                if abs($0.value.weight - $1.value.weight) > 0.001 {
                    return $0.value.weight > $1.value.weight
                }
                return $0.key < $1.key
            }
            .prefix(focusLimit)
            .map(\.key)
    }

    func letterMastery(for key: String) -> Double {
        guard let stat = keyStats[key], stat.hits > 0 else { return 0.0 }
        let exposure = min(1.0, Double(stat.hits) / Double(Self.targetHitsPerLetter))
        let accuracyFactor: Double
        if stat.weight < 0.65 {
            accuracyFactor = 1.0
        } else {
            accuracyFactor = max(0.25, 1.0 / (1.0 + (stat.weight - 0.5) * 0.45))
        }
        return min(1.0, max(0.0, exposure * accuracyFactor))
    }

    func isLetterMastered(_ key: String) -> Bool {
        guard let stat = keyStats[key] else { return false }
        return stat.hits >= Self.targetHitsPerLetter && stat.weight < 0.65
    }

    func completionPercent(for language: TypingLanguage) -> Int {
        let alpha = language.trainingAlphabet
        guard !alpha.isEmpty else { return 0 }
        if masteryCompleted == true { return 100 }
        let masteredCount = alpha.filter { isLetterMastered($0) }.count
        if masteredCount == alpha.count { return 100 }
        let sum = alpha.reduce(0.0) { $0 + letterMastery(for: $1) }
        return min(99, max(0, Int(floor((sum / Double(alpha.count)) * 100.0))))
    }
}

struct TrainingEvaluation: Equatable {
    let levelAfter: Int
    let leveledUp: Bool
    let xpGain: Int
    let xpAfter: Int
    let focusKeys: [String]
    let completionPercent: Int?
    let justReachedFullMastery: Bool
    let isCalibrated: Bool
    let completedDrills: Int
}

struct TestSecondPoint: Codable, Hashable, Identifiable {
    var id: Int { second }
    let second: Int
    let wpm: Int
    let rawWpm: Int
    let errors: Int
}

struct WordResult: Codable, Hashable, Identifiable {
    let id: UUID
    let target: String
    let typed: String

    init(id: UUID = UUID(), target: String, typed: String) {
        self.id = id
        self.target = target
        self.typed = typed
    }

    var isCorrect: Bool { target == typed }
}

struct TestSession: Codable, Identifiable {
    let id: UUID
    let date: Date
    let modeKind: ModeKind
    let modeValue: Int
    let displayMode: DisplayMode
    let language: TypingLanguage
    let wpm: Int
    let rawWpm: Int
    let accuracy: Int
    let consistency: Int
    let correctChars: Int
    let incorrectChars: Int
    let extraChars: Int
    let missedChars: Int
    let durationSeconds: Int
    let timeline: [TestSecondPoint]
    let wordResults: [WordResult]
    var isTraining: Bool? = nil
    var trainingLevel: Int? = nil
    var trainingLeveledUp: Bool? = nil
    var trainingXpGain: Int? = nil
    var trainingXpAfter: Int? = nil
    var trainingFocusKeys: [String]? = nil
    var trainingCompletion: Int? = nil

    var isTrainingSession: Bool { isTraining == true }

    var errorWordCount: Int {
        wordResults.filter { !$0.isCorrect }.count
    }

    var headerSummary: String {
        let base = "\(modeKind.rawValue) \(modeValue) · \(language.rawValue) · \(displayMode.rawValue)"
        if isTrainingSession {
            return "\(base) · training lvl \(trainingLevel ?? 1)"
        }
        return base
    }

    var compactModeLabel: String {
        modeKind == .words ? "words \(modeValue)" : "time \(modeValue)s"
    }

    var charsTuple: String {
        "\(correctChars)/\(incorrectChars)/\(extraChars)/\(missedChars)"
    }
}

struct AppSettings: Codable, Equatable {
    var modeKind: ModeKind = .words
    var wordsCount: Int = 10
    var timeSeconds: Int = 30
    var language: TypingLanguage = .english
    var displayMode: DisplayMode = .tape
    var smoothCaret: Bool = true
    var caretStyle: CaretStyle = .line
    var liveCounter: Bool = true
    var hapticKeypress: Bool = true
    var hapticError: Bool = true
    var keySound: KeySound = .off
    var fontSize: Int = 28
    var oledBlack: Bool = false
    private var trainingEnabled: Bool? = nil
    private var trainingAutoModeEnabled: Bool? = nil
    private var tapeSpringDurationValue: Double? = nil
    private var springBounceValue: Double? = nil
    private var linesSpringDurationValue: Double? = nil

    var trainingMode: Bool {
        get { trainingEnabled ?? false }
        set { trainingEnabled = newValue ? true : nil }
    }

    var trainingAutoMode: Bool {
        get { trainingAutoModeEnabled ?? true }
        set { trainingAutoModeEnabled = newValue }
    }

    var isTrainingActive: Bool {
        trainingMode && language.supportsTraining
    }

    var isTrainingAutoModeActive: Bool {
        isTrainingActive && trainingAutoMode
    }

    var tapeSpringDuration: Double {
        get { tapeSpringDurationValue ?? 0.16 }
        set { tapeSpringDurationValue = min(0.30, max(0.06, newValue)) }
    }

    var springBounce: Double {
        get { springBounceValue ?? 0.0 }
        set { springBounceValue = min(0.25, max(0.0, newValue)) }
    }

    var linesSpringDuration: Double {
        get { linesSpringDurationValue ?? 0.13 }
        set { linesSpringDurationValue = min(0.25, max(0.06, newValue)) }
    }

    var activeModeValue: Int {
        get { modeKind == .words ? wordsCount : timeSeconds }
        set {
            if modeKind == .words {
                wordsCount = newValue
            } else {
                timeSeconds = newValue
            }
        }
    }
}

enum CSVExporter {
    static func escapeCell(_ raw: String) -> String {
        let needsNeutralize = raw.first.map {
            $0 == "=" || $0 == "+" || $0 == "-" || $0 == "@" || $0 == "\t" || $0 == "\r"
        } ?? false
        let safe = needsNeutralize ? "'" + raw : raw
        let escaped = safe.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    static func makeCSV(from sessions: [TestSession]) -> String {
        let iso = ISO8601DateFormatter()
        var lines = ["date,type,mode,language,wpm,raw,accuracy,consistency,correct,incorrect,extra,missed,duration_s"]
        for s in sessions {
            let row = [
                escapeCell(iso.string(from: s.date)),
                escapeCell(s.isTrainingSession ? "training" : "test"),
                escapeCell(s.compactModeLabel),
                escapeCell(s.language.rawValue),
                "\(s.wpm)",
                "\(s.rawWpm)",
                "\(s.accuracy)",
                "\(s.consistency)",
                "\(s.correctChars)",
                "\(s.incorrectChars)",
                "\(s.extraChars)",
                "\(s.missedChars)",
                "\(s.durationSeconds)"
            ].joined(separator: ",")
            lines.append(row)
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
