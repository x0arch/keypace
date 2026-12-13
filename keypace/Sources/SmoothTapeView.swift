import QuartzCore
import SwiftUI
import UIKit

struct SmoothTapeView: UIViewRepresentable {
    let engine: TypingEngine
    let fontSize: CGFloat
    let caretStyle: CaretStyle
    let smoothCaret: Bool
    let oledBlack: Bool
    let springDuration: Double
    let springBounce: Double

    func makeUIView(context: Context) -> SmoothTapeUIView {
        let view = SmoothTapeUIView()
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

    func updateUIView(_ uiView: SmoothTapeUIView, context: Context) {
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

final class SmoothTapeUIView: UIView {
    private let clipView = UIView()
    private let contentView = UIView()
    private let caretView = UIView()
    private let leftFadeLayer = CAGradientLayer()
    private let rightFadeLayer = CAGradientLayer()

    private var wordLabels: [UILabel] = []
    private var errorUnderlines: [UIView] = []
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

    private var fontSize: CGFloat = 28
    private var font: UIFont = Theme.monoUIFont(28)
    private var charW: CGFloat = Theme.charAdvance(fontSize: 28)
    private var caretStyle: CaretStyle = .line
    private var smoothCaret: Bool = true
    private var oledBlack: Bool = false
    private var springDuration: Double = 0.16
    private var springBounce: Double = 0.0

    private var appliedTx: CGFloat = 0
    private var hasInitialPosition: Bool = false
    private var animSeq: UInt32 = 0

    private let colorPrimary = UIColor(red: 238/255, green: 238/255, blue: 238/255, alpha: 1)
    private let colorUpcoming = UIColor(red: 74/255, green: 74/255, blue: 74/255, alpha: 1)
    private let colorMissed = UIColor(red: 56/255, green: 56/255, blue: 58/255, alpha: 1)
    private let colorError = UIColor(red: 218/255, green: 51/255, blue: 51/255, alpha: 1)
    private let colorErrorExtra = UIColor(red: 168/255, green: 48/255, blue: 48/255, alpha: 1)

    private var attrsPrimary: [NSAttributedString.Key: Any] = [:]
    private var attrsUpcoming: [NSAttributedString.Key: Any] = [:]
    private var attrsMissed: [NSAttributedString.Key: Any] = [:]
    private var attrsError: [NSAttributedString.Key: Any] = [:]
    private var attrsErrorExtra: [NSAttributedString.Key: Any] = [:]

    private var edgeBgColor: UIColor {
        oledBlack ? .black : UIColor(red: 14/255, green: 14/255, blue: 15/255, alpha: 1.0)
    }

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

        leftFadeLayer.startPoint = CGPoint(x: 0, y: 0.5)
        leftFadeLayer.endPoint = CGPoint(x: 1, y: 0.5)
        leftFadeLayer.zPosition = 5
        clipView.layer.addSublayer(leftFadeLayer)

        rightFadeLayer.startPoint = CGPoint(x: 0, y: 0.5)
        rightFadeLayer.endPoint = CGPoint(x: 1, y: 0.5)
        rightFadeLayer.zPosition = 5
        clipView.layer.addSublayer(rightFadeLayer)
        updateEdgeGradientColors()
        rebuildCachedAttributes()

        caretView.layer.shadowColor = UIColor.white.cgColor
        caretView.layer.shadowOffset = .zero
        caretView.layer.shadowRadius = 4
        caretView.layer.shadowOpacity = 0.28
        addSubview(caretView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func updateEdgeGradientColors() {
        let bg = edgeBgColor
        let clear = bg.withAlphaComponent(0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        leftFadeLayer.colors = [bg.cgColor, clear.cgColor]
        rightFadeLayer.colors = [clear.cgColor, bg.cgColor]
        CATransaction.commit()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        clipView.frame = bounds
        let fadeW: CGFloat = min(44, bounds.width * 0.2)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        leftFadeLayer.frame = CGRect(x: 0, y: 0, width: fadeW, height: bounds.height)
        rightFadeLayer.frame = CGRect(x: max(0, bounds.width - fadeW), y: 0, width: fadeW, height: bounds.height)
        CATransaction.commit()

        guard bounds.size != lastBoundsSize else { return }
        lastBoundsSize = bounds.size

        contentView.layer.removeAllAnimations()
        UIView.performWithoutAnimation {
            contentView.transform = .identity
            contentView.frame = CGRect(x: 0, y: 0, width: max(1, bounds.width), height: bounds.height)
            layoutCaret()
            layoutWordFrames(from: 0)
            let tx = targetTranslationX()
            contentView.transform = CGAffineTransform(translationX: tx, y: 0)
            appliedTx = tx
            hasInitialPosition = bounds.width > 0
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
        let fontChanged = self.fontSize != fontSize
        let caretChanged = self.caretStyle != caretStyle
        let oledChanged = self.oledBlack != oledBlack
        self.fontSize = fontSize
        self.caretStyle = caretStyle
        self.smoothCaret = smoothCaret
        self.oledBlack = oledBlack
        self.springDuration = springDuration
        self.springBounce = springBounce

        if oledChanged {
            updateEdgeGradientColors()
        }

        if fontChanged {
            self.font = Theme.monoUIFont(fontSize)
            self.charW = Theme.charAdvance(fontSize: fontSize)
            rebuildCachedAttributes()
            contentView.layer.removeAllAnimations()
            UIView.performWithoutAnimation {
                layoutCaret()
                for i in 0..<wordLabels.count {
                    updateWordLabel(at: i)
                }
                layoutWordFrames(from: 0)
                let tx = targetTranslationX()
                contentView.transform = CGAffineTransform(translationX: tx, y: 0)
                appliedTx = tx
                hasInitialPosition = bounds.width > 0
            }
        } else if caretChanged {
            contentView.layer.removeAllAnimations()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layoutCaret()
            let tx = targetTranslationX()
            contentView.transform = CGAffineTransform(translationX: tx, y: 0)
            appliedTx = tx
            hasInitialPosition = bounds.width > 0
            CATransaction.commit()
        }
    }

    func apply(snapshot: TapeSnapshot, snapImmediately: Bool) {
        let prevWordIndex = lastWordIndex
        let isReset = snapshot.resetToken != lastResetToken
        self.snapshot = snapshot
        self.lastResetToken = snapshot.resetToken
        self.lastWordIndex = snapshot.currentWordIndex

        let neededCount = min(snapshot.words.count, snapshot.currentWordIndex + 16)

        UIView.performWithoutAnimation {
            CATransaction.begin()
            CATransaction.setDisableActions(true)

            if isReset {
                wordLabels.forEach { $0.removeFromSuperview() }
                wordLabels.removeAll(keepingCapacity: true)
                errorUnderlines.forEach { $0.removeFromSuperview() }
                errorUnderlines.removeAll(keepingCapacity: true)

                ensureWordLabels(upTo: neededCount)
                for i in 0..<wordLabels.count {
                    updateWordLabel(at: i)
                }
                layoutWordFrames(from: 0)
            } else if prevWordIndex == snapshot.currentWordIndex,
                      snapshot.currentWordIndex >= 0,
                      snapshot.currentWordIndex < wordLabels.count,
                      wordLabels.count >= neededCount {
                let oldSpan = wordLabels[snapshot.currentWordIndex].tag
                updateWordLabel(at: snapshot.currentWordIndex)
                if wordLabels[snapshot.currentWordIndex].tag != oldSpan {
                    layoutWordFrames(from: snapshot.currentWordIndex)
                }
            } else {
                ensureWordLabels(upTo: neededCount)
                var dirtyIndices = Set<Int>()
                for idx in [prevWordIndex - 1, prevWordIndex, snapshot.currentWordIndex - 1, snapshot.currentWordIndex, snapshot.currentWordIndex + 1] {
                    if idx >= 0 && idx < wordLabels.count {
                        dirtyIndices.insert(idx)
                    }
                }
                for idx in dirtyIndices.sorted() {
                    updateWordLabel(at: idx)
                }
                let startLayout = max(0, min(prevWordIndex, snapshot.currentWordIndex) - 1)
                layoutWordFrames(from: startLayout)
            }

            updateVisibilityWindow(around: snapshot.currentWordIndex)
            CATransaction.commit()
        }

        updateIdleCaretPulse(isIdleAtStart: snapshot.isIdleAtStart)

        let tx = targetTranslationX()
        if !smoothCaret || snapImmediately || bounds.width == 0 || isReset || !hasInitialPosition {
            contentView.layer.removeAllAnimations()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            contentView.transform = CGAffineTransform(translationX: tx, y: 0)
            CATransaction.commit()
            appliedTx = tx
            hasInitialPosition = bounds.width > 0
        } else {
            let delta = appliedTx - tx
            appliedTx = tx
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            contentView.transform = CGAffineTransform(translationX: tx, y: 0)
            if abs(delta) > 0.05 {
                let anim = makeFluidSpring(
                    keyPath: "transform.translation.x",
                    delta: delta,
                    perceptualDuration: springDuration,
                    bounce: springBounce
                )
                animSeq &+= 1
                contentView.layer.add(anim, forKey: "tapeSlide.\(animSeq & 63)")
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
        attrsPrimary = base; attrsPrimary[.foregroundColor] = colorPrimary
        attrsUpcoming = base; attrsUpcoming[.foregroundColor] = colorUpcoming
        attrsMissed = base; attrsMissed[.foregroundColor] = colorMissed
        attrsError = base; attrsError[.foregroundColor] = colorError
        attrsErrorExtra = base; attrsErrorExtra[.foregroundColor] = colorErrorExtra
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

    private func updateVisibilityWindow(around currentIndex: Int) {
        let minVisible = max(0, currentIndex - 7)
        let maxVisible = currentIndex + 13
        for i in 0..<wordLabels.count {
            let visible = (i >= minVisible && i <= maxVisible)
            if wordLabels[i].isHidden == visible {
                wordLabels[i].isHidden = !visible
            }
            if !visible && i < errorUnderlines.count && !errorUnderlines[i].isHidden {
                errorUnderlines[i].isHidden = true
            }
        }
    }

    private func targetTranslationX() -> CGFloat {
        let caretRightGap: CGFloat = caretStyle == .block ? 0.0 : 2.0
        return bounds.midX + caretRightGap - exactCursorX()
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
        var runKind: Int = -1 // 0=primary, 1=error, 2=extra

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

    private func layoutWordFrames(from startIndex: Int) {
        guard bounds.height > 0 else { return }
        let lineH = ceil(font.lineHeight) + 6
        let y = (bounds.height - lineH) / 2.0

        var x: CGFloat = 0
        if startIndex > 0 && startIndex <= wordLabels.count {
            let prev = wordLabels[startIndex - 1]
            x = prev.frame.origin.x + CGFloat(prev.tag + 1) * charW
        }

        for i in startIndex..<wordLabels.count {
            let lbl = wordLabels[i]
            let count = lbl.tag
            let textW = CGFloat(count) * charW
            lbl.frame = CGRect(x: x, y: y, width: textW + 4.0, height: lineH)

            if i < errorUnderlines.count {
                let bar = errorUnderlines[i]
                bar.frame = CGRect(x: x, y: y + lineH - 2, width: textW, height: 2)
            }

            x += CGFloat(count + 1) * charW
        }
    }

    private func exactCursorX() -> CGFloat {
        guard snapshot.currentWordIndex >= 0 && snapshot.currentWordIndex < wordLabels.count else {
            return 0
        }
        return wordLabels[snapshot.currentWordIndex].frame.origin.x + CGFloat(snapshot.currentInput.count) * charW
    }

    private func layoutCaret() {
        guard bounds.width > 0 && bounds.height > 0 else { return }
        let midX = bounds.midX
        let midY = bounds.midY

        switch caretStyle {
        case .line:
            let w: CGFloat = 2.5
            let h: CGFloat = fontSize + 12
            caretView.frame = CGRect(x: midX - w / 2.0, y: midY - h / 2.0, width: w, height: h)
            caretView.layer.cornerRadius = 1.25
            caretView.backgroundColor = colorPrimary
            caretView.layer.borderWidth = 0
        case .block:
            let w = max(12, charW)
            let h = fontSize + 8
            caretView.frame = CGRect(x: midX, y: midY - h / 2.0, width: w, height: h)
            caretView.layer.cornerRadius = 4
            caretView.backgroundColor = colorPrimary.withAlphaComponent(0.24)
            caretView.layer.borderWidth = 1
            caretView.layer.borderColor = colorPrimary.withAlphaComponent(0.65).cgColor
        case .under:
            let w = max(12, charW)
            let h: CGFloat = 2.5
            caretView.frame = CGRect(x: midX + 2.0, y: midY + fontSize / 2.0 + 3, width: w, height: h)
            caretView.layer.cornerRadius = 1.25
            caretView.backgroundColor = colorPrimary
            caretView.layer.borderWidth = 0
        }

        caretView.layer.shadowPath = UIBezierPath(
            roundedRect: caretView.bounds,
            cornerRadius: caretView.layer.cornerRadius
        ).cgPath
    }
}
