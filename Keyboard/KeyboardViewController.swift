import UIKit
import AudioToolbox

/// Tugma bosilganda tizim "çiq" ovozini çiqariş uçun.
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
    private var deleteCount = 0

    private var rows: [[KeyButton]] = []
    private let keyHeight: CGFloat = 54
    private let barHeight: CGFloat = 44
    private var heightConstraint: NSLayoutConstraint?

    private let bar = SuggestionBar()
    private let body = UIView()
    private let inset: CGFloat = 4
    private let popup = KeyPopup()
    private let lexicon = Lexicon()
    private var longPressActive = false

    // Böşliq bilan kursor suriş
    private var trackpadActive = false
    private var trackpadLastX: CGFloat = 0
    private var trackpadLastY: CGFloat = 0

    private lazy var haptic = UIImpactFeedbackGenerator(style: .light)
    private lazy var selectionHaptic = UISelectionFeedbackGenerator()

    // MARK: - Tartib (yangi özbek alifbosi: 28 harf + tutuq belgisi)

    private func c(_ s: String, _ alt: String? = nil) -> KeyButton {
        KeyButton(kind: .char(s, alt: alt))
    }

    private func buildRows() -> [[KeyButton]] {
        switch layer {
        case .letters:
            return [
                zip(["q", "e", "r", "t", "y", "u", "i", "o", "p", "ö"], ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]).map { c($0, $1) },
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
        let v = ClickInputView(frame: .zero, inputViewStyle: .default)
        v.allowsSelfSizing = true
        // iOS 26 Liquid Glass: fonni tizimga qoldiramiz, özimiz yumaloq korpus çizamiz
        v.backgroundColor = .clear
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        heightConstraint = view.heightAnchor.constraint(equalToConstant: barHeight + keyHeight * 4 + 8)
        heightConstraint?.priority = UILayoutPriority(999)
        heightConstraint?.isActive = true

        body.backgroundColor = Theme.body
        body.layer.cornerRadius = 22
        body.layer.cornerCurve = .continuous
        body.isUserInteractionEnabled = false
        view.insertSubview(body, at: 0)

        bar.onTap = { [weak self] w in self?.applySuggestion(w) }
        view.addSubview(bar)

        DispatchQueue.global(qos: .userInitiated).async { [lexicon = self.lexicon] in
            lexicon.loadCorpus()
            DispatchQueue.main.async { [weak self] in self?.updateSuggestions() }
        }
        rebuild()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Balandlik cheklovini ko'rinishdan oldin qayta qo'yamiz — ba'zi iOS versiyalari viewDidLoad'dagisini e'tiborsiz qoldiradi
        heightConstraint?.isActive = false
        heightConstraint?.isActive = true
        updateAutoShift()
        rebuild()
        updateSuggestions()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        lexicon.save()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAutoShift()
        refreshLabels()
        updateSuggestions()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutKeys()
    }

    // MARK: - Quriş va joylaş

    private func rebuild() {
        rows.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        rows = buildRows()
        for key in rows.flatMap({ $0 }) {
            view.addSubview(key)
            wire(key)
        }
        if popup.superview == nil { view.addSubview(popup) } else { view.bringSubviewToFront(popup) }
        refreshLabels()
        view.setNeedsLayout()
    }

    /// Videodagi kabi: eski tugmalar çapdan öngga tölqin bölib aylanadi, örniga yangilari çiqadi.
    private func switchLayer(_ new: Layer) {
        guard new != layer else { return }
        let old = rows.flatMap { $0 }
        layer = new
        rows = buildRows()
        let fresh = rows.flatMap { $0 }
        for key in fresh { view.addSubview(key); wire(key) }
        view.bringSubviewToFront(popup)
        refreshLabels()
        layoutKeys()

        var persp = CATransform3DIdentity
        persp.m34 = -1 / 400
        let half = CGFloat.pi / 2
        let w = max(view.bounds.width, 1)
        let flip = 0.11
        for key in old {
            let d = Double(key.center.x / w) * 0.22
            key.isUserInteractionEnabled = false
            UIView.animate(withDuration: flip, delay: d, options: .curveEaseIn, animations: {
                key.layer.transform = CATransform3DRotate(persp, half, 0, 1, 0)
            }, completion: { _ in key.removeFromSuperview() })
        }
        for key in fresh {
            let d = Double(key.center.x / w) * 0.22 + flip
            key.layer.transform = CATransform3DRotate(persp, -half, 0, 1, 0)
            UIView.animate(withDuration: 0.32, delay: d, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5,
                           options: [.allowUserInteraction], animations: {
                key.layer.transform = CATransform3DIdentity
            })
        }
    }

    private func layoutKeys() {
        // Tepada iOS 26 özi ~17pt joy qoldiradi — biz qöşimça joy qoldirmaymiz
        body.frame = CGRect(x: inset, y: 0, width: view.bounds.width - inset * 2, height: view.bounds.height - inset)
        let w = view.bounds.width - inset * 2
        bar.frame = CGRect(x: inset, y: 0, width: w, height: barHeight - 2)
        popup.frame = view.bounds
        let unit = (w - 6) / 10
        // iPhone bergan haqiqiy balandlikka sig'diramiz (pastki qator kesilmasin)
        let available = view.bounds.height - barHeight - inset - 4
        let rowH = available > 100 ? min(keyHeight, available / CGFloat(max(rows.count, 1))) : keyHeight
        for (r, row) in rows.enumerated() {
            let total = row.reduce(0) { $0 + $1.widthUnits }
            var x = inset + 3 + (10 - total) * unit / 2
            let y = barHeight + CGFloat(r) * rowH
            for key in row {
                let kw = key.widthUnits * unit
                // frame emas, bounds+center: aylaniş animatsiyasi paytida ham xavfsiz
                key.bounds = CGRect(x: 0, y: 0, width: kw, height: rowH)
                key.center = CGPoint(x: x + kw / 2, y: y + rowH / 2)
                if case .char = key.kind { key.accent = Theme.rainbow((x + kw / 2) / max(w, 1)) }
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

    // MARK: - Tebraniş va ovoz (Apple klaviaturasidagidek)

    private func feedback(for kind: KeyKind) {
        if hasFullAccess {
            haptic.impactOccurred(intensity: 0.6)
            haptic.prepare()
            let sound: SystemSoundID
            switch kind {
            case .char, .space: sound = 1104
            case .delete: sound = 1155
            default: sound = 1156
            }
            AudioServicesPlaySystemSound(sound)
        } else {
            UIDevice.current.playInputClick()
        }
    }

    // MARK: - Hodisalar

    private func wire(_ key: KeyButton) {
        key.addTarget(self, action: #selector(keyDown(_:)), for: .touchDown)
        key.addTarget(self, action: #selector(keyUp(_:)), for: .touchUpInside)
        key.addTarget(self, action: #selector(keyCancel(_:)), for: [.touchUpOutside, .touchCancel])
        switch key.kind {
        case .char(_, alt: .some):
            let lp = UILongPressGestureRecognizer(target: self, action: #selector(altPress(_:)))
            lp.minimumPressDuration = 0.4
            lp.allowableMovement = 400
            key.addGestureRecognizer(lp)
        case .space:
            let lp = UILongPressGestureRecognizer(target: self, action: #selector(spaceTrackpad(_:)))
            lp.minimumPressDuration = 0.35
            lp.allowableMovement = 2000
            key.addGestureRecognizer(lp)
        case .globe:
            key.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        default:
            break
        }
    }

    private func popupText(for key: KeyButton) -> String? {
        guard case let .char(s, _) = key.kind, s.count == 1 else { return nil }
        return layer == .letters && (shifted || capsLock) ? s.uppercased() : s
    }

    @objc private func keyDown(_ key: KeyButton) {
        feedback(for: key.kind)
        switch key.kind {
        case .toLetters, .toNumbers, .toSymbols, .convert, .returnKey, .globe: key.ripple()
        default: break
        }
        if let t = popupText(for: key) {
            popup.show(options: [t], key: key.convert(key.visibleRect, to: popup), fill: Theme.creamTop, ink: key.inkColor)
        }
        if key.kind == .delete {
            deleteBackwardOnce()
            deleteCount = 0
            deleteTimer?.invalidate()
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { _ in
                    self?.repeatDelete()
                }
            }
        }
    }

    /// Uzoq bosib turilsa, Apple kabi butun so'zlab öçiradi.
    private func repeatDelete() {
        deleteCount += 1
        if deleteCount > 12 {
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            var n = 0
            for ch in before.reversed() {
                if ch.isLetter || ch.isNumber || ch == "'" { n += 1 } else { break }
            }
            if n == 0 { n = 1 }
            for _ in 0..<n { textDocumentProxy.deleteBackward() }
        } else {
            textDocumentProxy.deleteBackward()
        }
        if hasFullAccess { AudioServicesPlaySystemSound(1155) }
    }

    private func deleteBackwardOnce() {
        textDocumentProxy.deleteBackward()
    }

    @objc private func keyCancel(_ key: KeyButton) {
        if !longPressActive { popup.hide() }
        if key.kind == .delete { stopDelete() }
    }

    private func stopDelete() {
        deleteTimer?.invalidate()
        deleteTimer = nil
        updateAutoShift()
        refreshLabels()
        updateSuggestions()
    }

    @objc private func altPress(_ g: UILongPressGestureRecognizer) {
        guard let key = g.view as? KeyButton, case let .char(main, alt: .some(alt)) = key.kind else { return }
        let upper = layer == .letters && (shifted || capsLock)
        switch g.state {
        case .began:
            longPressActive = true
            let opts = [main, alt].map { upper ? $0.uppercased() : $0 }
            popup.show(options: opts, key: key.convert(key.visibleRect, to: popup), fill: Theme.creamTop, ink: key.inkColor, selected: 1)
            if hasFullAccess { selectionHaptic.selectionChanged() }
        case .changed:
            let before = popup.selected
            popup.select(atX: g.location(in: popup).x)
            if before != popup.selected, hasFullAccess { selectionHaptic.selectionChanged() }
        case .ended:
            if let s = popup.selectedOption { insert(s.lowercased()) }
            popup.hide()
            longPressActive = false
        default:
            popup.hide()
            longPressActive = false
        }
    }

    /// Böşliqni bosib turib çapga-öngga (va yuqoriga-pastga) surilsa — kursor siljiydi.
    @objc private func spaceTrackpad(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: view)
        switch g.state {
        case .began:
            trackpadActive = true
            trackpadLastX = p.x
            trackpadLastY = p.y
            rows.flatMap { $0 }.forEach { $0.setDimmed(true) }
            if hasFullAccess { haptic.impactOccurred() }
        case .changed:
            let step: CGFloat = 9
            let dx = p.x - trackpadLastX
            if abs(dx) >= step {
                let n = Int(dx / step)
                textDocumentProxy.adjustTextPosition(byCharacterOffset: n)
                trackpadLastX += CGFloat(n) * step
                if hasFullAccess { selectionHaptic.selectionChanged() }
            }
            // Vertikal: bir qatorga taxminan 30 belgi
            let dy = p.y - trackpadLastY
            if abs(dy) >= 28 {
                let lines = Int(dy / 28)
                textDocumentProxy.adjustTextPosition(byCharacterOffset: lines * 30)
                trackpadLastY += CGFloat(lines) * 28
            }
        default:
            trackpadActive = false
            rows.flatMap { $0 }.forEach { $0.setDimmed(false) }
            updateAutoShift()
            refreshLabels()
            updateSuggestions()
        }
    }

    @objc private func keyUp(_ key: KeyButton) {
        popup.hide()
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
            updateSuggestions()
        case .delete:
            stopDelete()
        case .toLetters:
            switchLayer(.letters)
        case .toNumbers:
            switchLayer(.numbers)
        case .toSymbols:
            switchLayer(.symbols)
        case .globe:
            break // handleInputModeList hal qiladi
        case .space:
            learnCurrentWord()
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
            if layer != .letters { switchLayer(.letters) }
            afterInsert()
        case .returnKey:
            learnCurrentWord()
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
        if s == "'" && layer != .letters { switchLayer(.letters) }
        afterInsert()
    }

    private func afterInsert() {
        updateAutoShift()
        refreshLabels()
        updateSuggestions()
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

    // MARK: - So'z takliflari

    private static func isWordChar(_ ch: Character) -> Bool { ch.isLetter || ch == "'" }

    /// Kursordan oldingi (yozilayotgan) so'z va undan oldingi so'z.
    private func wordsBeforeCursor() -> (current: String, previous: String?) {
        let before = Array(textDocumentProxy.documentContextBeforeInput ?? "")
        var i = before.count
        while i > 0, Self.isWordChar(before[i - 1]) { i -= 1 }
        let current = String(before[i...])
        var j = i
        while j > 0, before[j - 1] == " " { j -= 1 }
        // Gap tugagan bölsa, oldingi so'z hisobga olinmaydi
        if j > 0, ".!?\n".contains(before[j - 1]) { return (current, nil) }
        var k = j
        while k > 0, Self.isWordChar(before[k - 1]) { k -= 1 }
        let prev = k < j ? String(before[k..<j]) : nil
        return (current, prev)
    }

    private func casing(_ w: String, like typed: String) -> String {
        if capsLock || (typed.count > 1 && typed == typed.uppercased() && typed != typed.lowercased()) {
            return w.uppercased()
        }
        if let f = typed.first, f.isUppercase { return w.prefix(1).uppercased() + w.dropFirst() }
        if typed.isEmpty && shifted { return w.prefix(1).uppercased() + w.dropFirst() }
        return w
    }

    private func updateSuggestions() {
        let (cur, prev) = wordsBeforeCursor()
        let s = lexicon.suggestions(prefix: cur, previous: prev, limit: cur.isEmpty ? 3 : 2)
            .map { casing($0, like: cur) }
        if cur.isEmpty {
            // Keyingi so'z başorati: eng yaxşisi örtada
            let items: [String?] = [s.count > 1 ? s[1] : nil, s.first, s.count > 2 ? s[2] : nil]
            bar.set(items)
        } else {
            // Çapda yozilgan so'z, örtada eng yaxşi taklif
            bar.set([cur, s.first, s.count > 1 ? s[1] : nil], quoted: 0)
        }
    }

    private func applySuggestion(_ word: String) {
        feedback(for: .char("", alt: nil))
        let (cur, prev) = wordsBeforeCursor()
        for _ in 0..<cur.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(word + " ")
        lexicon.learn(word, previous: prev)
        if shifted && !capsLock { shifted = false }
        afterInsert()
    }

    private func learnCurrentWord() {
        let (cur, prev) = wordsBeforeCursor()
        if !cur.isEmpty { lexicon.learn(cur, previous: prev) }
    }

    /// Kursordan oldingi matnni (eski lotin / kirill) yangi alifboga ögiradi.
    private func convertBeforeCursor() {
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else { return }
        let converted = Converter.toNew(before)
        guard converted != before else { return }
        for _ in 0..<before.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(converted)
    }
}
