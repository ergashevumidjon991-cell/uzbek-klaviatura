import Foundation

/// Eski lotin (o', g', sh, ch) va kirill yozuvini yangi alifboga (Ö, Ğ, Ş, Ç) o'giradi.
enum Converter {

    static func toNew(_ text: String) -> String {
        latinToNew(cyrillicToLatin(text))
    }

    // MARK: - Eski lotin → yangi

    private static let apostrophes: Set<Character> = ["'", "‘", "’", "ʻ", "ʼ", "`"]

    static func latinToNew(_ text: String) -> String {
        let chars = Array(text)
        var out = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
            let lower = c.lowercased().first ?? c

            if let n = next, apostrophes.contains(n), lower == "o" || lower == "g" {
                let base: Character = lower == "o" ? "ö" : "ğ"
                out.append(c.isUppercase ? Character(base.uppercased()) : base)
                i += 2
                continue
            }
            if let n = next, (lower == "s" || lower == "c"), n.lowercased() == "h" {
                let base: Character = lower == "s" ? "ş" : "ç"
                out.append(c.isUppercase ? Character(base.uppercased()) : base)
                i += 2
                continue
            }
            out.append(c)
            i += 1
        }
        return out
    }

    // MARK: - Kirill → lotin (yangi alifbo harflari bilan)

    private static let cyr: [Character: String] = [
        "а": "a", "б": "b", "в": "v", "г": "g", "д": "d", "ё": "yo", "ж": "j",
        "з": "z", "и": "i", "й": "y", "к": "k", "л": "l", "м": "m", "н": "n",
        "о": "o", "п": "p", "р": "r", "с": "s", "т": "t", "у": "u", "ф": "f",
        "х": "x", "ц": "s", "ч": "ç", "ш": "ş", "щ": "ş", "ъ": "'", "ь": "",
        "ы": "i", "э": "e", "ю": "yu", "я": "ya", "ў": "ö", "қ": "q", "ғ": "ğ",
        "ҳ": "h",
    ]
    private static let vowels: Set<Character> = ["а", "е", "ё", "и", "о", "у", "э", "ю", "я", "ў", "ъ", "ь"]

    static func cyrillicToLatin(_ text: String) -> String {
        let chars = Array(text)
        var out = ""
        for (i, c) in chars.enumerated() {
            let lower = c.lowercased().first ?? c
            var latin: String
            if lower == "е" {
                let prev: Character? = i > 0 ? (chars[i - 1].lowercased().first ?? chars[i - 1]) : nil
                let wordStart = prev == nil || !(prev!.isLetter)
                latin = (wordStart || vowels.contains(prev!)) ? "ye" : "e"
            } else if let m = cyr[lower] {
                latin = m
            } else {
                out.append(c)
                continue
            }
            if c.isUppercase, let first = latin.first {
                let nextUpper = i + 1 < chars.count && chars[i + 1].isUppercase
                latin = nextUpper ? latin.uppercased() : String(first).uppercased() + latin.dropFirst()
            }
            out += latin
        }
        return out
    }
}
