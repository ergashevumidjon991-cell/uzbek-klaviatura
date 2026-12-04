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

final class KeyButton: UIControl {
    let kind: KeyKind
    var widthUnits: CGFloat

    private let bg = UIView()
    private let label = UILabel()
    private let hint = UILabel()
    private let icon = UIImageView()

    var isFunctionKey: Bool {
        switch kind {
        case .char, .space: return false
        default: return true
        }
    }

    init(kind: KeyKind, width: CGFloat = 1) {
        self.kind = kind
        self.widthUnits = width
        super.init(frame: .zero)

        bg.isUserInteractionEnabled = false
        bg.layer.cornerRadius = 5
        bg.layer.shadowOffset = CGSize(width: 0, height: 1)
        bg.layer.shadowRadius = 0
        bg.layer.shadowOpacity = 0.3
        addSubview(bg)

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.isUserInteractionEnabled = false
        bg.addSubview(label)

        hint.font = .systemFont(ofSize: 10, weight: .regular)
        hint.textAlignment = .right
        hint.isUserInteractionEnabled = false
        bg.addSubview(hint)

        icon.contentMode = .center
        icon.isUserInteractionEnabled = false
        bg.addSubview(icon)

        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(shifted: Bool, capsLock: Bool, returnTitle: String) {
        label.text = nil
        icon.image = nil
        hint.text = nil
        let symCfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        switch kind {
        case let .char(s, alt):
            label.text = shifted ? s.uppercased() : s
            label.font = .systemFont(ofSize: s.count > 1 ? 18 : 23, weight: .regular)
            if let alt = alt { hint.text = shifted ? alt.uppercased() : alt }
            accessibilityLabel = label.text
        case .shift:
            let name = capsLock ? "capslock.fill" : (shifted ? "shift.fill" : "shift")
            icon.image = UIImage(systemName: name, withConfiguration: symCfg)
            accessibilityLabel = "Shift"
        case .delete:
            icon.image = UIImage(systemName: "delete.left", withConfiguration: symCfg)
            accessibilityLabel = "Öçiriş"
        case .toLetters:
            label.text = "ABC"; label.font = .systemFont(ofSize: 16)
        case .toNumbers:
            label.text = "123"; label.font = .systemFont(ofSize: 16)
        case .toSymbols:
            label.text = "#+="; label.font = .systemFont(ofSize: 16)
        case .globe:
            icon.image = UIImage(systemName: "globe", withConfiguration: symCfg)
            accessibilityLabel = "Keyingi klaviatura"
        case .space:
            label.text = "böşliq"; label.font = .systemFont(ofSize: 16)
            accessibilityLabel = "Böşliq"
        case .returnKey:
            label.text = returnTitle; label.font = .systemFont(ofSize: 16)
        case .convert:
            label.text = "Ö⇄"; label.font = .systemFont(ofSize: 17, weight: .medium)
            accessibilityLabel = "Yangi alifboga ögirish"
        }
        applyColors()
    }

    override var isHighlighted: Bool {
        didSet { applyColors() }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        applyColors()
    }

    private func applyColors() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let normal: UIColor
        let pressed: UIColor
        if isFunctionKey {
            normal = dark ? UIColor(white: 0.28, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1)
            pressed = dark ? UIColor(white: 0.42, alpha: 1) : .white
        } else {
            normal = dark ? UIColor(white: 0.42, alpha: 1) : .white
            pressed = dark ? UIColor(white: 0.28, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1)
        }
        bg.backgroundColor = isHighlighted ? pressed : normal
        let fg: UIColor = dark ? .white : .black
        label.textColor = fg
        hint.textColor = fg.withAlphaComponent(0.45)
        icon.tintColor = fg
        bg.layer.shadowColor = UIColor.black.cgColor
    }

    /// Tugmaning körinadigan (fonli) qismi, öz koordinatalarida.
    var visibleRect: CGRect { bg.frame }

    /// Kursor surilayotganda (böşliq bosib turilganda) harflar yaşiriladi.
    func setDimmed(_ dimmed: Bool) {
        UIView.animate(withDuration: 0.15) {
            self.label.alpha = dimmed ? 0 : 1
            self.hint.alpha = dimmed ? 0 : 1
            self.icon.alpha = dimmed ? 0 : 1
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        bg.frame = bounds.insetBy(dx: 3, dy: 5)
        label.frame = bg.bounds.insetBy(dx: 2, dy: 0)
        icon.frame = bg.bounds
        hint.frame = CGRect(x: 0, y: 2, width: bg.bounds.width - 4, height: 12)
    }
}
