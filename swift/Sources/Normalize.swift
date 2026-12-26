/// Which normalization steps to apply. Every step is on by default, except
/// removing the definite article.
public struct NormalizeOptions: Sendable {
    /// Remove diacritics: `مُحَمَّد` becomes `محمد`.
    public var diacritics = true
    /// Remove elongation: `مـــرحبا` becomes `مرحبا`.
    public var tatweel = true
    /// `أ إ آ ٱ` become `ا`.
    public var alef = true
    /// `ة` becomes `ه`.
    public var taMarbuta = true
    /// `ى` becomes `ي`.
    public var alefMaqsura = true
    /// `ؤ` becomes `و`, and `ئ` becomes `ي`.
    public var hamza = true
    /// Persian letters become Arabic ones.
    public var persian = true
    /// Arabic and Persian digits become 0-9.
    public var digits = true
    /// Remove symbols and punctuation.
    public var punctuation = true
    /// Lowercase Latin letters.
    public var lowercase = true
    /// Collapse and trim spaces.
    public var spaces = true
    /// Remove the definite article "ال" from the start of words. `nil` means
    /// off when normalizing, and on when matching.
    public var article: Bool?
    /// Extra words that start with "ال" as part of the word itself.
    public var keepAl: [String] = []

    public init() {}
}

/// The keyboard layout to convert text to.
public enum KeyboardLanguage: Sendable {
    /// `hgvdhq` becomes `الرياض`.
    case arabic
    /// The opposite direction.
    case english
}

/// Arabic text normalization and fuzzy matching.
///
/// Gives the same results as the JavaScript library
/// [arabic-match](https://github.com/adawat-ar/arabic-match).
public enum Arabic {
    /// Unifies the different ways of writing the same Arabic text, so that
    /// `أحْمَد` and `احمد` become equal.
    public static func normalize(_ text: String, options: NormalizeOptions = NormalizeOptions()) -> String {
        String(normalize(text.scalars, options, article: options.article ?? false))
    }

    static func normalize(_ text: Scalars, _ o: NormalizeOptions, article: Bool) -> Scalars {
        var s = text
        if o.diacritics || o.tatweel {
            s.removeAll { (o.diacritics && Letters.isDiacritic($0)) || (o.tatweel && $0 == "ـ") }
        }
        if article { s = stripArticle(s, keeping: o.keepAl) }
        var out = Scalars()
        out.reserveCapacity(s.count)
        for c in s {
            var c = c
            if o.alef && Letters.isAlef(c) {
                c = "ا"
            } else if o.taMarbuta && c == "ة" {
                c = "ه"
            } else if o.alefMaqsura && c == "ى" {
                c = "ي"
            } else if o.hamza && c == "ؤ" {
                c = "و"
            } else if o.hamza && c == "ئ" {
                c = "ي"
            } else if o.persian && (c.value == 0x06A9 || c.value == 0x06AF) {
                c = "ك"
            } else if o.persian && (c.value == 0x06CC || c.value == 0x06CD || c.value == 0x06D0) {
                c = "ي"
            } else if o.digits {
                c = Letters.westernDigit(c)
            }
            if !o.lowercase {
                out.append(c)
            } else if c.isASCII {
                out.append(Letters.asciiLowercase(c))
            } else {
                out.append(contentsOf: c.properties.lowercaseMapping.unicodeScalars)
            }
        }
        return o.punctuation || o.spaces ? clean(out, punctuation: o.punctuation, spaces: o.spaces) : out
    }

    static func clean(_ s: Scalars, punctuation: Bool, spaces: Bool) -> Scalars {
        var out = Scalars()
        out.reserveCapacity(s.count)
        for c in s {
            let space = Letters.isSpace(c)
            let symbol = punctuation && !space && !Letters.isWord(c)
            if spaces && (space || symbol) {
                if let last = out.last, last != " " { out.append(" ") }
            } else {
                out.append(symbol ? " " : c)
            }
        }
        if spaces && out.last == " " { out.removeLast() }
        return out
    }

