import SwiftUI
import UIKit

struct ResultsView: View {
    @EnvironmentObject private var store: AppStore
    let session: TestSession
    let onNextTest: () -> Void
    let onRepeatSameWords: () -> Void

    @State private var selectedPoint: TestSecondPoint?

    var body: some View {
        let theme = AppTheme(oledBlack: store.settings.oledBlack)

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(session.headerSummary)
                    .font(Theme.mono(12))
                    .foregroundStyle(theme.textMuted)
                Spacer()
                if let pt = selectedPoint {
                    Text("\(pt.second)s · \(pt.wpm) wpm · \(pt.rawWpm) raw")
                        .font(Theme.mono(11, medium: true))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                        .transition(.opacity)
                }
            }
            .padding(.top, 12)

            Spacer(minLength: 10)

            WPMChartView(
                timeline: session.timeline,
                theme: theme,
                selectedPoint: $selectedPoint
            )
            .padding(14)
            .obsidianCard(theme, cornerRadius: 18)

            Spacer(minLength: session.isTrainingSession ? 10 : 16)

            fourMetricsRow(theme: theme)

            if session.isTrainingSession {
                Spacer(minLength: 10)
                trainingBanner(theme: theme)
            }

            Spacer(minLength: session.isTrainingSession ? 10 : 16)

            inputHistoryCard(theme: theme)

            Spacer(minLength: session.isTrainingSession ? 10 : 16)

            actionRow(theme: theme)
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AmbientCanvasBackground(oledBlack: store.settings.oledBlack))
    }

    private func fourMetricsRow(theme: AppTheme) -> some View {
        HStack(spacing: 10) {
            metricColumn(label: "wpm", value: "\(session.wpm)", isPrimary: true, theme: theme)
            metricColumn(label: "acc", value: "\(session.accuracy)%", isPrimary: false, theme: theme)
            metricColumn(label: "raw", value: "\(session.rawWpm)", isPrimary: false, theme: theme)
            metricColumn(label: "time", value: "\(session.durationSeconds)s", isPrimary: false, theme: theme)
        }
        .frame(maxWidth: .infinity)
    }

    private func trainingBanner(theme: AppTheme) -> some View {
        let state = store.trainingState(for: session.language)
        let lvl = session.trainingLevel ?? state.level

        return HStack(spacing: 8) {
            if let pct = session.trainingCompletion {
                let keys = session.trainingFocusKeys ?? []
                Text(session.trainingLeveledUp == true ? "level up · lvl \(lvl)" : "training · lvl \(lvl)")
                    .font(Theme.mono(12, medium: true))
                    .foregroundStyle(theme.textPure)
                Text("\(pct)/100%")
                    .font(Theme.mono(11.5, medium: true))
                    .foregroundStyle(theme.textMuted)
                    .monospacedDigit()
                Spacer()
                Text(keys.isEmpty ? (pct == 100 ? "calibrated" : "ready") : "focus \(keys.joined(separator: " "))")
                    .font(Theme.mono(11.5, medium: true))
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
            } else {
                let step = min(state.completedDrills, LanguageTrainingState.calibrationDrillsRequired)
                Text("calibrating · \(step)/\(LanguageTrainingState.calibrationDrillsRequired)")
                    .font(Theme.mono(12, medium: true))
                    .foregroundStyle(theme.textPure)
                    .monospacedDigit()
                Spacer()
                Text("collecting keystrokes")
                    .font(Theme.mono(11.5))
                    .foregroundStyle(theme.textDim)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .obsidianCard(theme, cornerRadius: 14)
    }

    private func metricColumn(label: String, value: String, isPrimary: Bool, theme: AppTheme) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(Theme.mono(13))
                .foregroundStyle(theme.textMuted)
                .lineLimit(1)

            Text(value)
                .font(Theme.mono(28, medium: true))
                .foregroundStyle(isPrimary ? theme.textPure : theme.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }

    private func inputHistoryCard(theme: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("input history")
                    .font(Theme.mono(12))
                    .foregroundStyle(theme.textMuted)
                Spacer()
                let errCount = session.errorWordCount
                Text(errCount == 1 ? "1 error" : "\(errCount) errors")
                    .font(Theme.mono(12, medium: true))
                    .foregroundStyle(errCount > 0 ? theme.errorBright : theme.textMuted)
            }

            Text(historyAttributedString(theme: theme))
                .font(Theme.mono(14))
                .lineSpacing(5)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .obsidianCard(theme, cornerRadius: 16)
    }

    private func historyAttributedString(theme: AppTheme) -> AttributedString {
        var out = AttributedString()
        let slice = session.wordResults.prefix(24)
        for (idx, item) in slice.enumerated() {
            var token = AttributedString(item.typed)
            token.foregroundColor = item.isCorrect ? theme.textPrimary : theme.errorBright
            out.append(token)
            if idx + 1 < slice.count {
                var space = AttributedString(" ")
                space.foregroundColor = theme.textPrimary
                out.append(space)
            }
        }
        return out
    }

    private func actionRow(theme: AppTheme) -> some View {
        HStack(spacing: 12) {
            Button(action: {
                FeedbackManager.lightImpact()
                onNextTest()
            }) {
                Text("next test")
                    .font(Theme.mono(14, medium: true))
                    .foregroundStyle(Color(hex: 0x111111))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Capsule().fill(theme.textPrimary))
            }
            .buttonStyle(PressScaleButtonStyle())

            Button(action: {
                FeedbackManager.lightImpact()
                onRepeatSameWords()
            }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(theme.textPrimary)
                    .frame(width: 48, height: 48)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .adaptiveGlassCircle(interactive: true)
            .accessibilityLabel("repeat same words")
        }
    }
}

