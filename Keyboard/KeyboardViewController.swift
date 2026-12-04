import UIKit

/// Tugma bosilganda tizim "chiq" ovozini chiqarishi uchun.
final class ClickInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

final class KeyboardViewController: UIInputViewController {

    private enum Layer { case letters, numbers, symbols }

    private var layer: Layer = .letters
    private var shifted = false
    private var capsLock = false
    private var lastShiftTap = Date.distantPast
    private var lastSpaceTap = Date.distantPast
    private var deleteTimer: Timer?
    private var suppressNextTap = false

    private var rows: [[KeyButton]] = []
    private let keyHeight: CGFloat = 54
    private var heightConstraint: NSLayoutConstraint?

    // MARK: - Tartib (yangi o'zbek alifbosi: 28 harf + tutuq belgisi)

    private func c(_ s: String, _ alt: String? = nil) -> KeyButton {
        KeyButton(kind: .char(s, alt: alt))
    }

    private func buildRows() -> [[KeyButton]] {
        switch layer {
        case .letters:
            return [
                ["q", "e", "r", "t", "y", "u", "i", "o", "p"].map { c($0) } + [c("ö")],
                ["a", "s", "d", "f", "g", "h", "j", "k", "l"].map { c($0) } + [c("ğ")],
                [KeyButton(kind: .shift)]
                    + [c("z"), c("x"), c("ç", "c"), c("v", "w"), c("b"), c("n"), c("m"), c("ş")]
                    + [KeyButton(kind: .delete)],
                bottomRow(letters: true),
            ]
        case .numbers:
            return [
                ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { c($0) },
                ["-", "/", ":", ";", "(", ")", "so'm", "&", "@", "\""].map { c($0) },
                [KeyButton(kind: .toSymbols, width: 1.5)]
                    + [".", ",", "?", "!", "'"].map { k in let b = c(k); b.widthUnits = 1.4; return b }
                    + [KeyButton(kind: .delete, width: 1.5)],
                bottomRow(letters: false),
            ]
        case .symbols:
            return [
                ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="].map { c($0) },
                ["_", "\\", "|", "~", "<", ">", "$", "€", "₽", "•"].map { c($0) },
                [KeyButton(kind: .toNumbers, width: 1.5)]
                    + [".", ",", "?", "!", "'"].map { k in let b = c(k); b.widthUnits = 1.4; return b }
                    + [KeyButton(kind: .delete, width: 1.5)],
                bottomRow(letters: false),
            ]
        }
    }

    private func bottomRow(letters: Bool) -> [KeyButton] {
        var row: [KeyButton] = [KeyButton(kind: letters ? .toNumbers : .toLetters, width: 1.25)]
        if needsInputModeSwitchKey { row.append(KeyButton(kind: .globe, width: 1.25)) }
        if letters { row.append(KeyButton(kind: .convert, width: 1.25)) }
        let space = KeyButton(kind: .space, width: 0)
        row.append(space)
        if letters { row.append(c("'")) }
        row.append(KeyButton(kind: .returnKey, width: 2))
        let used = row.reduce(0) { $0 + $1.widthUnits }
        space.widthUnits = max(3, 10 - used)
        return row
    }

    // MARK: - Hayot sikli

    override func loadView() {
        let v = ClickInputView(frame: .zero, inputViewStyle: .keyboard)
        v.allowsSelfSizing = true
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let h = view.heightAnchor.constraint(equalToConstant: keyHeight * 4 + 8)
        h.priority = UILayoutPriority(999)
        h.isActive = true
        heightConstraint = h
        rebuild()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateAutoShift()
        rebuild()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAutoShift()
        refreshLabels()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutKeys()
    }

    // MARK: - Qurish va joylash

    private func rebuild() {
        rows.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        rows = buildRows()
        for key in rows.flatMap({ $0 }) {
            view.addSubview(key)
            wire(key)
        }
        refreshLabels()
        view.setNeedsLayout()
    }

    private func layoutKeys() {
        let w = view.bounds.width
        let side: CGFloat = 0
        let unit = (w - side * 2) / 10
        for (r, row) in rows.enumerated() {
            let total = row.reduce(0) { $0 + $1.widthUnits }
            var x = side + (10 - total) * unit / 2
            let y = 4 + CGFloat(r) * keyHeight
            for key in row {
                let kw = key.widthUnits * unit
                key.frame = CGRect(x: x, y: y, width: kw, height: keyHeight)
                x += kw
            }
        }
    }

