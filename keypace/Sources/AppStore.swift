import Foundation
import SwiftUI

struct HeatmapCell: Identifiable {
    let id: Date
    let date: Date
    let count: Int
    let level: Int
}

struct HeatmapMonthLabel: Identifiable {
    let id: Int
    let weekIndex: Int
    let title: String
}

@MainActor
final class AppStore: ObservableObject {
    @Published var settings: AppSettings {
        didSet { saveSettings() }
    }
    @Published private(set) var sessions: [TestSession] = []
    @Published private(set) var trainingProfiles: [String: LanguageTrainingState] = [:]
    @Published var celebrationLanguage: TypingLanguage? = nil

    private var sessionsVersion: Int = 0
    private struct HeatmapCacheKey: Equatable {
        let weeks: Int
        let day: Date
        let version: Int
    }
    private var cachedHeatmapKey: HeatmapCacheKey?
    private var cachedHeatmapResult: (columns: [[HeatmapCell]], months: [HeatmapMonthLabel])?

    private struct StatsSnapshot {
        let version: Int
        let regular: [TestSession]
        let training: [TestSession]
        let totalTests: Int
        let avgWpm: Int
        let totalTimeFormatted: String
        let personalBests: [String: TestSession]
    }
    private var cachedStats: StatsSnapshot?