    /// يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم
    private static func stripArticle(_ s: Scalars, keeping extra: [String]) -> Scalars {
        var out = Scalars()
        out.reserveCapacity(s.count)
        var i = 0
        while i < s.count {
            var j = i
            while j < s.count && Letters.isLetterOrMark(s[j]) { j += 1 }
            if j == i {
                out.append(s[i])
                i += 1
                continue
            }
            let word = s[i..<j]
            out.append(contentsOf: isArticle(word, extra) ? word.dropFirst(2) : word)
            i = j
        }
        return out
    }

    private static func isArticle(_ word: ArraySlice<Scalar>, _ extra: [String]) -> Bool {
        guard word.starts(with: Letters.al) else { return false }
        let bare = word.filter { !Letters.isMark($0) }.map(Letters.light)
        return bare.count >= 4 && !Letters.keepAl.contains(bare)
            && !extra.contains { $0.unicodeScalars.map(Letters.light) == bare }
    }

    /// Removes only the diacritics: `مُحَمَّد` becomes `محمد`.
    public static func removeDiacritics(_ text: String) -> String {
        String(text.unicodeScalars.filter { !Letters.isDiacritic($0) } as Scalars)
    }

    /// Removes only the elongation: `مـــرحبا` becomes `مرحبا`.
    public static func removeTatweel(_ text: String) -> String {
        String(text.unicodeScalars.filter { $0 != "ـ" } as Scalars)
    }

    /// Converts Arabic and Persian digits to Western ones: `٢٠٢٦` becomes `2026`.
    public static func normalizeDigits(_ text: String) -> String {
        betweenDigits(text.unicodeScalars.map(Letters.westernDigit), zero: "0", ["٫": ".", "٬": ","])
    }

    /// Converts Western digits to Arabic ones: `2026` becomes `٢٠٢٦`.
    /// - Parameters:
    ///   - persian: Use Persian digits: `۲۰۲۶`.
    ///   - separators: Also convert the decimal and thousands separators between digits.
    public static func toArabicDigits(_ text: String, persian: Bool = false, separators: Bool = false) -> String {
        let digits = persian ? Letters.persianDigits : Letters.arabicDigits
        let s = text.unicodeScalars.map { ("0"..."9").contains($0) ? digits[Int($0.value - 48)] : $0 }
        return separators ? betweenDigits(s, zero: digits[0], [".": "٫", ",": "٬"]) : String(s)
    }

    private static func betweenDigits(_ text: Scalars, zero: Scalar, _ swaps: [Scalar: Scalar]) -> String {
        var s = text
        let digits = zero.value...(zero.value + 9)
        for i in s.indices.dropFirst().dropLast() {
            if let to = swaps[s[i]], digits.contains(s[i - 1].value), digits.contains(s[i + 1].value) { s[i] = to }
        }
        return String(s)
    }

    /// Whether the text contains Arabic letters.
    public static func isArabic(_ text: String) -> Bool {
        text.unicodeScalars.contains {
            (0x0600...0x06FF).contains($0.value) || (0x0750...0x077F).contains($0.value)
                || (0x08A0...0x08FF).contains($0.value)
        }
    }

    /// Repairs text that was typed with the wrong keyboard layout: `hgvdhq` becomes `الرياض`.
    /// - Parameter language: The language that was meant. `nil` works it out from the text.
    public static func fixKeyboard(_ text: String, to language: KeyboardLanguage? = nil) -> String {
        let toEnglish = language.map { $0 == .english } ?? (Letters.hasArabic(text) && !Letters.hasLatin(text))
        let s = text.scalars
        var out = Scalars()
        var i = 0
        while i < s.count {
            defer { i += 1 }
            if !toEnglish {
                let lower = s[i].properties.lowercaseMapping.scalars
                let key = Letters.englishToArabic[s[i]] ?? (lower.count == 1 ? Letters.englishToArabic[lower[0]] : nil)
                out.append(contentsOf: key ?? [s[i]])
            } else if i + 1 < s.count, let en = Letters.arabicToEnglish[[s[i], s[i + 1]]] {  // لا ، لأ ...
                out.append(en)
                i += 1
            } else {
                out.append(Letters.arabicToEnglish[[s[i]]] ?? s[i])
            }
        }
        return String(out)
    }
}
