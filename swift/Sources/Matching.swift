/// How to match. The default is recommended for general text.
public struct MatchOptions: Sendable {
    /// A strict mode for people's names. It accepts spelling variants and Latin
    /// spellings, but rejects similar names such as `محمد` and `محمود`.
    public var names = false
    /// The number of mistakes allowed for a word of the given length.
    public var tolerance: @Sendable (Int) -> Double = { Arabic.defaultTolerance($0) }
    /// Generic words, such as `مدينة`, that `findBest` does not accept on their
    /// own unless they are the whole name.
    public var ignoreAlone: [String] = []
    /// Let `findBest` return a result when two items match equally well.
    public var allowTies = false
    /// Also try the query as if it was typed with the wrong keyboard layout.
    public var keyboard = true
    /// Also try the query without letters before "ال": `بالرياض`. `nil` means
    /// on, except with ``names``.
    public var prefixes: Bool?
    /// Also try the query without a leading و ب ل ف: `وجدة`.
    public var conjunctions = false
    /// The normalization applied before comparing.
    public var normalize = NormalizeOptions()

    public init() {}

    /// The strict mode for people's names.
    public static var names: MatchOptions {
        var options = MatchOptions()
        options.names = true
        return options
    }
}

/// How a match was found.
public enum MatchVia: String, Sendable {
    /// The text itself.
    case text
    /// After removing letters before the word: `بالرياض`.
    case prefix
    /// After fixing the keyboard layout.
    case keyboard
    /// An Arabic name against a Latin one.
    case transliteration
}

/// One result.
public struct Match<Item> {
    /// The text of the item.
    public let value: String
    /// The original item.
    public let item: Item
    /// The position of the item in the list.
    public let index: Int
    /// 0 is an exact match, and lower is better.
    public let score: Double
    /// How the match was found.
    public let via: MatchVia

    /// Whether the texts are equal after normalization.
    public var isExact: Bool { score == 0 }
}

extension Match: Sendable where Item: Sendable {}
extension Match: Equatable where Item: Equatable {}

/// How ``Arabic/distance(_:_:mode:)`` counts mistakes.
public enum DistanceMode: Sendable {
    /// The ordinary Levenshtein distance.
    case plain
    /// A similar letter, a missing "ء" or a doubled letter (`جددة`) counts as
    /// half a mistake, and swapping two neighbors (`الرايض`) counts as one.
    case confusable
    /// Any change other than a similar letter or "ء" counts as 10, which means a different name.
    case names
}

extension Arabic {
    /// The number of spelling mistakes allowed for a word length.
    public static func defaultTolerance(_ length: Int) -> Double {
        length <= 3 ? 0 : length <= 6 ? 1 : 2
    }

    /// Whether two texts are the same, allowing for spelling mistakes.
    public static func isMatch(_ a: String, _ b: String, options: MatchOptions = MatchOptions()) -> Bool {
        findBest(a, in: [b], options: options) != nil
    }

    /// Returns the closest text in a list, or `nil` when nothing is close enough
    /// or two items match equally well.
    public static func findBest(
        _ query: String, in items: some Sequence<String>, options: MatchOptions = MatchOptions()
    ) -> Match<String>? {
        findBest(query, in: items, by: { $0 }, options: options)
    }

    /// Returns the closest item in a list, or `nil` when nothing is close enough
    /// or two items match equally well.
    /// - Parameters:
    ///   - value: The text to compare, such as `\.name`.
    ///   - aliases: Other names that also count for an item.
    public static func findBest<Items: Sequence>(
        _ query: String, in items: Items, by value: (Items.Element) -> String,
        aliases: (Items.Element) -> [String] = { _ in [] }, options: MatchOptions = MatchOptions()
    ) -> Match<Items.Element>? {
        let matcher = Matcher(query, options)
        guard matcher.base.scalars.count >= 2 else { return nil }
        let hits = matcher.hits(items, value, aliases, searching: false)
        guard var best = hits.first else { return nil }
        for hit in hits where hit.rank < best.rank { best = hit }
        let match = best.match
        if match.score > 0 {
            if options.ignoreAlone.contains(where: { matcher.norm($0.scalars) == matcher.base.scalars }) { return nil }
            if !options.allowTies
                && hits.contains(where: { $0.match.index != match.index && $0.match.score == match.score })
            {
                return nil
            }
        }
        return match
    }

