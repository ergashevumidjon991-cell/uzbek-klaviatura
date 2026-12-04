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

/// Apple klaviaturasi ranglari (yorug' va qorong'i rejim).
enum Theme {
    static let letter = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.42, alpha: 1) : .white }
    static let function = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.28, alpha: 1)
        : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1) }
    static let ink = UIColor { $0.userInterfaceStyle == .dark ? .white : .black }
    static let shadow = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0, alpha: 0.55)
        : UIColor(red: 0.53, green: 0.54, blue: 0.56, alpha: 1) }
    static let accentBlue = UIColor.systemBlue
}

final class KeyButton: UIControl {
    enum Style { case letter, function }

    let kind: KeyKind
    var widthUnits: CGFloat
    /// Eski dizayndan qolgan (endi işlatilmaydi).
    var accent: UIColor = Theme.ink
    /// Yuqori öng burçakdagi kiçik belgi (masalan raqam).
    var cornerHint: String?

    private let side = UIView()     // tugma ostidagi ingiçka soya (Apple uslubida)
    private let top = UIView()      // tugmaning yuzasi
    private let label = UILabel()
    private let hint = UILabel()
    private let icon = UIImageView()

    var style: Style {
        switch kind {
        case .char, .space: return .letter
        default: return .function
        }
    }

    init(kind: KeyKind, width: CGFloat = 1) {
        self.kind = kind
        self.widthUnits = width
        super.init(frame: .zero)

        side.isUserInteractionEnabled = false
        side.layer.cornerRadius = 5
        addSubview(side)

        top.isUserInteractionEnabled = false
        top.layer.cornerRadius = 5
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
        UIFont.systemFont(ofSize: size, weight: weight == .medium ? .regular : weight)
    }

    func configure(shifted: Bool, capsLock: Bool, returnTitle: String) {
        label.text = nil
        icon.image = nil
        hint.text = nil
        let symCfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        switch kind {
        case let .char(s, alt):
            label.text = shifted ? s.uppercased() : s
            label.font = Self.rounded(s.count > 1 ? 18 : 23)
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
            label.text = "123"; label.font = Self.rounded(16, .medium)
        case .toSymbols:
            label.text = "#+="; label.font = Self.rounded(16, .medium)
        case .globe:
            icon.image = UIImage(systemName: "globe", withConfiguration: symCfg)
            accessibilityLabel = "Keyingi klaviatura"
        case .space:
            label.text = "böşliq"; label.font = Self.rounded(16)
            accessibilityLabel = "Böşliq"
        case .returnKey:
            label.text = returnTitle; label.font = Self.rounded(16)
        case .convert:
            label.text = "Ö⇄"; label.font = Self.rounded(17, .medium)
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
                    self.top.transform = CGAffineTransform(translationX: 0, y: 1).scaledBy(x: 0.97, y: 0.97)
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
        let normal = style == .letter ? Theme.letter : Theme.function
        let pressed = style == .letter ? Theme.function : Theme.letter
        top.backgroundColor = isHighlighted ? pressed : normal
        side.backgroundColor = Theme.shadow
        label.textColor = Theme.ink
        icon.tintColor = Theme.ink
        hint.textColor = Theme.ink.withAlphaComponent(0.45)
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        applyColors()
    }

    /// Tugmaning körinadigan qismi, öz koordinatalarida.
    var visibleRect: CGRect { side.frame }

    /// Tugmaning harf rangi (pufakça uçun).
    var inkColor: UIColor { Theme.ink }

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
        v.backgroundColor = Theme.ink.withAlphaComponent(0.12)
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
        let cap = bounds.insetBy(dx: 3, dy: 5)
        side.frame = cap
        // Apple: tugma ostida 1pt soya
        let t = CGRect(x: cap.minX, y: cap.minY, width: cap.width, height: cap.height - 1)
        let tr = top.transform
        top.transform = .identity
        top.frame = t
        top.transform = tr
        label.frame = top.bounds.insetBy(dx: 2, dy: 0)
        icon.frame = top.bounds
        hint.frame = CGRect(x: 0, y: 1, width: top.bounds.width - 4, height: 12)
    }
}
