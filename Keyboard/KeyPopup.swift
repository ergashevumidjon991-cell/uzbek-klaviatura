import UIKit

/// Harf bosilganda tugma ustida çiqadigan kattalaştirilgan pufakça (Apple uslubida).
/// Bir neçta variant bölsa (bosib turilganda) — tanlaş qatori.
final class KeyPopup: UIView {
    private let shape = CAShapeLayer()
    private var labels: [UILabel] = []
    private var highlight = UIView()
    private var cells: [CGRect] = []
    private(set) var options: [String] = []
    private(set) var selected = 0
    private var ink: UIColor = .black

    static func rounded(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: .medium)
        if let d = base.fontDescriptor.withDesign(.rounded) { return UIFont(descriptor: d, size: size) }
        return base
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        shape.shadowColor = UIColor.black.cgColor
        shape.shadowOpacity = 0.3
        shape.shadowRadius = 1.5
        shape.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(shape)
        highlight.layer.cornerRadius = 6
        highlight.backgroundColor = Theme.orangeTop
        addSubview(highlight)
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError() }

    /// key — tugmaning körinadigan qismi (popup koordinatalarida).
    func show(options: [String], key k: CGRect, fill: UIColor, ink: UIColor, selected sel: Int = 0) {
        self.ink = ink
        self.options = options
        labels.forEach { $0.removeFromSuperview() }
        labels = []

        let multi = options.count > 1
        let cellW = multi ? max(k.width, 30) : k.width * 1.45
        let bubbleW = cellW * CGFloat(options.count) + (multi ? 8 : 0)
        let bubbleH = min(k.height * 1.08, k.minY - 6)
        var bx = multi ? (k.midX > bounds.midX ? k.maxX - bubbleW + 4 : k.minX - 4) : k.midX - bubbleW / 2
        bx = min(max(bx, 2), bounds.width - bubbleW - 2)
        let b = CGRect(x: bx, y: k.minY - bubbleH - 4, width: bubbleW, height: bubbleH)

        // Pufakça + tugmaga tutaşgan "oyoqça"
        let r: CGFloat = 8, kr: CGFloat = 5
        let p = UIBezierPath()
        p.move(to: CGPoint(x: b.minX, y: b.minY + r))
        p.addArc(withCenter: CGPoint(x: b.minX + r, y: b.minY + r), radius: r, startAngle: .pi, endAngle: 1.5 * .pi, clockwise: true)
        p.addLine(to: CGPoint(x: b.maxX - r, y: b.minY))
        p.addArc(withCenter: CGPoint(x: b.maxX - r, y: b.minY + r), radius: r, startAngle: 1.5 * .pi, endAngle: 0, clockwise: true)
        p.addLine(to: CGPoint(x: b.maxX, y: b.maxY - 2))
        p.addCurve(to: CGPoint(x: k.maxX, y: k.minY + 8),
                   controlPoint1: CGPoint(x: b.maxX, y: b.maxY + 5),
                   controlPoint2: CGPoint(x: k.maxX, y: k.minY + 1))
        p.addLine(to: CGPoint(x: k.maxX, y: k.maxY - kr))
        p.addArc(withCenter: CGPoint(x: k.maxX - kr, y: k.maxY - kr), radius: kr, startAngle: 0, endAngle: 0.5 * .pi, clockwise: true)
        p.addLine(to: CGPoint(x: k.minX + kr, y: k.maxY))
        p.addArc(withCenter: CGPoint(x: k.minX + kr, y: k.maxY - kr), radius: kr, startAngle: 0.5 * .pi, endAngle: .pi, clockwise: true)
        p.addLine(to: CGPoint(x: k.minX, y: k.minY + 8))
        p.addCurve(to: CGPoint(x: b.minX, y: b.maxY - 2),
                   controlPoint1: CGPoint(x: k.minX, y: k.minY + 1),
                   controlPoint2: CGPoint(x: b.minX, y: b.maxY + 5))
        p.close()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.path = p.cgPath
        shape.shadowPath = p.cgPath
        shape.fillColor = fill.cgColor
        CATransaction.commit()

        // Asosiy harf tugmaga eng yaqin katakda tursin
        let ordered = k.midX > bounds.midX && multi ? Array(options.reversed()) : options
        cells = []
        for (i, o) in ordered.enumerated() {
            let cell = CGRect(x: b.minX + (multi ? 4 : 0) + CGFloat(i) * cellW, y: b.minY + 3, width: cellW, height: b.height - 6)
            cells.append(cell)
            let l = UILabel(frame: cell)
            l.text = o
            l.textAlignment = .center
            l.font = KeyPopup.rounded(multi ? 24 : 34)
            l.textColor = ink
            addSubview(l)
            labels.append(l)
        }
        if ordered != options { labels.reverse(); cells.reverse() }
        highlight.isHidden = !multi
        select(index: sel)
        isHidden = false
    }

    func select(atX x: CGFloat) {
        guard options.count > 1 else { return }
        var best = 0
        var dist = CGFloat.greatestFiniteMagnitude
        for (i, c) in cells.enumerated() where abs(c.midX - x) < dist { dist = abs(c.midX - x); best = i }
        select(index: best)
    }

    private func select(index: Int) {
        selected = index
        guard options.count > 1 else { return }
        highlight.frame = cells[index]
        for (i, l) in labels.enumerated() {
            l.textColor = i == index ? .white : ink
        }
    }

    var selectedOption: String? { options.isEmpty ? nil : options[selected] }

    func hide() {
        isHidden = true
        options = []
    }
}
