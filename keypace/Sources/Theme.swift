import QuartzCore
import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct AppTheme {
    let oledBlack: Bool

    var bg: Color { oledBlack ? .black : Color(hex: 0x0E0E0F) }
    var surfaceTop: Color { oledBlack ? Color(hex: 0x141414) : Color(hex: 0x1A1A1C) }
    var surfaceBottom: Color { oledBlack ? Color(hex: 0x0F0F0F) : Color(hex: 0x141416) }
    var surface: Color { oledBlack ? Color(hex: 0x121212) : Color(hex: 0x171718) }
    var surfaceElevated: Color { oledBlack ? Color(hex: 0x1C1C1E) : Color(hex: 0x232325) }
    var hairline: Color { Color.white.opacity(0.07) }
    var chartGridH: Color { Color(hex: 0x202020) }
    var chartGridV: Color { Color(hex: 0x1A1A1A) }

    var textPure: Color { .white }
    var textPrimary: Color { Color(hex: 0xEEEEEE) }
    var textSecondary: Color { Color(hex: 0xBBBBBB) }
    var textMuted: Color { Color(hex: 0x8F8F8F) }
    var textDim: Color { Color(hex: 0x6E6E6E) }
    var textUpcoming: Color { Color(hex: 0x4A4A4A) }

    var error: Color { Color(hex: 0xDA3333) }
    var errorBright: Color { Color(hex: 0xEB4747) }
}

enum Theme {
    static func mono(_ size: CGFloat, medium: Bool = false, semiBold: Bool = false) -> Font {
        let name: String
        if semiBold {
            name = "JetBrainsMono-SemiBold"
        } else if medium {
            name = "JetBrainsMono-Medium"
        } else {
            name = "JetBrainsMono-Regular"
        }
        return .custom(name, size: size)
    }

    static func display(_ size: CGFloat) -> Font {
        .custom("LexendDeca-Regular", size: size)
    }

    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func monoUIFont(_ size: CGFloat, medium: Bool = false) -> UIFont {
        let name = medium ? "JetBrainsMono-Medium" : "JetBrainsMono-Regular"
        return UIFont(name: name, size: size)
            ?? UIFont.monospacedSystemFont(ofSize: size, weight: medium ? .medium : .regular)
    }

    static func charAdvance(fontSize: CGFloat) -> CGFloat {
        let font = monoUIFont(fontSize, medium: false)
        let attr: [NSAttributedString.Key: Any] = [.font: font, .ligature: 0]
        let sample = "MMMMMMMMMM" as NSString
        return sample.size(withAttributes: attr).width / 10.0
    }
}

struct AmbientCanvasBackground: View {
    let oledBlack: Bool

    var body: some View {
        let theme = AppTheme(oledBlack: oledBlack)
        ZStack {
            theme.bg
            if !oledBlack {
                RadialGradient(
                    colors: [Color.white.opacity(0.055), Color.clear],
                    center: .top,
                    startRadius: 10,
                    endRadius: 340
                )
            }
        }
        .ignoresSafeArea()
    }
}

extension View {
    func obsidianCard(_ theme: AppTheme, cornerRadius: CGFloat = 18) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [theme.surfaceTop, theme.surfaceBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.11), Color.white.opacity(0.03)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
            )
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

