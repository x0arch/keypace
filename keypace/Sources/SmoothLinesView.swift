import QuartzCore
import SwiftUI
import UIKit

struct SmoothLinesView: UIViewRepresentable {
    let engine: TypingEngine
    let fontSize: CGFloat
    let caretStyle: CaretStyle
    let smoothCaret: Bool
    let oledBlack: Bool
    let springDuration: Double
    let springBounce: Double

    func makeUIView(context: Context) -> SmoothLinesUIView {
        let view = SmoothLinesUIView()
        view.configure(
            fontSize: fontSize,
            caretStyle: caretStyle,
            smoothCaret: smoothCaret,
            oledBlack: oledBlack,
            springDuration: springDuration,
            springBounce: springBounce
        )
        engine.boundTapeReceiver = view
        engine.onTapeChanged = { [weak view] snapshot, snapImmediately in
            view?.apply(snapshot: snapshot, snapImmediately: snapImmediately)
        }
        view.apply(snapshot: engine.makeSnapshot(), snapImmediately: true)
        return view
    }

    func updateUIView(_ uiView: SmoothLinesUIView, context: Context) {
        uiView.configure(
            fontSize: fontSize,
            caretStyle: caretStyle,
            smoothCaret: smoothCaret,
            oledBlack: oledBlack,
            springDuration: springDuration,
            springBounce: springBounce
        )
        if engine.boundTapeReceiver !== uiView {
            engine.boundTapeReceiver = uiView
            engine.onTapeChanged = { [weak uiView] snapshot, snapImmediately in
                uiView?.apply(snapshot: snapshot, snapImmediately: snapImmediately)
            }
            uiView.apply(snapshot: engine.makeSnapshot(), snapImmediately: true)
        }
    }
}

final class SmoothLinesUIView: UIView {
    static func effectiveFontSize(from settingSize: CGFloat) -> CGFloat {
        switch Int(round(settingSize)) {
        case ...24: return 20
        case 25...29: return 22
        default: return 25
        }
    }

    static func preferredHeight(for settingSize: CGFloat) -> CGFloat {
        let eff = effectiveFontSize(from: settingSize)
        let font = Theme.monoUIFont(eff)
        let rowH = ceil(font.lineHeight) + 10
        return rowH * 3 + 4
    }

    private let clipView = UIView()
    private let contentView = UIView()
    private let caretView = UIView()

    private var wordLabels: [UILabel] = []
    private var errorUnderlines: [UIView] = []
    private var wordLines: [Int] = []
    private var wordOriginsX: [CGFloat] = []

    private var snapshot = TapeSnapshot(
        words: [],
        typedWords: [],
        currentWordIndex: 0,
        currentInput: "",
        cursorCharCount: 0,
        resetToken: -1,
        isIdleAtStart: true
    )
    private var lastResetToken: Int = -1
    private var lastWordIndex: Int = 0
    private var lastBoundsSize: CGSize = .zero

    private var rawFontSize: CGFloat = 28
    private var effFontSize: CGFloat = 22
    private var font: UIFont = Theme.monoUIFont(22)
    private var charW: CGFloat = Theme.charAdvance(fontSize: 22)
    private var rowH: CGFloat = ceil(Theme.monoUIFont(22).lineHeight) + 10
    private var caretStyle: CaretStyle = .line
    private var smoothCaret: Bool = true
    private var oledBlack: Bool = false
    private var springDuration: Double = 0.13
    private var springBounce: Double = 0.0

    private var appliedScrollY: CGFloat = 0
    private var targetScrollY: CGFloat = 0
    private var targetCaretFrame: CGRect = .zero
    private var appliedCaretCenter: CGPoint = .zero
    private var hasInitialCaret: Bool = false
    private var animSeq: UInt32 = 0

    private let colorPrimary = UIColor(red: 238/255, green: 238/255, blue: 238/255, alpha: 1)
    private let colorUpcoming = UIColor(red: 74/255, green: 74/255, blue: 74/255, alpha: 1)
    private let colorMissed = UIColor(red: 56/255, green: 56/255, blue: 58/255, alpha: 1)
    private let colorError = UIColor(red: 218/255, green: 51/255, blue: 51/255, alpha: 1)
    private let colorErrorExtra = UIColor(red: 168/255, green: 48/255, blue: 48/255, alpha: 1)

