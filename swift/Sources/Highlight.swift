/// A piece of a highlighted text.
public struct HighlightPart: Equatable, Sendable {
    /// Exactly as in the original text.
    public let text: String
    /// Whether this piece is the match.
    public let isMatch: Bool
}

extension Arabic {
    private static let charOptions: NormalizeOptions = {
        var o = NormalizeOptions()
        o.punctuation = false
        o.spaces = false
        return o
    }()

    /// Finds the query inside a text, even with diacritics or spelling mistakes,
    /// and returns the text in parts. The original text is not changed.
    /// - Parameter fuzzy: Accept spelling mistakes.
    public static func highlight(
        _ text: String, _ query: String, fuzzy: Bool = true, options: MatchOptions = MatchOptions()
    ) -> [HighlightPart] {
        let src = text.scalars
        if src.isEmpty { return [] }
        // تطبيع كل حرف لحاله (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
        func charKey(_ c: Scalar) -> Scalars { normalize([c], charOptions, article: false) }
        let q = clean(query.unicodeScalars.flatMap(charKey), punctuation: false, spaces: true)
        if q.isEmpty { return [HighlightPart(text: text, isMatch: false)] }

        // النص بعد التطبيع، ومع كل حرف مكانه في الأصل
        let keys = src.map(charKey)
        var flat = Scalars()
        var place: [Int] = []
        for (i, key) in keys.enumerated() {
            flat.append(contentsOf: key)
            place.append(contentsOf: repeatElement(i, count: key.count))
        }
        // 1) تطابق مباشر بعد التطبيع
        var spans: [Range<Int>] = []
        if q.count <= flat.count {
            for at in 0...(flat.count - q.count) where flat[at...].starts(with: q) {
                spans.append(place[at]..<(place[at + q.count - 1] + 1))
            }
        }
        // 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
        if fuzzy {
            let exact = spans
            var matching = options
            matching.keyboard = false
            let words = wordSpans(src)
            let count = q.filter { $0 == " " }.count + 1
            for w in words.indices where w + count <= words.count {
                let span = words[w].lowerBound..<words[w + count - 1].upperBound
                if exact.contains(where: { $0.overlaps(span) }) { continue }  // فيها تطابق مباشر: نكتفي فيه
                if isMatch(String(src[span]), query, options: matching) { spans.append(span) }
            }
        }
        if spans.isEmpty { return [HighlightPart(text: text, isMatch: false)] }

        // نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
        var merged: [Range<Int>] = []
        for span in spans.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            var end = span.upperBound
            while end < src.count && keys[end].isEmpty && Letters.isWord(src[end]) { end += 1 }
            if let last = merged.last, span.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, end)
            } else {
                merged.append(span.lowerBound..<end)
            }
        }
        var parts: [HighlightPart] = []
        var pos = 0
        for span in merged {
            if span.lowerBound > pos { parts.append(HighlightPart(text: String(src[pos..<span.lowerBound]), isMatch: false)) }
            parts.append(HighlightPart(text: String(src[span]), isMatch: true))
            pos = span.upperBound
        }
        if pos < src.count { parts.append(HighlightPart(text: String(src[pos...]), isMatch: false)) }
        return parts
    }

    /// Returns the text as escaped HTML with the match inside `<mark>`.
    public static func highlightHTML(
        _ text: String, _ query: String, tag: String = "mark", fuzzy: Bool = true, options: MatchOptions = MatchOptions()
    ) -> String {
        var out = ""
        for part in highlight(text, query, fuzzy: fuzzy, options: options) {
            if part.isMatch { out += "<\(tag)>" }
            for c in part.text.unicodeScalars {
                switch c {
                case "&": out += "&amp;"
                case "<": out += "&lt;"
                case ">": out += "&gt;"
                case "\"": out += "&quot;"
                case "'": out += "&#39;"
                default: out.unicodeScalars.append(c)
                }
            }
            if part.isMatch { out += "</\(tag)>" }
        }
        return out
    }

    private static func wordSpans(_ s: Scalars) -> [Range<Int>] {
        var words: [Range<Int>] = []
        var i = 0
        while i < s.count {
            var j = i
            while j < s.count && Letters.isWord(s[j]) { j += 1 }
            if j > i { words.append(i..<j) }
            i = max(j, i + 1)
        }
        return words
    }
}