    /// Filters a list of texts by a query and sorts it from the closest to the furthest.
    public static func search(
        _ query: String, in items: some Sequence<String>, options: MatchOptions = MatchOptions()
    ) -> [Match<String>] {
        search(query, in: items, by: { $0 }, options: options)
    }

    /// Filters a list by a query and sorts it from the closest to the furthest.
    /// - Parameters:
    ///   - value: The text to search, such as `\.name`.
    ///   - aliases: Other names that also count for an item.
    public static func search<Items: Sequence>(
        _ query: String, in items: Items, by value: (Items.Element) -> String,
        aliases: (Items.Element) -> [String] = { _ in [] }, options: MatchOptions = MatchOptions()
    ) -> [Match<Items.Element>] {
        let matcher = Matcher(query, options)
        guard !matcher.base.scalars.isEmpty else { return [] }
        return matcher.hits(items, value, aliases, searching: true)
            // عند التساوي: الأقرب في الطول
            .sorted { ($0.rank, $0.gap, $0.match.index) < ($1.rank, $1.gap, $1.match.index) }
            .map(\.match)
    }

    /// Whether two letters are often mixed up, such as `ض` and `ظ`.
    public static func areConfusable(_ a: Unicode.Scalar, _ b: Unicode.Scalar) -> Bool {
        Letters.areConfusable(a, b)
    }

    /// Counts the edits between two texts.
    public static func distance(_ a: String, _ b: String, mode: DistanceMode = .plain) -> Double {
        editDistance(a.scalars, b.scalars, names: mode == .names, weighted: mode != .plain, limit: .infinity)
    }

    /// How alike two texts are after normalization, from 0 to 1.
    public static func similarity(_ a: String, _ b: String, options: NormalizeOptions = NormalizeOptions()) -> Double {
        let article = options.article ?? true
        let x = normalize(a.scalars, options, article: article).filter { $0 != " " }
        let y = normalize(b.scalars, options, article: article).filter { $0 != " " }
        let length = max(x.count, y.count)
        if length == 0 { return 1 }
        return 1 - editDistance(x, y, names: false, weighted: true, limit: .infinity) / Double(length)
    }

    /// limit: إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع infinity
    static func editDistance(_ a: Scalars, _ b: Scalars, names: Bool, weighted: Bool, limit: Double) -> Double {
        let hard: Double = names ? 10 : 1
        let typing = weighted && !names  // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
        // تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
        func costs(_ s: Scalars) -> [Double] {
            s.indices.map { (weighted && s[$0] == "ء") || (typing && $0 > 0 && s[$0] == s[$0 - 1]) ? 0.5 : hard }
        }
        let wa = costs(a)
        let wb = costs(b)
        var before = [Double](repeating: 0, count: b.count + 1)
        var prev = before
        var cur = before
        for j in b.indices { prev[j + 1] = prev[j] + wb[j] }
        var low = 0.0
        for (i, x) in a.enumerated() {
            cur[0] = prev[0] + wa[i]
            var rowMin = cur[0]
            for (j, y) in b.enumerated() {
                var d = prev[j]
                if x != y {
                    d += weighted && Letters.areConfusable(x, y) ? 0.5 : hard
                    if typing && i > 0 && j > 0 && x == b[j - 1] && y == a[i - 1] { d = min(d, before[j - 1] + 1) }
                }
                d = min(d, prev[j + 1] + wa[i], cur[j] + wb[j])
                cur[j + 1] = d
                rowMin = min(rowMin, d)
            }
            if rowMin > limit && low > limit { return .infinity }
            low = rowMin
            swap(&before, &prev)
            swap(&prev, &cur)
        }
        return prev[b.count]
    }
}

/// كلمة أو جملة بعد التطبيع، مع اللي نحتاجه في المقارنة
struct Phrase {
    let scalars: Scalars
    /// الطول بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
    let core: Int

    init(_ s: Scalars) {
        scalars = s
        var core = s.count
        if s.count > 3 {
            for i in 0..<(s.count - 3)
            where s[i] == "ا" && s[i + 1] == "ل" && (i == 0 || s[i - 1] == " ")
                && !Letters.isSpace(s[i + 2]) && !Letters.isSpace(s[i + 3])
            {
                core -= 2
            }
        }
        self.core = core
    }

    private static let heads = ["عبد", "ابو", "ابي", "ام"].map(\.scalars)