struct SegmentedPillPicker<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let title: (T) -> String
    let theme: AppTheme

    var body: some View {
        let count = max(1, options.count)
        let selectedIndex = options.firstIndex(of: selection) ?? 0
        let longestCount = options.map { title($0).count }.max() ?? 1
        let segWidth = max(44, CGFloat(longestCount) * 7.6 + 22)
        let totalWidth = segWidth * CGFloat(count)

        ZStack(alignment: .leading) {
            PillTrackIndicator(
                selectedIndex: selectedIndex,
                count: count,
                pillHeight: 32,
                fillColor: UIColor(theme.textPrimary)
            )
            .frame(width: totalWidth, height: 38)
            .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(options, id: \.self) { opt in
                    let active = selection == opt
                    Button {
                        if selection != opt {
                            FeedbackManager.selectionTick()
                            selection = opt
                        }
                    } label: {
                        Text(title(opt))
                            .font(Theme.mono(11.5, medium: active))
                            .foregroundStyle(active ? Color(hex: 0x111111) : theme.textMuted)
                            .monospacedDigit()
                            .lineLimit(1)
                            .frame(width: segWidth, height: 38)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: totalWidth, height: 38)
        .padding(.horizontal, 3)
        .frame(height: 38)
        .background(
            Capsule()
                .fill(theme.surfaceElevated)
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
    }
}

struct PillTrackIndicator: UIViewRepresentable {
    let selectedIndex: Int
    let count: Int
    var pillHeight: CGFloat = 32
    let fillColor: UIColor
    var borderColor: UIColor? = nil
    var borderWidth: CGFloat = 0

    func makeUIView(context: Context) -> PillTrackIndicatorUIView {
        let view = PillTrackIndicatorUIView()
        view.update(
            selectedIndex: selectedIndex,
            count: count,
            pillHeight: pillHeight,
            fillColor: fillColor,
            borderColor: borderColor,
            borderWidth: borderWidth,
            animated: false
        )
        return view
    }

    func updateUIView(_ uiView: PillTrackIndicatorUIView, context: Context) {
        uiView.update(
            selectedIndex: selectedIndex,
            count: count,
            pillHeight: pillHeight,
            fillColor: fillColor,
            borderColor: borderColor,
            borderWidth: borderWidth,
            animated: true
        )
    }
}

final class PillTrackIndicatorUIView: UIView {
    private let pillLayer = CALayer()
    private var selectedIndex: Int = 0
    private var count: Int = 1
    private var pillHeight: CGFloat = 32
    private var appliedCenterX: CGFloat = 0
    private var hasInitialLayout: Bool = false
    private var lastBoundsSize: CGSize = .zero
    private var animSeq: UInt32 = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        pillLayer.cornerRadius = 16
        pillLayer.cornerCurve = .continuous
        layer.addSublayer(pillLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        if bounds.size != lastBoundsSize {
            lastBoundsSize = bounds.size
            positionPill(animated: false)
        }
    }

    func update(
        selectedIndex: Int,
        count: Int,
        pillHeight: CGFloat,
        fillColor: UIColor,
        borderColor: UIColor?,
        borderWidth: CGFloat,
        animated: Bool
    ) {
        let changed = self.selectedIndex != selectedIndex || self.count != count || self.pillHeight != pillHeight
        self.selectedIndex = selectedIndex
        self.count = max(1, count)
        self.pillHeight = pillHeight

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pillLayer.backgroundColor = fillColor.cgColor
        pillLayer.borderColor = borderColor?.cgColor
        pillLayer.borderWidth = borderWidth
        CATransaction.commit()

        guard bounds.width > 0, bounds.height > 0 else { return }
        if changed || !hasInitialLayout {
            positionPill(animated: animated && hasInitialLayout)
        }
    }

    private func positionPill(animated: Bool) {
        let segW = bounds.width / CGFloat(max(1, count))
        let h = pillHeight
        let centerX = (CGFloat(selectedIndex) + 0.5) * segW
        let centerY = bounds.height * 0.5
        let deltaX = appliedCenterX - centerX

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pillLayer.bounds = CGRect(x: 0, y: 0, width: max(0, segW), height: h)
        pillLayer.cornerRadius = h * 0.5
        pillLayer.position = CGPoint(x: centerX, y: centerY)
        appliedCenterX = centerX
        hasInitialLayout = true

        if animated && abs(deltaX) > 0.25 {
            let anim = CASpringAnimation(keyPath: "position.x")
            let perceptualDuration: CFTimeInterval = 0.22
            let omega = (2.0 * Double.pi) / perceptualDuration
            anim.mass = 1.0
            anim.stiffness = omega * omega
            anim.damping = 2.0 * omega
            anim.initialVelocity = 0.0
            anim.isAdditive = true
            anim.fromValue = deltaX
            anim.toValue = 0.0
            anim.duration = anim.settlingDuration
            anim.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
            anim.isRemovedOnCompletion = true
            animSeq &+= 1
            pillLayer.add(anim, forKey: "pillSlide.\(animSeq & 31)")
        }
        CATransaction.commit()
    }
}

struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing, content: content)
        } else {
            content()
        }
    }
}

extension View {
    @ViewBuilder
    func adaptiveGlassCapsule(
        interactive: Bool = true,
        id: String? = nil,
        in namespace: Namespace.ID? = nil
    ) -> some View {
        if #available(iOS 26.0, *) {
            if let id, let namespace {
                self
                    .glassEffect(interactive ? .regular.interactive() : .regular, in: .capsule)
                    .glassEffectID(id, in: namespace)
            } else {
                self.glassEffect(interactive ? .regular.interactive() : .regular, in: .capsule)
            }
        } else {
            self
                .background(Capsule().fill(.ultraThinMaterial))
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                )
        }
    }

    @ViewBuilder
    func adaptiveGlassCircle(interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: .circle)
        } else {
            self
                .background(Circle().fill(.ultraThinMaterial))
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                )
        }
    }

    @ViewBuilder
    func adaptiveGlassRoundedRect(cornerRadius: CGFloat, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                )
        }
    }

    @ViewBuilder
    func adaptiveSoftBottomScrollEdge() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            self
        }
    }
}
