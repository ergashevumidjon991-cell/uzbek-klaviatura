import Foundation

/// So'z takliflari: korpus lug'ati (words.txt, bigrams.txt) + foydalanuvçi yozgan so'zlardan örganiş.
final class Lexicon {
    private var words: [String] = []            // alifbo tartibida
    private var counts: [String: Int] = [:]
    private var next: [String: [(String, Int)]] = [:]

    private let defaults = UserDefaults.standard
    private var userUni: [String: Int]
    private var userBi: [String: Int]           // "oldingi keyingi"
    private var dirty = 0

    private static let starters = ["men", "salom", "bu", "assalomu", "rahmat", "siz"]

    init() {
        userUni = defaults.dictionary(forKey: "userUni") as? [String: Int] ?? [:]
        userBi = defaults.dictionary(forKey: "userBi") as? [String: Int] ?? [:]
    }

    /// Fon oqimida çaqiriladi.
    func loadCorpus() {
        let bundle = Bundle(for: Lexicon.self)
        var c: [String: Int] = [:]
        if let url = bundle.url(forResource: "words", withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            for line in text.split(separator: "\n") {
                let parts = line.split(separator: "\t")
                if parts.count == 2, let n = Int(parts[1]) { c[String(parts[0])] = n }
            }
        }
        var nx: [String: [(String, Int)]] = [:]
        if let url = bundle.url(forResource: "bigrams", withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            for line in text.split(separator: "\n") {
                let parts = line.split(separator: "\t")
                guard parts.count == 2, let n = Int(parts[1]) else { continue }
                let pair = parts[0].split(separator: " ")
                guard pair.count == 2 else { continue }
                let a = String(pair[0])
                if (nx[a]?.count ?? 0) < 8 { nx[a, default: []].append((String(pair[1]), n)) }
            }
        }
        let sorted = c.keys.sorted()
        DispatchQueue.main.async {
            self.counts = c
            self.next = nx
            self.words = sorted
        }
    }

    private func score(_ w: String) -> Int {
        (counts[w] ?? 0) + (userUni[w] ?? 0) * 400
    }

    private func lowerBound(_ p: String) -> Int {
        var lo = 0, hi = words.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if words[mid] < p { lo = mid + 1 } else { hi = mid }
        }
        return lo
    }

    /// prefix böş bölsa — keyingi so'z başorati.
    func suggestions(prefix: String, previous: String?, limit: Int = 3) -> [String] {
        let p = prefix.lowercased()
        let prev = previous?.lowercased()
        var cands: [String: Int] = [:]

        if !p.isEmpty {
            var i = lowerBound(p)
            var scanned = 0
            while i < words.count, scanned < 8000, words[i].hasPrefix(p) {
                if words[i] != p { cands[words[i]] = score(words[i]) }
                i += 1; scanned += 1
            }
            for (w, _) in userUni where w.hasPrefix(p) && w != p { cands[w] = score(w) }
        }

        if let prev = prev {
            for (w, n) in next[prev] ?? [] where w.hasPrefix(p) && w != p {
                cands[w] = (cands[w] ?? score(w)) + n * 60
            }
            let key = prev + " "
            for (k, n) in userBi where k.hasPrefix(key) {
                let w = String(k.dropFirst(key.count))
                if w.hasPrefix(p) && w != p { cands[w] = (cands[w] ?? score(w)) + n * 5000 }
            }
        }

        if p.isEmpty && cands.isEmpty && prev == nil {
            return Array(Lexicon.starters.prefix(limit))
        }
        return cands.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(limit).map { $0.key }
    }

    func learn(_ word: String, previous: String?) {
        let w = word.lowercased()
        guard w.count >= 2, w.allSatisfy({ $0.isLetter || $0 == "'" }) else { return }
        userUni[w, default: 0] += 1
        if let p = previous?.lowercased(), p.count >= 1 {
            userBi[p + " " + w, default: 0] += 1
        }
        trim(&userUni, max: 6000)
        trim(&userBi, max: 8000)
        dirty += 1
        if dirty >= 3 { save() }
    }

    func save() {
        guard dirty > 0 else { return }
        defaults.set(userUni, forKey: "userUni")
        defaults.set(userBi, forKey: "userBi")
        dirty = 0
    }

    private func trim(_ d: inout [String: Int], max: Int) {
        guard d.count > max else { return }
        let drop = d.sorted { $0.value < $1.value }.prefix(d.count - max * 9 / 10)
        for (k, _) in drop { d.removeValue(forKey: k) }
    }
}
