import SwiftUI
import UIKit

struct LiveCounterView: UIViewRepresentable {
    let engine: TypingEngine

    func makeUIView(context: Context) -> LiveCounterUIView {
        let view = LiveCounterUIView()
        engine.boundCounterReceiver = view
        engine.onCounterChanged = { [weak view] text, progress in
            view?.update(text: text, progress: progress)
        }
        view.update(text: engine.counterText, progress: engine.progressFraction)
        return view
    }

    func updateUIView(_ uiView: LiveCounterUIView, context: Context) {
        if engine.boundCounterReceiver !== uiView {
            engine.boundCounterReceiver = uiView
            engine.onCounterChanged = { [weak uiView] text, progress in
                uiView?.update(text: text, progress: progress)
            }
            uiView.update(text: engine.counterText, progress: engine.progressFraction)
        }
    }
}

final class LiveCounterUIView: UIView {
    private let label = UILabel()
    private let trackLayer = CALayer()
    private let fillLayer = CALayer()
    private var currentProgress: Double = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false

        label.font = Theme.monoUIFont(22, medium: true)
        label.textColor = UIColor(red: 238/255, green: 238/255, blue: 238/255, alpha: 1)
        label.textAlignment = .center
        addSubview(label)

        trackLayer.backgroundColor = UIColor.white.withAlphaComponent(0.10).cgColor
        trackLayer.cornerRadius = 1.25
        layer.addSublayer(trackLayer)

        fillLayer.backgroundColor = UIColor(red: 238/255, green: 238/255, blue: 238/255, alpha: 1).cgColor
        fillLayer.cornerRadius = 1.25
        trackLayer.addSublayer(fillLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = CGRect(x: 0, y: 2, width: bounds.width, height: 28)
        let trackW: CGFloat = 52
        let trackH: CGFloat = 2.5
        trackLayer.frame = CGRect(
            x: (bounds.width - trackW) / 2.0,
            y: 36,
            width: trackW,
            height: trackH
        )
        updateFillFrame()
    }

    func update(text: String, progress: Double) {
        if label.text != text {
            label.text = text
        }
        currentProgress = progress
        updateFillFrame()
    }

    private func updateFillFrame() {
        let trackW = trackLayer.bounds.width > 0 ? trackLayer.bounds.width : 52
        let fillW = max(2.0, trackW * CGFloat(min(1.0, max(0.0, currentProgress))))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fillLayer.frame = CGRect(x: 0, y: 0, width: fillW, height: 2.5)
        CATransaction.commit()
    }
}
