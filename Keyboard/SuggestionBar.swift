import UIKit

/// Klaviatura tepasidagi 3 ta taklif (Apple QuickType uslubida).
final class SuggestionBar: UIView {
    var onTap: ((String) -> Void)?

    private let buttons: [UIButton] = (0..<3).map { _ in UIButton(type: .custom) }
    private let dividers: [UIView] = (0..<2).map { _ in UIView() }
    private var words: [String?] = [nil, nil, nil]

    override init(frame: CGRect) {
        super.init(frame: frame)
        for (i, b) in buttons.enumerated() {
            b.tag = i
            b.titleLabel?.font = .systemFont(ofSize: 17)
            b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.layer.cornerRadius = 6
            b.addTarget(self, action: #selector(tap(_:)), for: .touchUpInside)
            b.addTarget(self, action: #selector(down(_:)), for: .touchDown)
            b.addTarget(self, action: #selector(up(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
            addSubview(b)
        }
        dividers.forEach { addSubview($0) }
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError() }

    /// items: [çap, örta, öng]. quoted — qaysi biri yozilgan söz sifatida qöştirnoqda çiqadi.
    func set(_ items: [String?], quoted: Int? = nil) {
        words = items
        for (i, b) in buttons.enumerated() {
            let w = i < items.count ? items[i] : nil
            if let w = w {
                b.setTitle(i == quoted ? "«\(w)»" : w, for: .normal)
                b.titleLabel?.font = .systemFont(ofSize: 17, weight: i == 1 && quoted != 1 ? .medium : .regular)
            } else {
                b.setTitle(nil, for: .normal)
            }
            b.isEnabled = w != nil
        }
        for (i, d) in dividers.enumerated() {
            d.isHidden = items.count <= i + 1 || items[i] == nil || items[i + 1] == nil
        }
    }

    @objc private func tap(_ b: UIButton) {
        if let w = words[b.tag] { onTap?(w) }
    }

    @objc private func down(_ b: UIButton) {
        let dark = traitCollection.userInterfaceStyle == .dark
        b.backgroundColor = dark ? UIColor(white: 1, alpha: 0.18) : UIColor(white: 1, alpha: 0.7)
    }

    @objc private func up(_ b: UIButton) {
        UIView.animate(withDuration: 0.15) { b.backgroundColor = .clear }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        applyColors()
    }

    private func applyColors() {
        let dark = traitCollection.userInterfaceStyle == .dark
        buttons.forEach { $0.setTitleColor(dark ? .white : .black, for: .normal) }
        dividers.forEach { $0.backgroundColor = dark ? UIColor(white: 1, alpha: 0.2) : UIColor(white: 0, alpha: 0.18) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width / 3
        for (i, b) in buttons.enumerated() {
            b.frame = CGRect(x: CGFloat(i) * w + 3, y: 4, width: w - 6, height: bounds.height - 8)
        }
        for (i, d) in dividers.enumerated() {
            d.frame = CGRect(x: CGFloat(i + 1) * w - 0.5, y: bounds.height * 0.28, width: 1, height: bounds.height * 0.44)
        }
    }
}
