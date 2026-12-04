import UIKit

enum KeyKind: Equatable {
    case char(String, alt: String?)
    case shift
    case delete
    case toLetters, toNumbers, toSymbols
    case globe
    case space
    case returnKey
    case convert
}

/// Retro mexanik klaviatura palitrasi (design/IMG_6898.JPG asosida).
enum Theme {
    static let body = UIColor(red: 0.34, green: 0.34, blue: 0.34, alpha: 1)

    static let creamTop = UIColor(red: 0.94, green: 0.91, blue: 0.84, alpha: 1)
    static let creamSide = UIColor(red: 0.82, green: 0.78, blue: 0.69, alpha: 1)
    static let creamPressed = UIColor(red: 0.87, green: 0.83, blue: 0.75, alpha: 1)

    static let orangeTop = UIColor(red: 0.91, green: 0.52, blue: 0.25, alpha: 1)
    static let orangeSide = UIColor(red: 0.78, green: 0.40, blue: 0.16, alpha: 1)
    static let orangePressed = UIColor(red: 0.84, green: 0.45, blue: 0.20, alpha: 1)

    static let grayTop = UIColor(red: 0.47, green: 0.47, blue: 0.47, alpha: 1)
    static let graySide = UIColor(red: 0.38, green: 0.38, blue: 0.38, alpha: 1)
    static let grayPressed = UIColor(red: 0.42, green: 0.42, blue: 0.42, alpha: 1)

    static let darkInk = UIColor(red: 0.20, green: 0.18, blue: 0.17, alpha: 1)
    static let hintInk = UIColor(red: 0.30, green: 0.28, blue: 0.26, alpha: 0.75)
    static let barText = UIColor(red: 0.94, green: 0.91, blue: 0.84, alpha: 1)

    /// Çapdan öngga kamalak: to'q sariq → yaşil → kök → binafşa.
    static func rainbow(_ t: CGFloat) -> UIColor {
        let x = min(max(t, 0), 1)
        return UIColor(hue: 0.07 + x * 0.78, saturation: 0.66, brightness: 0.70, alpha: 1)
    }
}

final class KeyButton: UIControl {
    enum Style { case cream, orange, gray }

    let kind: KeyKind
    var widthUnits: CGFloat
    /// Harf rangi (kamalak), joylaşuvga qarab beriladi.
    var accent: UIColor = Theme.darkInk { didSet { applyColors() } }
    /// Yuqori öng burçakdagi kiçik belgi (masalan raqam).
    var cornerHint: String?

    private let side = UIView()     // tugmaning pastki/yon qismi (3D çuqurlik)
    private let top = UIView()      // tugmaning ustki yuzasi
    private let label = UILabel()
    private let hint = UILabel()
    private let icon = UIImageView()

    var style: Style {
        switch kind {
        case .shift, .delete, .space: return .orange
        case .toLetters, .toNumbers, .toSymbols, .globe, .returnKey: return .gray
        case let .char(s, _) where s == "'" || s == ",": return .gray
        default: return .cream
        }
    }

    init(kind: KeyKind, width: CGFloat = 1) {
        self.kind = kind
        self.widthUnits = width
        super.init(frame: .zero)

        side.isUserInteractionEnabled = false
        side.layer.cornerRadius = 9
        side.layer.shadowColor = UIColor.black.cgColor
        side.layer.shadowOpacity = 0.35
        side.layer.shadowRadius = 2
        side.layer.shadowOffset = CGSize(width: 0, height: 2)
        addSubview(side)

        top.isUserInteractionEnabled = false
        top.layer.cornerRadius = 7
        top.layer.borderWidth = 1
        addSubview(top)

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.isUserInteractionEnabled = false
        top.addSubview(label)

        hint.font = .systemFont(ofSize: 10, weight: .medium)
        hint.textAlignment = .right
        hint.isUserInteractionEnabled = false
        top.addSubview(hint)

        icon.contentMode = .center
        icon.isUserInteractionEnabled = false
        top.addSubview(icon)

        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    required init?(coder: NSCoder) { fatalError() }

    private static func rounded(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        if let d = base.fontDescriptor.withDesign(.rounded) { return UIFont(descriptor: d, size: size) }
        return base
    }

    func configure(shifted: Bool, capsLock: Bool, returnTitle: String) {
        label.text = nil
        icon.image = nil
        hint.text = nil
        let symCfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        switch kind {
        case let .char(s, alt):
            label.text = shifted ? s.uppercased() : s
            label.font = Self.rounded(s.count > 1 ? 18 : 25, .medium)
            if let h = cornerHint ?? alt { hint.text = shifted ? h.uppercased() : h }
            accessibilityLabel = label.text
        case .shift:
            let name = capsLock ? "capslock.fill" : (shifted ? "shift.fill" : "shift")
            icon.image = UIImage(systemName: name, withConfiguration: symCfg)
            accessibilityLabel = "Shift"
        case .delete:
            icon.image = UIImage(systemName: "delete.left", withConfiguration: symCfg)
            accessibilityLabel = "Öçiriş"
        case .toLetters:
            label.text = "ABC"; label.font = Self.rounded(16, .medium)
        case .toNumbers:
            label.text = "?123"; label.font = Self.rounded(16, .medium)
        case .toSymbols:
            label.text = "#+="; label.font = Self.rounded(16, .medium)
        case .globe:
            icon.image = UIImage(systemName: "globe", withConfiguration: symCfg)
            accessibilityLabel = "Keyingi klaviatura"
        case .space:
            accessibilityLabel = "Böşliq"
        case .returnKey:
            if returnTitle == "⏎" {
                icon.image = UIImage(systemName: "return", withConfiguration: symCfg)
            } else {
                label.text = returnTitle; label.font = Self.rounded(15, .medium)
            }
        case .convert:
            label.text = "Ö⇄"; label.font = Self.rounded(18, .semibold)
            accessibilityLabel = "Yangi alifboga ögiriş"
        }
        applyColors()
    }

    override var isHighlighted: Bool {
        didSet {
            guard oldValue != isHighlighted else { return }
            applyColors()
            // Mexanik tugmadek pastga botadi va prujinadek qaytadi
            if isHighlighted {
                UIView.animate(withDuration: 0.05, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                    self.top.transform = CGAffineTransform(translationX: 0, y: 2.5)
                }
            } else {
                UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.45, initialSpringVelocity: 4,
                               options: [.beginFromCurrentState, .allowUserInteraction]) {
                    self.top.transform = .identity
                }
            }
        }
    }