// MARK: - Two-Line Vector WPM Chart

private struct WPMChartView: View {
    let timeline: [TestSecondPoint]
    let theme: AppTheme
    @Binding var selectedPoint: TestSecondPoint?

    @State private var revealProgress: CGFloat = 0.001

    var body: some View {
        let points = normalizedPoints
        let maxY = computeMaxY(points)
        let yTicks = [maxY, (maxY * 2) / 3, maxY / 3, 0]

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(theme.textPrimary)
                        .frame(width: 12, height: 2)
                    Text("wpm")
                        .font(Theme.mono(11))
                        .foregroundStyle(theme.textPrimary)
                }

                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color(hex: 0x828282))
                        .frame(width: 12, height: 2)
                    Text("raw")
                        .font(Theme.mono(11))
                        .foregroundStyle(theme.textMuted)
                }

                HStack(spacing: 6) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(theme.errorBright)
                    Text("errors")
                        .font(Theme.mono(11))
                        .foregroundStyle(theme.textMuted)
                }

                Spacer()
            }
            .padding(.leading, 34)

            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .trailing) {
                    ForEach(0..<yTicks.count, id: \.self) { i in
                        Text("\(yTicks[i])")
                            .font(Theme.mono(11))
                            .foregroundStyle(theme.textMuted)
                            .monospacedDigit()
                        if i < yTicks.count - 1 { Spacer() }
                    }
                }
                .frame(width: 26, height: 152)

                VStack(spacing: 6) {
                    GeometryReader { chartGeo in
                        Canvas { context, size in
                            let padTop: CGFloat = 4
                            let padBottom: CGFloat = 4
                            let padH: CGFloat = 6
                            let plotW = max(1, size.width - padH * 2)
                            let plotH = max(1, size.height - padTop - padBottom)

                            for i in 0..<4 {
                                let y = padTop + plotH * (CGFloat(i) / 3.0)
                                var p = Path()
                                p.move(to: CGPoint(x: 0, y: y))
                                p.addLine(to: CGPoint(x: size.width, y: y))
                                context.stroke(p, with: .color(theme.chartGridH), lineWidth: 1)
                            }

                            let tickCols = xAxisLabels(from: points)
                            for t in tickCols {
                                let ratio = points.count > 1 ? CGFloat(t.index) / CGFloat(points.count - 1) : 0.5
                                let x = padH + plotW * ratio
                                var p = Path()
                                p.move(to: CGPoint(x: x, y: padTop))
                                p.addLine(to: CGPoint(x: x, y: padTop + plotH))
                                context.stroke(p, with: .color(theme.chartGridV), lineWidth: 1)
                            }

                            func pointCoord(index: Int, value: Int) -> CGPoint {
                                let rx = points.count > 1 ? CGFloat(index) / CGFloat(points.count - 1) : 0.5
                                let ry = 1.0 - min(1.0, max(0.0, CGFloat(value) / CGFloat(max(1, maxY))))
                                return CGPoint(x: padH + plotW * rx, y: padTop + plotH * ry)
                            }

                            if let sel = selectedPoint,
                               let selIndex = points.firstIndex(where: { $0.id == sel.id }) {
                                let c = pointCoord(index: selIndex, value: sel.wpm)
                                var guide = Path()
                                guide.move(to: CGPoint(x: c.x, y: padTop))
                                guide.addLine(to: CGPoint(x: c.x, y: padTop + plotH))
                                context.stroke(guide, with: .color(Color.white.opacity(0.28)), lineWidth: 1)
                            }

                            if points.count >= 2 {
                                var rawPath = Path()
                                for (i, pt) in points.enumerated() {
                                    let c = pointCoord(index: i, value: pt.rawWpm)
                                    if i == 0 { rawPath.move(to: c) } else { rawPath.addLine(to: c) }
                                }
                                context.stroke(rawPath, with: .color(Color(hex: 0x828282)), lineWidth: 1.6)
                            }

                            if points.count >= 2 {
                                var wpmPath = Path()
                                for (i, pt) in points.enumerated() {
                                    let c = pointCoord(index: i, value: pt.wpm)
                                    if i == 0 { wpmPath.move(to: c) } else { wpmPath.addLine(to: c) }
                                }
                                context.stroke(wpmPath, with: .color(theme.textPrimary), lineWidth: 2.2)
                            }

                            for (i, pt) in points.enumerated() {
                                let c = pointCoord(index: i, value: pt.wpm)
                                let isSelected = selectedPoint?.id == pt.id
                                if pt.errors > 0 {
                                    let r: CGFloat = isSelected ? 5 : 4
                                    var xPath = Path()
                                    xPath.move(to: CGPoint(x: c.x - r, y: c.y - r))
                                    xPath.addLine(to: CGPoint(x: c.x + r, y: c.y + r))
                                    xPath.move(to: CGPoint(x: c.x + r, y: c.y - r))
                                    xPath.addLine(to: CGPoint(x: c.x - r, y: c.y + r))
                                    context.stroke(
                                        xPath,
                                        with: .color(theme.errorBright),
                                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                                    )
                                } else {
                                    let radius: CGFloat = isSelected ? 4.5 : 3.0
                                    let dotRect = CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)
                                    context.fill(Path(ellipseIn: dotRect), with: .color(theme.textPrimary))
                                }
                            }
                        }
                        .mask(alignment: .leading) {
                            Rectangle()
                                .scaleEffect(x: max(0.001, revealProgress), y: 1, anchor: .leading)
                        }
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    guard !points.isEmpty else { return }
                                    let padH: CGFloat = 6
                                    let plotW = max(1, chartGeo.size.width - padH * 2)
                                    let ratio = min(1.0, max(0.0, (value.location.x - padH) / plotW))
                                    let idx = min(points.count - 1, max(0, Int(round(ratio * CGFloat(max(1, points.count - 1))))))
                                    let pt = points[idx]
                                    if selectedPoint?.id != pt.id {
                                        FeedbackManager.selectionTick()
                                        selectedPoint = pt
                                    }
                                }
                                .onEnded { _ in
                                    selectedPoint = nil
                                }
                        )
                    }
                    .frame(height: 152)

                    let labels = xAxisLabels(from: points)
                    HStack {
                        ForEach(0..<labels.count, id: \.self) { i in
                            Text(labels[i].title)
                                .font(Theme.mono(11))
                                .foregroundStyle(theme.textMuted)
                                .monospacedDigit()
                            if i + 1 < labels.count { Spacer() }
                        }
                    }
                }
            }
        }
        .task(id: timeline.count) {
            revealProgress = 0.001
            withAnimation(.easeOut(duration: 0.45)) {
                revealProgress = 1.0
            }
        }
    }

    private var normalizedPoints: [TestSecondPoint] {
        if timeline.isEmpty {
            return [
                TestSecondPoint(second: 0, wpm: 0, rawWpm: 0, errors: 0),
                TestSecondPoint(second: 1, wpm: 0, rawWpm: 0, errors: 0)
            ]
        }
        if timeline.count == 1, let only = timeline.first {
            return [
                TestSecondPoint(second: 0, wpm: only.wpm, rawWpm: only.rawWpm, errors: 0),
                only
            ]
        }
        return timeline
    }

    private func computeMaxY(_ points: [TestSecondPoint]) -> Int {
        let peak = max(points.map(\.wpm).max() ?? 0, points.map(\.rawWpm).max() ?? 0)
        return max(90, Int(ceil(Double(peak + 15) / 30.0)) * 30)
    }

    private func xAxisLabels(from points: [TestSecondPoint]) -> [(index: Int, title: String)] {
        guard points.count > 1 else {
            return [(0, "\(points.first?.second ?? 1)s")]
        }
        if points.count <= 5 {
            return points.enumerated().map { ($0.offset, "\($0.element.second)s") }
        }
        var out: [(Int, String)] = []
        for i in 0..<5 {
            let idx = Int(round(Double(i) / 4.0 * Double(points.count - 1)))
            out.append((idx, "\(points[idx].second)s"))
        }
        return out
    }
}