    private static let heatmapMonthFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "MMM"
        return fmt
    }()

    private let settingsURL: URL
    private let sessionsURL: URL
    private let trainingURL: URL
    private let persistQueue = DispatchQueue(label: "app.keypace.persist", qos: .utility)

    init(directory: URL? = nil) {
        let docs = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.settingsURL = docs.appendingPathComponent("keypace-settings.json")
        self.sessionsURL = docs.appendingPathComponent("keypace-sessions.json")
        self.trainingURL = docs.appendingPathComponent("keypace-training.json")

        if let data = Self.readBoundedData(from: settingsURL),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }

        if let data = Self.readBoundedData(from: sessionsURL),
           let decoded = try? JSONDecoder().decode([TestSession].self, from: data) {
            self.sessions = decoded.sorted { $0.date > $1.date }
        }

        if let data = Self.readBoundedData(from: trainingURL),
           let decoded = try? JSONDecoder().decode([String: LanguageTrainingState].self, from: data) {
            self.trainingProfiles = decoded
        }
    }

    private static func readBoundedData(from url: URL, maxBytes: Int = 16 * 1024 * 1024) -> Data? {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true,
              let size = values.fileSize,
              size >= 0 && size <= maxBytes else {
            return nil
        }
        return try? Data(contentsOf: url, options: .mappedIfSafe)
    }

    func recordSession(_ session: TestSession) {
        sessions.insert(session, at: 0)
        sessionsVersion &+= 1
        saveSessions()
    }

    func resetAllStats() {
        sessions.removeAll()
        sessionsVersion &+= 1
        try? FileManager.default.removeItem(at: sessionsURL)
    }

    // MARK: - Aggregates (regular tests only)

    private func currentStats() -> StatsSnapshot {
        if let c = cachedStats, c.version == sessionsVersion {
            return c
        }
        var regular: [TestSession] = []
        var training: [TestSession] = []
        var wpmSum = 0
        var durationSum = 0
        var pbs: [String: TestSession] = [:]

        for s in sessions {
            if s.isTrainingSession {
                training.append(s)
            } else {
                regular.append(s)
                wpmSum &+= s.wpm
                durationSum &+= s.durationSeconds
                let key = "\(s.modeKind.rawValue)-\(s.modeValue)"
                if let existing = pbs[key] {
                    if s.wpm > existing.wpm || (s.wpm == existing.wpm && s.accuracy > existing.accuracy) {
                        pbs[key] = s
                    }
                } else {
                    pbs[key] = s
                }
            }
        }

        let avg = regular.isEmpty ? 0 : Int(round(Double(wpmSum) / Double(regular.count)))
        let h = durationSum / 3600
        let m = (durationSum % 3600) / 60
        let sec = durationSum % 60
        let timeStr = String(format: "%02d:%02d:%02d", h, m, sec)

        let snap = StatsSnapshot(
            version: sessionsVersion,
            regular: regular,
            training: training,
            totalTests: regular.count,
            avgWpm: avg,
            totalTimeFormatted: timeStr,
            personalBests: pbs
        )
        cachedStats = snap
        return snap
    }

    var regularSessions: [TestSession] {
        currentStats().regular
    }

    var trainingSessions: [TestSession] {
        currentStats().training
    }

    var totalTests: Int { currentStats().totalTests }

    var avgWpm: Int { currentStats().avgWpm }

    var totalTimeTypingFormatted: String { currentStats().totalTimeFormatted }

    func personalBest(modeKind: ModeKind, value: Int) -> TestSession? {
        currentStats().personalBests["\(modeKind.rawValue)-\(value)"]
    }

    func filteredSessions(for period: StatsPeriod, filter: HistoryFilter = .tests) -> [TestSession] {
        let source = filter == .training ? trainingSessions : regularSessions
        let now = Date()
        let cal = Calendar.current
        switch period {
        case .day:
            return source.filter { cal.isDateInToday($0.date) }
        case .week:
            guard let cutoff = cal.date(byAdding: .day, value: -7, to: now) else { return source }
            return source.filter { $0.date >= cutoff }
        case .month:
            guard let cutoff = cal.date(byAdding: .month, value: -1, to: now) else { return source }
            return source.filter { $0.date >= cutoff }
        case .allTime:
            return source
        }
    }

    func heatmapData(weeksCount: Int = 20) -> (columns: [[HeatmapCell]], months: [HeatmapMonthLabel]) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let cacheKey = HeatmapCacheKey(weeks: weeksCount, day: today, version: sessionsVersion)
        if cachedHeatmapKey == cacheKey, let cached = cachedHeatmapResult {
            return cached
        }

        let weekday = cal.component(.weekday, from: today) // 1=Sun .. 7=Sat
        let offsetToMonday = (weekday + 5) % 7
        let currentMonday = cal.date(byAdding: .day, value: -offsetToMonday, to: today) ?? today
        let startMonday = cal.date(byAdding: .weekOfYear, value: -(weeksCount - 1), to: currentMonday) ?? currentMonday

        var countsByDay: [Date: Int] = [:]
        for s in regularSessions {
            let day = cal.startOfDay(for: s.date)
            countsByDay[day, default: 0] += 1
        }
        let maxCount = max(1, countsByDay.values.max() ?? 1)

        var columns: [[HeatmapCell]] = []
        var months: [HeatmapMonthLabel] = []
        var seenMonths: Set<String> = []

        let monthFmt = Self.heatmapMonthFormatter

        for w in 0..<weeksCount {
            var weekCells: [HeatmapCell] = []
            for d in 0..<7 {
                let day = cal.date(byAdding: .day, value: w * 7 + d, to: startMonday) ?? today
                let count = day > today ? 0 : (countsByDay[day] ?? 0)
                let level: Int
                if count == 0 {
                    level = 0
                } else {
                    let ratio = Double(count) / Double(maxCount)
                    if ratio <= 0.25 { level = 1 }
                    else if ratio <= 0.50 { level = 2 }
                    else if ratio <= 0.75 { level = 3 }
                    else { level = 4 }
                }
                weekCells.append(HeatmapCell(id: day, date: day, count: count, level: level))
            }
            columns.append(weekCells)

            if let firstDay = weekCells.first?.date {
                let label = monthFmt.string(from: firstDay).lowercased()
                let key = "\(cal.component(.year, from: firstDay))-\(cal.component(.month, from: firstDay))"
                if !seenMonths.contains(key) {
                    seenMonths.insert(key)
                    if let prev = months.last, w - prev.weekIndex < 3 {
                        if prev.weekIndex == 0 {
                            months[months.count - 1] = HeatmapMonthLabel(id: w, weekIndex: w, title: label)
                        }
                    } else {
                        months.append(HeatmapMonthLabel(id: w, weekIndex: w, title: label))
                    }
                }
            }
        }

        let result = (columns, months)
        cachedHeatmapKey = cacheKey
        cachedHeatmapResult = result
        return result
    }

    // MARK: - Training Progression

    func trainingState(for language: TypingLanguage) -> LanguageTrainingState {
        trainingProfiles[language.rawValue] ?? LanguageTrainingState()
    }

    func applySmartTrainingModeIfNeeded(lastAccuracy: Int? = nil) {
        guard settings.isTrainingAutoModeActive else { return }
        let state = trainingState(for: settings.language)
        let targetKind: ModeKind
        let targetValue: Int

        if !state.isCalibrated {
            // Unhurried baseline sampling across the alphabet
            targetKind = .words
            targetValue = 25
        } else if let acc = lastAccuracy, acc < 88 {
            // Short focused recovery drill after a rough run
            targetKind = .words
            targetValue = 10
        } else if state.level <= 2 || (lastAccuracy ?? 92) < 92 {
            // Precision drill without clock pressure
            targetKind = .words
            targetValue = 25
        } else if state.level <= 4 || state.completionPercent(for: settings.language) < 65 {
            // Alternate rhythm between words and timed flow
            if state.completedDrills % 2 == 0 {
                targetKind = .words
                targetValue = 25
            } else {
                targetKind = .time
                targetValue = 30
            }
        } else {
            // Speed & endurance rotation
            switch state.completedDrills % 3 {
            case 0:
                targetKind = .time
                targetValue = 30
            case 1:
                targetKind = .words
                targetValue = 50
            default:
                targetKind = .time
                targetValue = 60
            }
        }

        if settings.modeKind != targetKind {
            settings.modeKind = targetKind
        }
        if settings.activeModeValue != targetValue {
            settings.activeModeValue = targetValue
        }
    }

    func generateWords(for settings: AppSettings, count: Int) -> [String] {
        if settings.isTrainingActive {
            return WordBank.generateTrainingWords(
                for: settings.language,
                count: count,
                state: trainingState(for: settings.language)
            )
        }
        return WordBank.generateWords(for: settings.language, count: count)
    }

    func applyTrainingDrill(
        language: TypingLanguage,
        charHits: [Character: Int],
        charErrors: [Character: Int],
        accuracy: Int,
        totalKeystrokes: Int
    ) -> TrainingEvaluation {
        var state = trainingState(for: language)
        let wasCompleted = (state.masteryCompleted == true) || (state.isCalibrated && state.completionPercent(for: language) >= 100)
        state.completedDrills += 1

        for ch in Set(charHits.keys).union(charErrors.keys) where ch.isLetter {
            let key = String(ch).lowercased()
            let hits = charHits[ch] ?? 0
            let errs = charErrors[ch] ?? 0
            var stat = state.keyStats[key] ?? KeyMistakeStat()
            stat.hits += hits
            stat.errors += errs
            if hits > 0 {
                stat.weight = max(0.0, stat.weight * pow(0.955, Double(min(hits, 20))) - Double(hits) * 0.06)
            }
            if errs > 0 {
                stat.weight = min(20.0, stat.weight + Double(errs) * 1.75)
            }
            state.keyStats[key] = stat
        }

        let target = state.targetAccuracy
        let xpGain: Int
        if totalKeystrokes < 20 {
            xpGain = 0
        } else if accuracy >= max(98, target + 3) {
            xpGain = 50
        } else if accuracy >= target {
            xpGain = 35
        } else if accuracy >= target - 5 {
            xpGain = 15
        } else {
            xpGain = 0
        }

        state.xp += xpGain
        var leveledUp = false
        if state.xp >= 100 {
            state.level += 1
            state.xp = min(99, state.xp - 100)
            leveledUp = true
            for k in state.keyStats.keys {
                state.keyStats[k]?.weight *= 0.85
            }
        }

        let calibrated = state.isCalibrated
        let rawPct = calibrated ? state.completionPercent(for: language) : 0
        var justMastered = false
        if calibrated && !wasCompleted && rawPct >= 100 {
            state.masteryCompleted = true
            justMastered = true
        }

        trainingProfiles[language.rawValue] = state
        saveTrainingProfiles()

        if justMastered {
            celebrationLanguage = language
        }

        return TrainingEvaluation(
            levelAfter: state.level,
            leveledUp: leveledUp,
            xpGain: xpGain,
            xpAfter: state.xp,
            focusKeys: calibrated ? state.focusKeys : [],
            completionPercent: calibrated ? state.completionPercent(for: language) : nil,
            justReachedFullMastery: justMastered,
            isCalibrated: calibrated,
            completedDrills: state.completedDrills
        )
    }

    func resetTrainingProgress(for language: TypingLanguage) {
        trainingProfiles.removeValue(forKey: language.rawValue)
        saveTrainingProfiles()
    }

    // MARK: - Persistence

    private func saveSettings() {
        let snapshot = settings
        let url = settingsURL
        persistQueue.async {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: url, options: [.atomic, .completeFileProtection])
            }
        }
    }

    private func saveSessions() {
        let snapshot = sessions
        let url = sessionsURL
        persistQueue.async {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: url, options: [.atomic, .completeFileProtection])
            }
        }
    }

    private func saveTrainingProfiles() {
        let snapshot = trainingProfiles
        let url = trainingURL
        persistQueue.async {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: url, options: [.atomic, .completeFileProtection])
            }
        }
    }
}