    private var returnTitle: String {
        switch textDocumentProxy.returnKeyType {
        case .search, .google, .yahoo: return "Qidiruv"
        case .go: return "Ötiş"
        case .send: return "Yuboriş"
        case .done: return "Tayyor"
        case .next: return "Keyingi"
        case .join: return "Qöşiliş"
        default: return "⏎"
        }
    }

    private func refreshLabels() {
        let isShift = layer == .letters && (shifted || capsLock)
        for key in rows.flatMap({ $0 }) {
            key.configure(shifted: isShift, capsLock: capsLock, returnTitle: returnTitle)
        }
    }

    // MARK: - Hodisalar

    private func wire(_ key: KeyButton) {
        key.addTarget(self, action: #selector(keyDown(_:)), for: .touchDown)
        key.addTarget(self, action: #selector(keyUp(_:)), for: .touchUpInside)
        key.addTarget(self, action: #selector(keyCancel(_:)), for: [.touchUpOutside, .touchCancel])
        if case .char(_, alt: .some) = key.kind {
            let lp = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
            lp.minimumPressDuration = 0.4
            key.addGestureRecognizer(lp)
        }
        if case .globe = key.kind {
            key.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        }
    }

    @objc private func keyDown(_ key: KeyButton) {
        UIDevice.current.playInputClick()
        if key.kind == .delete {
            textDocumentProxy.deleteBackward()
            deleteTimer?.invalidate()
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { _ in
                    self?.textDocumentProxy.deleteBackward()
                }
            }
        }
    }

    @objc private func keyCancel(_ key: KeyButton) {
        if key.kind == .delete { stopDelete() }
    }

    private func stopDelete() {
        deleteTimer?.invalidate()
        deleteTimer = nil
        updateAutoShift()
        refreshLabels()
    }

    @objc private func longPress(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began, let key = g.view as? KeyButton,
              case let .char(_, alt: .some(alt)) = key.kind else { return }
        insert(alt)
    }

    @objc private func keyUp(_ key: KeyButton) {
        switch key.kind {
        case let .char(s, _):
            insert(s)
        case .shift:
            let now = Date()
            if capsLock {
                capsLock = false; shifted = false
            } else if now.timeIntervalSince(lastShiftTap) < 0.3 {
                capsLock = true; shifted = true
            } else {
                shifted.toggle()
            }
            lastShiftTap = now
            refreshLabels()
        case .delete:
            stopDelete()
        case .toLetters:
            layer = .letters; rebuild()
        case .toNumbers:
            layer = .numbers; rebuild()
        case .toSymbols:
            layer = .symbols; rebuild()
        case .globe:
            break // handleInputModeList hal qiladi
        case .space:
            let now = Date()
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            if now.timeIntervalSince(lastSpaceTap) < 0.35, before.hasSuffix(" "),
               let prev = before.dropLast().last, prev.isLetter || prev.isNumber {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(". ")
                lastSpaceTap = .distantPast
            } else {
                textDocumentProxy.insertText(" ")
                lastSpaceTap = now
            }
            if layer != .letters { layer = .letters; rebuild() }
            afterInsert()
        case .returnKey:
            textDocumentProxy.insertText("\n")
            afterInsert()
        case .convert:
            convertBeforeCursor()
        }
    }

    private func insert(_ s: String) {
        let upper = layer == .letters && (shifted || capsLock)
        textDocumentProxy.insertText(upper ? s.uppercased() : s)
        if shifted && !capsLock { shifted = false }
        if s == "'" && layer != .letters { layer = .letters; rebuild() }
        afterInsert()
    }

    private func afterInsert() {
        updateAutoShift()
        refreshLabels()
    }

    private func updateAutoShift() {
        guard !capsLock else { return }
        let type = textDocumentProxy.autocapitalizationType ?? .sentences
        guard type != UITextAutocapitalizationType.none else { shifted = false; return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if before.isEmpty {
            shifted = true
        } else if type == .allCharacters {
            shifted = true
        } else if type == .words {
            shifted = before.last == " " || before.last == "\n"
        } else {
            let trimmed = before.trimmingCharacters(in: .whitespaces)
            shifted = before.hasSuffix("\n") || (before.last == " " &&
                (trimmed.hasSuffix(".") || trimmed.hasSuffix("!") || trimmed.hasSuffix("?")))
        }
    }

    /// Kursordan oldingi matnni (eski lotin / kirill) yangi alifboga o'giradi.
    private func convertBeforeCursor() {
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else { return }
        let converted = Converter.toNew(before)
        guard converted != before else { return }
        for _ in 0..<before.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(converted)
    }
}
