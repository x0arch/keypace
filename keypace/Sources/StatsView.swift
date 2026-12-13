import SwiftUI
import UIKit

struct StatsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var pbMode: PBMode = .words
    @State private var selectedPeriod: StatsPeriod = .allTime
    @State private var historyFilter: HistoryFilter = .tests

    var body: some View {
        let theme = AppTheme(oledBlack: store.settings.oledBlack)

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("stats")
                    .font(Theme.display(26))
                    .foregroundStyle(theme.textPrimary)
                    .padding(.top, 10)
                    .padding(.bottom, 4)

                totalsCard(theme: theme)

                personalBestsCard(theme: theme)

                heatmapCard(theme: theme)

                historyHeader(theme: theme)

                periodPills(theme: theme)

                historyRows(theme: theme)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .adaptiveSoftBottomScrollEdge()
        .background(AmbientCanvasBackground(oledBlack: store.settings.oledBlack))
    }

    private func totalsCard(theme: AppTheme) -> some View {
        HStack {
            totalStat(label: "tests", value: "\(store.totalTests)", theme: theme)
            Spacer()
            totalStat(label: "avg wpm", value: "\(store.avgWpm)", theme: theme)
            Spacer()
            totalStat(label: "time typing", value: store.totalTimeTypingFormatted, theme: theme)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .obsidianCard(theme, cornerRadius: 18)
    }

    private func totalStat(label: String, value: String, theme: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(Theme.mono(11))
                .foregroundStyle(theme.textMuted)
            Text(value)
                .font(Theme.mono(18, medium: true))
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
    }

    private func personalBestsCard(theme: AppTheme) -> some View {
        let modeKind: ModeKind = pbMode == .words ? .words : .time

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("personal bests")
                    .font(Theme.mono(12))
                    .foregroundStyle(theme.textMuted)

                Spacer()

                SegmentedPillPicker(
                    options: PBMode.allCases,
                    selection: $pbMode,
                    title: \.rawValue,
                    theme: theme
                )
            }

            HStack {
                ForEach(modeKind.options, id: \.self) { val in
                    let pb = store.personalBest(modeKind: modeKind, value: val)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(modeKind == .words ? "\(val)" : "\(val)s")
                            .font(Theme.mono(11))
                            .foregroundStyle(theme.textDim)
                        Text(pb.map { "\($0.wpm)" } ?? "-")
                            .font(Theme.mono(22, medium: true))
                            .foregroundStyle(theme.textPure)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(pb.map { "\($0.accuracy)%" } ?? "-")
                            .font(Theme.mono(11))
                            .foregroundStyle(theme.textMuted)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .obsidianCard(theme, cornerRadius: 18)
    }

    private func heatmapCard(theme: AppTheme) -> some View {
        let data = store.heatmapData(weeksCount: 20)
        let columns = data.columns
        let months = data.months

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("last 5 months")
                    .font(Theme.mono(12))
                    .foregroundStyle(theme.textMuted)
                Spacer()
                Text("\(store.totalTests) tests")
                    .font(Theme.mono(12))
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            GeometryReader { geo in
                let labelW: CGFloat = 14
                let hGap: CGFloat = 8
                let spacing: CGFloat = 3
                let gridW = max(1, geo.size.width - labelW - hGap)
                let colCount = max(1, columns.count)
                let cell = max(6, floor((gridW - spacing * CGFloat(colCount - 1)) / CGFloat(colCount)))
                let colStep = cell + spacing
                let gridH = cell * 7 + spacing * 6

                VStack(alignment: .leading, spacing: 8) {
                    ZStack(alignment: .leading) {
                        ForEach(months) { m in
                            Text(m.title)
                                .font(Theme.mono(10))
                                .foregroundStyle(theme.textDim)
                                .offset(x: labelW + hGap + CGFloat(m.weekIndex) * colStep)
                        }
                    }
                    .frame(height: 14)

                    HStack(alignment: .top, spacing: hGap) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("m").font(Theme.mono(9)).foregroundStyle(theme.textDim)
                            Spacer()
                            Text("w").font(Theme.mono(9)).foregroundStyle(theme.textDim)
                            Spacer()
                            Text("f").font(Theme.mono(9)).foregroundStyle(theme.textDim)
                            Spacer(minLength: cell + spacing)
                        }
                        .frame(width: labelW, height: gridH)

                        HStack(spacing: spacing) {
                            ForEach(0..<columns.count, id: \.self) { w in
                                VStack(spacing: spacing) {
                                    ForEach(0..<columns[w].count, id: \.self) { d in
                                        let level = columns[w][d].level
                                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                            .fill(heatmapColor(level: level, theme: theme))
                                            .frame(width: cell, height: cell)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .frame(height: 122)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .obsidianCard(theme, cornerRadius: 18)
    }

    private func heatmapColor(level: Int, theme: AppTheme) -> Color {
        switch level {
        case 1: return Color(hex: 0x3A3A3A)
        case 2: return Color(hex: 0x6E6E6E)
        case 3: return Color(hex: 0xB4B4B4)
        case 4: return theme.textPrimary
        default: return Color(hex: 0x222222)
        }
    }

    private func historyHeader(theme: AppTheme) -> some View {
        HStack {
            Text("history")
                .font(Theme.mono(12))
                .foregroundStyle(theme.textMuted)
            Spacer()
            SegmentedPillPicker(
                options: HistoryFilter.allCases,
                selection: $historyFilter,
                title: \.rawValue,
                theme: theme
            )
        }
        .padding(.top, 2)
    }

    private func periodPills(theme: AppTheme) -> some View {
        let periods = StatsPeriod.allCases
        let count = max(1, periods.count)
        let activeIndex = periods.firstIndex(of: selectedPeriod) ?? 0

        return ZStack(alignment: .leading) {
            PillTrackIndicator(
                selectedIndex: activeIndex,
                count: count,
                pillHeight: 36,
                fillColor: UIColor(theme.textPrimary)
            )
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
            .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(periods) { period in
                    let active = selectedPeriod == period
                    Button {
                        if selectedPeriod != period {
                            FeedbackManager.selectionTick()
                            selectedPeriod = period
                        }
                    } label: {
                        Text(period.rawValue)
                            .font(Theme.mono(12, medium: active))
                            .foregroundStyle(active ? Color(hex: 0x111111) : theme.textMuted)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 4)
        .frame(height: 44)
        .background(
            Capsule()
                .fill(theme.surfaceElevated)
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
    }

    @ViewBuilder
    private func historyRows(theme: AppTheme) -> some View {
        let rows = store.filteredSessions(for: selectedPeriod, filter: historyFilter)
        if rows.isEmpty {
            let emptyText = historyFilter == .training
                ? "enable training mode in settings to practice weak keys"
                : "complete a typing test to record local stats"
            Text(emptyText)
                .font(Theme.mono(12))
                .foregroundStyle(theme.textDim)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 24)
                .padding(.horizontal, 16)
                .obsidianCard(theme, cornerRadius: 16)
        } else {
            VStack(spacing: 8) {
                ForEach(rows.prefix(30)) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("\(item.wpm) wpm  ·  \(item.accuracy)%")
                                .font(Theme.mono(13, medium: true))
                                .foregroundStyle(theme.textPrimary)
                                .monospacedDigit()
                            Spacer()
                            if item.isTrainingSession {
                                Text("lvl \(item.trainingLevel ?? 1) · \(item.compactModeLabel) · \(relativeDay(item.date))")
                                    .font(Theme.mono(11))
                                    .foregroundStyle(theme.textMuted)
                            } else {
                                Text("\(item.compactModeLabel) · \(relativeDay(item.date))")
                                    .font(Theme.mono(11))
                                    .foregroundStyle(theme.textMuted)
                            }
                        }

                        if item.isTrainingSession {
                            let keys = item.trainingFocusKeys ?? []
                            let focus = keys.isEmpty
                                ? (item.trainingCompletion != nil ? "all letters" : "calibrating")
                                : "focus " + keys.joined(separator: " ")
                            Text("\(focus) · raw \(item.rawWpm) · \(item.charsTuple)")
                                .font(Theme.mono(11))
                                .foregroundStyle(theme.textDim)
                                .monospacedDigit()
                        } else {
                            Text("raw \(item.rawWpm) · cons \(item.consistency)% · \(item.charsTuple)")
                                .font(Theme.mono(11))
                                .foregroundStyle(theme.textDim)
                                .monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .obsidianCard(theme, cornerRadius: 16)
                }
            }
        }
    }

    private static let shortDateFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "dd MMM"
        return fmt
    }()

    private func relativeDay(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "today" }
        if cal.isDateInYesterday(date) { return "yesterday" }
        return Self.shortDateFormatter.string(from: date).lowercased()
    }
}