    /// الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
    static func compact(_ text: Scalars) -> Phrase {
        let s = text.filter { $0 != " " }
        guard contains(s, Letters.al) else { return Phrase(s) }
        var out = Scalars()
        var i = 0
        while i < s.count {
            if let head = heads.first(where: { s[i...].starts(with: $0 + Letters.al) }) {
                out.append(contentsOf: head)
                i += head.count + 2
            } else {
                out.append(s[i])
                i += 1
            }
        }
        return Phrase(out)
    }

    static func contains(_ s: Scalars, _ part: Scalars) -> Bool {
        if part.isEmpty { return true }
        if part.count > s.count { return false }
        return (0...(s.count - part.count)).contains { s[$0] == part[0] && s[$0...].starts(with: part) }
    }

    static func containsWord(_ s: Scalars, _ word: Scalars) -> Bool {
        word.count <= s.count && contains([" "] + s + [" "], [" "] + word + [" "])
    }
}

/// يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة
struct Matcher {
    struct Hit<Item> {
        var match: Match<Item>
        /// نرتّب عليه
        var rank: Double
        var gap: Int
    }

    private struct Variant {
        let whole: Phrase
        let compact: Phrase
        let tokens: [Phrase]
        let penalty: Double
        let via: MatchVia

        init(_ text: Scalars, _ penalty: Double, _ via: MatchVia) {
            whole = Phrase(text)
            compact = Phrase.compact(text)
            tokens = text.split(separator: " ").filter { $0.count >= 3 }.map { Phrase(Array($0)) }
            self.penalty = penalty
            self.via = via
        }
    }

    /// اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
    private static let partPenalty = 4.5

    private let query: String
    private let options: MatchOptions
    private let latin: Bool
    private let arabic: Bool
    private var variants: [Variant] = []
    private var length = 0

    /// الإجابة بعد التطبيع
    var base: Phrase { variants[0].whole }

    init(_ query: String, _ options: MatchOptions) {
        self.query = query
        self.options = options
        let hasLatin = Letters.hasLatin(query)
        let hasArabic = Letters.hasArabic(query)
        latin = hasLatin && !hasArabic
        arabic = hasArabic && !hasLatin
        let s = query.scalars
        let base = norm(s)
        variants.append(Variant(base, 0, .text))
        add(norm(s, article: false), 0, .text)  // نقارن كمان مع "ال" (المانيا = ألمانيا)
        length = variants[variants.count - 1].whole.scalars.count
        if options.prefixes ?? !options.names {
            add(Self.strip(base, Self.articlePrefix), 1, .prefix)
            // و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
            if options.conjunctions { add(Self.strip(base, Self.conjunction), 1, .prefix) }
        }
        if options.keyboard && (latin || arabic) { add(norm(Arabic.fixKeyboard(query).scalars), 1, .keyboard) }
    }

    func norm(_ s: Scalars, article: Bool = true) -> Scalars {
        Arabic.normalize(s, options.normalize, article: article && (options.normalize.article ?? true))
    }

    private mutating func add(_ text: Scalars, _ penalty: Double, _ via: MatchVia) {
        if text.count >= 2 && !variants.contains(where: { $0.whole.scalars == text }) {
            variants.append(Variant(text, penalty, via))
        }
    }

    /// حروف قبل "ال": بالرياض، والرياض، للمدرسة
    private static func articlePrefix(_ s: ArraySlice<Scalar>) -> Int {
        guard let first = s.first else { return 0 }
        if first == "و" || first == "ف" || first == "ب" || first == "ك" {
            return s.dropFirst().starts(with: Letters.al) ? 3 : 0
        }
        return first == "ل" && s.dropFirst().first == "ل" ? 2 : 0
    }

    private static func conjunction(_ s: ArraySlice<Scalar>) -> Int {
        s.first == "و" || s.first == "ب" || s.first == "ل" || s.first == "ف" ? 1 : 0
    }

    /// يحذف البادئة من أول كل كلمة إذا باقي بعدها 3 حروف على الأقل
    private static func strip(_ s: Scalars, _ prefix: (ArraySlice<Scalar>) -> Int) -> Scalars {
        var out = Scalars()
        var i = 0
        while i < s.count {
            if i == 0 || Letters.isSpace(s[i - 1]) {
                let n = prefix(s[i...])
                if n > 0 && i + n + 3 <= s.count && !s[(i + n)..<(i + n + 3)].contains(where: Letters.isSpace) { i += n }
            }
            out.append(s[i])
            i += 1
        }
        return out
    }