    private var attrsUpcoming: [NSAttributedString.Key: Any] = [:]
    private var attrsMissed: [NSAttributedString.Key: Any] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false

        clipView.clipsToBounds = true
        clipView.backgroundColor = .clear
        addSubview(clipView)

        contentView.clipsToBounds = false
        contentView.backgroundColor = .clear
        clipView.addSubview(contentView)

        caretView.layer.zPosition = 10
        caretView.layer.shadowColor = UIColor.white.cgColor
        caretView.layer.shadowOffset = .zero
        caretView.layer.shadowRadius = 4
        caretView.layer.shadowOpacity = 0.28
        contentView.addSubview(caretView)
        rebuildCachedAttributes()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        clipView.frame = bounds

        guard bounds.size != lastBoundsSize else { return }
        lastBoundsSize = bounds.size

        caretView.layer.removeAllAnimations()
        contentView.layer.removeAllAnimations()
        UIView.performWithoutAnimation {
            contentView.transform = .identity
            contentView.frame = CGRect(x: 0, y: 0, width: max(1, bounds.width), height: max(1, bounds.height))
            layoutLinesAndFrames()
            recomputeTargets()
            applyCaretAndScrollImmediate()
        }
    }

    func configure(
        fontSize: CGFloat,
        caretStyle: CaretStyle,
        smoothCaret: Bool,
        oledBlack: Bool,
        springDuration: Double,
        springBounce: Double
    ) {
        let nextEff = Self.effectiveFontSize(from: fontSize)
        let fontChanged = self.rawFontSize != fontSize || self.effFontSize != nextEff
        let caretChanged = self.caretStyle != caretStyle

        self.rawFontSize = fontSize
        self.effFontSize = nextEff
        self.caretStyle = caretStyle
        self.smoothCaret = smoothCaret
        self.oledBlack = oledBlack
        self.springDuration = springDuration
        self.springBounce = springBounce

        if fontChanged {
            self.font = Theme.monoUIFont(nextEff)
            self.charW = Theme.charAdvance(fontSize: nextEff)
            self.rowH = ceil(font.lineHeight) + 10
            rebuildCachedAttributes()
            caretView.layer.removeAllAnimations()
            contentView.layer.removeAllAnimations()
            UIView.performWithoutAnimation {
                updateCaretAppearance()
                for i in 0..<wordLabels.count {
                    updateWordLabel(at: i)
                }
                layoutLinesAndFrames()
                recomputeTargets()
                applyCaretAndScrollImmediate()
            }
        } else if caretChanged {
            caretView.layer.removeAllAnimations()
            UIView.performWithoutAnimation {
                updateCaretAppearance()
                recomputeTargets()
                applyCaretAndScrollImmediate()
            }
        }
    }

    func apply(snapshot: TapeSnapshot, snapImmediately: Bool) {
        let prevWordIndex = lastWordIndex
        let isReset = snapshot.resetToken != lastResetToken
        self.snapshot = snapshot
        self.lastResetToken = snapshot.resetToken
        self.lastWordIndex = snapshot.currentWordIndex

        let targetCount = min(snapshot.words.count, snapshot.currentWordIndex + 45)
        UIView.performWithoutAnimation {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if isReset {
                wordLabels.forEach { $0.removeFromSuperview() }
                wordLabels.removeAll(keepingCapacity: true)
                errorUnderlines.forEach { $0.removeFromSuperview() }
                errorUnderlines.removeAll(keepingCapacity: true)

                ensureWordLabels(upTo: targetCount)
                for i in 0..<wordLabels.count {
                    updateWordLabel(at: i)
                }
                layoutLinesAndFrames()
            } else if prevWordIndex == snapshot.currentWordIndex,
                      snapshot.currentWordIndex >= 0,
                      snapshot.currentWordIndex < wordLabels.count,
                      wordLabels.count >= targetCount {
                let oldSpan = wordLabels[snapshot.currentWordIndex].tag
                updateWordLabel(at: snapshot.currentWordIndex)
                if wordLabels[snapshot.currentWordIndex].tag != oldSpan {
                    layoutLinesAndFrames()
                }
            } else {
                ensureWordLabels(upTo: targetCount)
                var dirtyIndices = Set<Int>()
                for idx in [prevWordIndex - 1, prevWordIndex, snapshot.currentWordIndex - 1, snapshot.currentWordIndex, snapshot.currentWordIndex + 1] {
                    if idx >= 0 && idx < wordLabels.count {
                        dirtyIndices.insert(idx)
                    }
                }
                for idx in dirtyIndices.sorted() {
                    updateWordLabel(at: idx)
                }
                layoutLinesAndFrames()
            }
            CATransaction.commit()
        }

        recomputeTargets()
        updateIdleCaretPulse(isIdleAtStart: snapshot.isIdleAtStart)

        if !smoothCaret || snapImmediately || bounds.width <= 0 || isReset || !hasInitialCaret {
            caretView.layer.removeAllAnimations()
            contentView.layer.removeAllAnimations()
            UIView.performWithoutAnimation {
                applyCaretAndScrollImmediate()
            }
        } else {
            let caretCenter = CGPoint(x: targetCaretFrame.midX, y: targetCaretFrame.midY)
            let dx = appliedCaretCenter.x - caretCenter.x
            let dy = appliedCaretCenter.y - caretCenter.y
            appliedCaretCenter = caretCenter

            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if caretView.bounds.size != targetCaretFrame.size {
                caretView.bounds = CGRect(origin: .zero, size: targetCaretFrame.size)
                updateCaretShadowPath()
            }
            caretView.center = caretCenter

            if abs(dx) > 0.05 {
                let ax = makeFluidSpring(
                    keyPath: "position.x",
                    delta: dx,
                    perceptualDuration: springDuration,
                    bounce: springBounce
                )
                animSeq &+= 1
                caretView.layer.add(ax, forKey: "caretX.\(animSeq & 63)")
            }
            if abs(dy) > 0.05 {
                let ay = makeFluidSpring(
                    keyPath: "position.y",
                    delta: dy,
                    perceptualDuration: springDuration * 1.2,
                    bounce: springBounce
                )
                animSeq &+= 1
                caretView.layer.add(ay, forKey: "caretY.\(animSeq & 63)")
            }

            if abs(targetScrollY - appliedScrollY) > 0.05 {
                let scrollDelta = appliedScrollY - targetScrollY
                appliedScrollY = targetScrollY
                contentView.transform = CGAffineTransform(translationX: 0, y: targetScrollY)
                let sy = makeFluidSpring(
                    keyPath: "transform.translation.y",
                    delta: scrollDelta,
                    perceptualDuration: springDuration * 1.65,
                    bounce: springBounce
                )
                animSeq &+= 1
                contentView.layer.add(sy, forKey: "lineScroll.\(animSeq & 63)")
            }
            CATransaction.commit()
        }
    }

    private func rebuildCachedAttributes() {
        let base: [NSAttributedString.Key: Any] = [
            .font: font,
            .kern: 0,
            .ligature: 0
        ]
        attrsUpcoming = base; attrsUpcoming[.foregroundColor] = colorUpcoming
        attrsMissed = base; attrsMissed[.foregroundColor] = colorMissed
    }

    private func makeFluidSpring(
        keyPath: String,
        delta: CGFloat,
        perceptualDuration: CFTimeInterval,
        bounce: Double
    ) -> CASpringAnimation {
        let anim = CASpringAnimation(keyPath: keyPath)
        let clampedT = max(0.05, perceptualDuration)
        let clampedBounce = min(0.35, max(0.0, bounce))
        let omega = (2.0 * Double.pi) / clampedT
        anim.mass = 1.0
        anim.stiffness = omega * omega
        anim.damping = 2.0 * omega * (1.0 - clampedBounce)
        anim.initialVelocity = 0.0
        anim.isAdditive = true
        anim.fromValue = delta
        anim.toValue = 0.0
        anim.duration = anim.settlingDuration
        anim.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        anim.isRemovedOnCompletion = true
        return anim
    }

    private func updateIdleCaretPulse(isIdleAtStart: Bool) {
        if isIdleAtStart {
            if caretView.layer.animation(forKey: "idlePulse") == nil {
                let anim = CABasicAnimation(keyPath: "opacity")
                anim.fromValue = 1.0
                anim.toValue = 0.30
                anim.duration = 0.95
                anim.autoreverses = true
                anim.repeatCount = .infinity
                anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                caretView.layer.add(anim, forKey: "idlePulse")
            }
        } else {
            if caretView.layer.animation(forKey: "idlePulse") != nil {
                caretView.layer.removeAnimation(forKey: "idlePulse")
            }
            caretView.layer.opacity = 1.0
        }
    }

    private func ensureWordLabels(upTo targetCount: Int) {
        while wordLabels.count < targetCount {
            let lbl = UILabel()
            lbl.backgroundColor = .clear
            lbl.numberOfLines = 1
            lbl.lineBreakMode = .byClipping
            lbl.layer.drawsAsynchronously = true
            contentView.addSubview(lbl)
            wordLabels.append(lbl)

            let bar = UIView()
            bar.backgroundColor = colorError
            bar.layer.cornerRadius = 1
            bar.isHidden = true
            contentView.addSubview(bar)
            errorUnderlines.append(bar)
        }
    }

    private func displayedTextAndAttributes(for index: Int) -> (NSAttributedString, Int, Bool) {
        let target = snapshot.words[index]

        if index < snapshot.typedWords.count {
            let typed = snapshot.typedWords[index]
            let targetArr = Array(target)
            let typedArr = Array(typed)
            let hasError = typed != target
            let spanCount = max(targetArr.count, typedArr.count)

            let fullString: String
            if typedArr.count < targetArr.count {
                fullString = typed + String(targetArr[typedArr.count..<targetArr.count])
            } else {
                fullString = typed
            }

            let attr = NSMutableAttributedString(string: fullString, attributes: attrsMissed)
            applyTypedColorRuns(targetArr: targetArr, typedArr: typedArr, into: attr)
            return (attr, spanCount, hasError)
        } else if index == snapshot.currentWordIndex {
            let targetArr = Array(target)
            let typed = snapshot.currentInput
            let typedArr = Array(typed)

            let fullString: String
            if typedArr.count < targetArr.count {
                fullString = typed + String(targetArr[typedArr.count..<targetArr.count])
            } else {
                fullString = typed
            }

            let attr = NSMutableAttributedString(string: fullString, attributes: attrsUpcoming)
            applyTypedColorRuns(targetArr: targetArr, typedArr: typedArr, into: attr)
            return (attr, max(targetArr.count, typedArr.count), false)
        } else {
            return (NSAttributedString(string: target, attributes: attrsUpcoming), target.count, false)
        }
    }

    private func applyTypedColorRuns(targetArr: [Character], typedArr: [Character], into attr: NSMutableAttributedString) {
        guard !typedArr.isEmpty else { return }
        var utf16Offset = 0
        var runStart = 0
        var runLength = 0
        var runKind: Int = -1

        func flushRun() {
            guard runLength > 0 else { return }
            let color: UIColor
            switch runKind {
            case 0: color = colorPrimary
            case 1: color = colorError
            default: color = colorErrorExtra
            }
            attr.addAttribute(.foregroundColor, value: color, range: NSRange(location: runStart, length: runLength))
        }

        for j in 0..<typedArr.count {
            let len = typedArr[j].utf16.count
            let kind: Int
            if j < targetArr.count {
                kind = typedArr[j] == targetArr[j] ? 0 : 1
            } else {
                kind = 2
            }
            if kind == runKind {
                runLength += len
            } else {
                flushRun()
                runKind = kind
                runStart = utf16Offset
                runLength = len
            }
            utf16Offset += len
        }
        flushRun()
    }

    private func updateWordLabel(at index: Int) {
        guard index >= 0 && index < wordLabels.count && index < snapshot.words.count else { return }
        let (attr, count, hasError) = displayedTextAndAttributes(for: index)
        let lbl = wordLabels[index]
        lbl.attributedText = attr
        lbl.tag = count

        if index < errorUnderlines.count {
            errorUnderlines[index].isHidden = !hasError
        }
    }

    private func layoutLinesAndFrames() {
        let count = wordLabels.count
        wordLines = Array(repeating: 0, count: count)
        wordOriginsX = Array(repeating: 0, count: count)

        guard count > 0, bounds.width > 0 else { return }

        let availW = max(120, bounds.width - charW)
        var currentLine = 0
        var baseCursorX: CGFloat = 0

        for i in 0..<count {
            let targetCount = i < snapshot.words.count ? snapshot.words[i].count : wordLabels[i].tag
            let wordBaseW = CGFloat(targetCount) * charW
            if baseCursorX > 0 && baseCursorX + wordBaseW > availW {
                currentLine += 1
                baseCursorX = 0
            }
            wordLines[i] = currentLine
            baseCursorX += CGFloat(targetCount + 1) * charW
        }

        var lineX: CGFloat = 0
        var lastLine = -1
        for i in 0..<count {
            let line = wordLines[i]
            if line != lastLine {
                lineX = 0
                lastLine = line
            }
            let lbl = wordLabels[i]
            let spanCount = lbl.tag
            let textW = CGFloat(spanCount) * charW
            let y = CGFloat(line) * rowH

            wordOriginsX[i] = lineX
            lbl.frame = CGRect(x: lineX, y: y, width: textW + 4.0, height: rowH)

            if i < errorUnderlines.count {
                errorUnderlines[i].frame = CGRect(x: lineX, y: y + rowH - 4.0, width: textW, height: 2.0)
            }

            lineX += CGFloat(spanCount + 1) * charW
        }
    }

    private func recomputeTargets() {
        updateCaretAppearance()
        guard !wordLabels.isEmpty else {
            targetScrollY = 0
            targetCaretFrame = CGRect(x: 0, y: (rowH - (effFontSize + 8)) / 2.0, width: 2.5, height: effFontSize + 8)
            return
        }

        let idx = min(max(0, snapshot.currentWordIndex), wordLabels.count - 1)
        let activeLine = wordLines[idx]
        let totalLines = (wordLines.last ?? 0) + 1

        let topLine: Int
        if totalLines <= 3 {
            topLine = 0
        } else {
            topLine = min(max(0, activeLine - 1), max(0, totalLines - 3))
        }
        targetScrollY = -CGFloat(topLine) * rowH

        let cursorX = wordOriginsX[idx] + CGFloat(snapshot.currentInput.count) * charW
        let lineY = CGFloat(activeLine) * rowH

        switch caretStyle {
        case .line:
            let w: CGFloat = 2.5
            let h: CGFloat = effFontSize + 8
            targetCaretFrame = CGRect(
                x: cursorX - 1.75,
                y: lineY + (rowH - h) / 2.0,
                width: w,
                height: h
            )
        case .block:
            let w = max(11, charW)
            let h = effFontSize + 6
            targetCaretFrame = CGRect(
                x: cursorX,
                y: lineY + (rowH - h) / 2.0,
                width: w,
                height: h
            )
        case .under:
            let w = max(11, charW)
            let h: CGFloat = 2.5
            targetCaretFrame = CGRect(
                x: cursorX,
                y: lineY + rowH - 5.0,
                width: w,
                height: h
            )
        }
    }

    private func updateCaretAppearance() {
        switch caretStyle {
        case .line:
            caretView.layer.cornerRadius = 1.25
            caretView.backgroundColor = colorPrimary
            caretView.layer.borderWidth = 0
        case .block:
            caretView.layer.cornerRadius = 4
            caretView.backgroundColor = colorPrimary.withAlphaComponent(0.24)
            caretView.layer.borderWidth = 1
            caretView.layer.borderColor = colorPrimary.withAlphaComponent(0.65).cgColor
        case .under:
            caretView.layer.cornerRadius = 1.25
            caretView.backgroundColor = colorPrimary
            caretView.layer.borderWidth = 0
        }
    }

    private func updateCaretShadowPath() {
        caretView.layer.shadowPath = UIBezierPath(
            roundedRect: CGRect(origin: .zero, size: caretView.bounds.size),
            cornerRadius: caretView.layer.cornerRadius
        ).cgPath
    }

    private func applyCaretAndScrollImmediate() {
        let center = CGPoint(x: targetCaretFrame.midX, y: targetCaretFrame.midY)
        appliedScrollY = targetScrollY
        appliedCaretCenter = center
        hasInitialCaret = bounds.width > 0
        caretView.bounds = CGRect(origin: .zero, size: targetCaretFrame.size)
        caretView.center = center
        updateCaretShadowPath()
        contentView.transform = CGAffineTransform(translationX: 0, y: targetScrollY)
    }
}