    private func applyColors() {
        let topC: UIColor, sideC: UIColor, pressedC: UIColor, ink: UIColor
        switch style {
        case .cream:
            topC = Theme.creamTop; sideC = Theme.creamSide; pressedC = Theme.creamPressed
            if case .char = kind { ink = accent } else { ink = Theme.darkInk }
        case .orange:
            topC = Theme.orangeTop; sideC = Theme.orangeSide; pressedC = Theme.orangePressed; ink = Theme.darkInk
        case .gray:
            topC = Theme.grayTop; sideC = Theme.graySide; pressedC = Theme.grayPressed; ink = Theme.darkInk
        }
        top.backgroundColor = isHighlighted ? pressedC : topC
        top.layer.borderColor = UIColor.white.withAlphaComponent(style == .gray ? 0.12 : 0.35).cgColor
        side.backgroundColor = sideC
        label.textColor = ink
        icon.tintColor = ink
        hint.textColor = Theme.hintInk
    }

    /// Tugmaning körinadigan qismi, öz koordinatalarida.
    var visibleRect: CGRect { side.frame }

    /// Tugmaning harf rangi (pufakça uçun).
    var inkColor: UIColor { style == .cream ? accent : Theme.darkInk }

    /// Kursor surilayotganda (böşliq bosib turilganda) harflar yaşiriladi.
    func setDimmed(_ dimmed: Bool) {
        UIView.animate(withDuration: 0.15) {
            self.label.alpha = dimmed ? 0 : 1
            self.hint.alpha = dimmed ? 0 : 1
            self.icon.alpha = dimmed ? 0 : 1
        }
    }

    /// Videodagi kabi: bosilgan joydan tarqaladigan doira.
    func ripple() {
        let d = max(top.bounds.width, top.bounds.height) * 1.6
        let v = UIView(frame: CGRect(x: 0, y: 0, width: d, height: d))
        v.center = CGPoint(x: top.bounds.midX, y: top.bounds.midY)
        v.layer.cornerRadius = d / 2
        v.backgroundColor = UIColor.white.withAlphaComponent(0.35)
        v.isUserInteractionEnabled = false
        v.transform = CGAffineTransform(scaleX: 0.1, y: 0.1)
        top.clipsToBounds = true
        top.insertSubview(v, at: 0)
        UIView.animate(withDuration: 0.4, delay: 0, options: .curveEaseOut, animations: {
            v.transform = .identity
            v.alpha = 0
        }, completion: { _ in v.removeFromSuperview() })
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let cap = bounds.insetBy(dx: 2.5, dy: 3)
        side.frame = cap
        // Ustki yuza biroz kiçik va tepada — pastda 3D "yon" körinib turadi
        let t = CGRect(x: cap.minX + 3, y: cap.minY + 2, width: cap.width - 6, height: cap.height - 8)
        let tr = top.transform
        top.transform = .identity
        top.frame = t
        top.transform = tr
        label.frame = top.bounds.insetBy(dx: 2, dy: 0)
        icon.frame = top.bounds
        hint.frame = CGRect(x: 0, y: 1, width: top.bounds.width - 4, height: 12)
    }
}