    func hits<Items: Sequence>(
        _ items: Items, _ value: (Items.Element) -> String, _ aliases: (Items.Element) -> [String], searching: Bool
    ) -> [Hit<Items.Element>] {
        var hits: [Hit<Items.Element>] = []
        for (index, item) in items.enumerated() {
            let text = value(item)
            let names = ([text] + aliases(item)).filter { !$0.isEmpty }
            let (score, rank, via, gap) = self.score(names, searching)
            if score < .infinity {
                hits.append(
                    Hit(match: Match(value: text, item: item, index: index, score: score, via: via), rank: rank, gap: gap))
            }
        }
        return hits
    }

    private func score(_ names: [String], _ searching: Bool) -> (Double, Double, MatchVia, Int) {
        var best = Double.infinity
        var bestRank = Double.infinity
        var via = MatchVia.text
        var gap = Int.max
        let forms = names.map(\.scalars)
        var keys: [Scalars] = []
        for article in [true, false] {
            for form in forms {
                let key = norm(form, article: article)
                if !keys.contains(key) { keys.append(key) }
            }
        }
        for text in keys {
            let key = Phrase(text)
            let compact = Phrase.compact(text)
            gap = min(gap, abs(text.count - length))
            for v in variants {
                var (d, part) = pair(v, key, compact, searching)
                if searching && d == .infinity && !v.whole.scalars.isEmpty && text.starts(with: v.whole.scalars) {
                    d = 2  // بداية الكلمة تكفي في البحث
                }
                d += v.penalty
                let rank = d + (part ? Self.partPenalty : 0)
                if rank < bestRank { (best, bestRank, via) = (d, rank, v.via) }
            }
        }
        if options.names {
            let d = transliterated(names)
            if d < bestRank { (best, bestRank, via) = (d, d, .transliteration) }
        }
        return (best, bestRank, via, gap)
    }

    /// درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة:
    /// 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
    /// 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، infinity ما فيه تطابق
    private func pair(_ v: Variant, _ key: Phrase, _ compact: Phrase, _ searching: Bool) -> (Double, Bool) {
        let n = v.whole.scalars
        let m = key.scalars
        if n == m || v.compact.scalars == compact.scalars { return (0, false) }
        // "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
        let part = Double(compact.scalars.count) < Double(v.compact.scalars.count) * 0.6
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        let inside = options.names ? m.count >= 3 && Phrase.containsWord(n, m) : m.count >= 4 && Phrase.contains(n, m)
        if inside || (m.count >= 3 && v.tokens.contains { $0.scalars == m }) { return (1, part) }
        if n.count >= 4 && Phrase.containsWord(m, n) { return (2, false) }
        var best = (Double.infinity, false)
        if v.compact.scalars.count >= 3 && compact.scalars.count >= 3 { best.0 = near(v.compact, compact, loose: searching) }
        if m.count >= 3 {
            for t in v.tokens where t.scalars != n {
                let d = near(t, key, loose: false)
                if d < best.0 { best = (d, part) }
            }
        }
        return best
    }

    /// loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
    private func near(_ a: Phrase, _ b: Phrase, loose: Bool) -> Double {
        let shortest = min(a.core, b.core)
        var limit: Double
        if options.names {
            limit = shortest <= 6 ? 0.5 : 1  // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
        } else {
            let (x, y) = (options.tolerance(a.core), options.tolerance(b.core))
            limit = loose ? max(x, y) : min(x, y)
            if limit == 0 && shortest >= 3 { limit = 0.5 }  // الكلمات القصيرة تقبل حرف شبيه واحد بس
        }
        // فرق الطول لحاله يتعدّى المسموح
        if Double(abs(a.scalars.count - b.scalars.count)) * 0.5 > limit { return .infinity }
        let d = Arabic.editDistance(a.scalars, b.scalars, names: options.names, weighted: true, limit: limit)
        return d <= limit ? 3 + d : .infinity
    }

    /// اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
    private func transliterated(_ names: [String]) -> Double {
        var best = Double.infinity
        for name in names {
            let hasArabic = Letters.hasArabic(name)
            let hasLatin = Letters.hasLatin(name)
            var d = Double.infinity
            if latin && hasArabic && !hasLatin {
                d = Names.distance(latin: query, arabic: name)
            } else if arabic && hasLatin && !hasArabic {
                d = Names.distance(latin: name, arabic: query)
            }
            if d <= Names.sameName { best = min(best, 3 + d) }
        }
        return best
    }
}
