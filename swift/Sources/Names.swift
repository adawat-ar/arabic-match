/// مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed
///
/// نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
/// الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
/// أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
enum Names {
    /// الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
    private static let consonants: [String: Set<Scalar>] = [
        "b": "ب", "p": "ب", "t": "تطة", "th": "ثذظت", "j": "ج", "dj": "ج", "g": "جقغك", "h": "حهة", "kh": "خ",
        "d": "دض", "dh": "ذضظ", "r": "ر", "z": "زذظ", "s": "سصث", "sh": "ش", "ch": "ش", "gh": "غ", "f": "ف",
        "v": "ف", "ph": "ف", "q": "قك", "k": "كق", "c": "كقس", "l": "ل", "m": "م", "n": "ن", "w": "و", "y": "ي",
        "2": "ء", "3": "ع", "5": "خ", "6": "ط", "7": "ح", "8": "ق", "9": "ص",
    ].mapValues { Set(($0 as String).unicodeScalars) }

    private static let vowels: [String: Scalar] = [
        "a": "a", "e": "i", "i": "i", "o": "u", "u": "u",
        "aa": "a", "ee": "i", "ii": "i", "ei": "i", "ai": "i", "ay": "i", "ie": "i", "ey": "i",
        "oo": "u", "ou": "u", "uu": "u", "oe": "u",
    ]
    private static let diphthongs: Set = ["ai", "ei", "ay", "ey", "ie", "oe"]
    private static let digraphs: Set = ["kh", "gh", "sh", "th", "dh"]
    /// الأطول أول: "أبو" قبل "أ"
    private static let compoundHeads = ["عبد", "ابو", "أبو", "ابي", "أبي", "ام", "أم", ""].map(\.scalars)
    private static let servantHead = "عبد".scalars
    private static let sunLetters = Set("تثدذرزسشصضطظلن".unicodeScalars)
    private static let glottals = Set("عءأإآئؤ".unicodeScalars)
    private static let initials = Set("عءأإآ".unicodeScalars)

    static let sameName = 0.6

    private enum LatinKind { case consonant, vowel, glottal, other }

    private struct Latin {
        var text: String
        var kind: LatinKind
        /// تكلفة حذفه إذا ما يقابله شي في الاسم الثاني
        var drop: Double
        /// "ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد
        var strongU = false
        /// "e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
        var weakE = false
    }

    private enum ArabicKind { case consonant, glottal, long, taMarbuta, articleAlef, articleLam }

    private struct ArabicUnit {
        var letter: Scalar
        var kind: ArabicKind
        var drop: Double
        /// أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
        var servant = false
    }

    static func distance(latin: String, arabic: String) -> Double {
        let units = arabicUnits(arabic)
        let words = latinWords(latin)
        var best = Double.infinity
        for split in [false, true] {
            for apart in [false, true] {
                best = min(best, align(latinUnits(words, split: split, apart: apart), units))
            }
        }
        return best
    }

    private static func latinWords(_ text: String) -> [[UInt8]] {
        var words: [[UInt8]] = [[]]
        for scalar in text.unicodeScalars {
            for c in scalar.properties.lowercaseMapping.unicodeScalars {
                switch c {
                case "a"..."z", "0"..."9", "'":
                    let byte = UInt8(c.value)
                    if c == "y" && words[words.count - 1].last == byte { continue }  // Sayyid ← Sayid
                    words[words.count - 1].append(byte)
                case "’": words[words.count - 1].append(UInt8(ascii: "'"))
                default: words.append([])
                }
            }
        }
        return words
    }

    private static func latinUnits(_ words: [[UInt8]], split: Bool, apart: Bool) -> [Latin] {
        var units: [Latin] = []
        for word in words where !word.isEmpty {
            for u in latinWord(word, split: split, apart: apart) {
                // Abdur Rahman ← Abdurahman
                if units.last?.text != u.text || consonants[u.text] == nil { units.append(u) }
            }
        }
        return units
    }

    /// split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
    private static func latinWord(_ s: [UInt8], split: Bool, apart: Bool) -> [Latin] {
        var units: [Latin] = []
        var i = 0
        while i < s.count {
            var u = String(decoding: s[i..<min(i + 2, s.count)], as: UTF8.self)
            if (consonants[u] == nil && vowels[u] == nil) || (apart && digraphs.contains(u)) { u = String(u.prefix(1)) }
            i += u.utf8.count
            if split && diphthongs.contains(u) {
                // Ismail: "ai" ممكن تكون حرفين (ا ، ي). وحرف منها ما يقابله شي: Hussein ≠ حسن
                units.append(Latin(text: String(u.prefix(1)), kind: .vowel, drop: 0.5))
                units.append(Latin(text: u.hasSuffix("y") ? "i" : String(u.suffix(1)), kind: .vowel, drop: 0.5))
            } else if consonants[u] != nil {
                if units.last?.text != u { units.append(Latin(text: u, kind: .consonant, drop: 1)) }  // mm ← m
            } else if vowels[u] != nil {
                units.append(Latin(text: u, kind: .vowel, drop: u.utf8.count == 1 ? 0 : 1))
            } else {
                units.append(Latin(text: u, kind: u == "'" ? .glottal : .other, drop: u == "'" ? 0 : 1))
            }
        }
        return markWritten(units)
    }

    /// حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
    /// - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
    /// - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
    /// - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
    /// - "i" قبل "a" في آخرها: Nadia ≠ ندى
    private static func markWritten(_ units: [Latin]) -> [Latin] {
        let end = units.count - 1
        let vowelAt = units.indices.filter { units[$0].kind == .vowel }
        let earlier = vowelAt.count > 1 ? units[vowelAt[vowelAt.count - 2]].text : ""
        func isU(_ u: String) -> Bool { vowels[u] == "u" }
        var out = units
        for i in units.indices {
            let u = units[i].text
            let before = i > 0 ? units[i - 1].text : ""
            // حرف العلة الأخير في الكلمة وبعده حرف واحد
            let closing = i == vowelAt.last && i == end - 1
            if units[i].kind == .vowel && units[i].drop == 0 {
                let first = vowelAt[0]
                let inside = u == "a" && i > 1 && i < end
                var written = i == 0
                written = written || (i == end && u != "e" && !(before == "h" && u == "a"))  // Taha = طه
                written = written || (isU(u) && closing && !earlier.isEmpty && !isU(earlier))
                written = written || (inside && before == "y" && (first == i || first == i - 2))  // Zyad ، Ziyad
                written = written || (inside && before == "i" && first == i - 1)  // Ziad
                written = written || (u == "i" && i == end - 1 && units[end].text == "a")
                if written { out[i].drop = 0.7 }
            }
            if u == "h" && i == end { out[i].drop = 0.5 }  // Fatimah
            if u == "w" && i < end && isU(units[i + 1].text) { out[i].drop = 0.3 }  // Dawood = داود
            out[i].strongU = isU(u) && closing && i > 1
            out[i].weakE = u == "e" && closing && earlier == "a" && before != "a"
        }
        return out
    }

    private static func arabicUnits(_ text: String) -> [ArabicUnit] {
        var words: [Scalars] = [[]]
        for c in text.unicodeScalars {
            switch c.value {
            case 0x0640, 0x06DD, 0x06DE, 0x06E9: continue
            case _ where Letters.isDiacritic(c): continue
            case 0x0621...0x064A: words[words.count - 1].append(c)
            default: words.append([])
            }
        }
        var all: [ArabicUnit] = []
        var previous = Scalars()
        for word in words where !word.isEmpty {
            var start = 0
            var servant = false
            // "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
            if let head = compoundHeads.first(where: { word.count >= $0.count + 4 && word.starts(with: $0 + Letters.al) }) {
                servant = (head.isEmpty ? previous : head) == servantHead
                for c in head { all.append(arabicUnit(c, first: all.isEmpty, last: false, afterAl: false)) }
                all.append(ArabicUnit(letter: "ا", kind: .articleAlef, drop: 0))
                all.append(ArabicUnit(letter: "ل", kind: .articleLam, drop: 0, servant: servant))
                start = head.count + 2
            }
            for i in start..<word.count {
                var u = arabicUnit(word[i], first: i == start, last: i == word.count - 1, afterAl: start > 0)
                u.servant = servant
                // حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
                if i == start && i + 1 < word.count && initials.contains(word[i]) {
                    let next = word[i + 1]
                    if next == "و" || next == "ي" || (next == "ا" && word.last != "ي") { u.drop = 0.3 }
                }
                all.append(u)
            }
            previous = word
        }
        // الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
        var units: [ArabicUnit] = []
        for (i, u) in all.enumerated() {
            if i > 0, all[i - 1].letter == u.letter, all[i - 1].kind != .articleLam, u.kind != .long, u.kind != .articleLam {
                continue
            }
            units.append(u)
        }
        // لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
        for i in units.indices where units[i].kind == .articleLam && !units[i].servant {
            let sun = i + 1 < units.count && sunLetters.contains(units[i + 1].letter)
            units[i].drop = sun ? 0 : 1
        }
        return units
    }

    private static func arabicUnit(_ c: Scalar, first: Bool, last: Bool, afterAl: Bool) -> ArabicUnit {
        if glottals.contains(c) || (c == "ا" && first && !afterAl) {
            return ArabicUnit(letter: c, kind: .glottal, drop: first ? 0.7 : 0.3)  // علي ≠ عالي ، بس Ismail = إسماعيل
        }
        switch c {
        case "ا", "ى", "و", "ي": return ArabicUnit(letter: c, kind: .long, drop: 1)
        case "ة": return ArabicUnit(letter: c, kind: .taMarbuta, drop: 1)
        default: return ArabicUnit(letter: c, kind: .consonant, drop: c == "ه" && last ? 0.5 : 1)
        }
    }

    private static func substitute(_ l: Latin, _ a: ArabicUnit) -> Double {
        switch l.kind {
        case .consonant: return consonants[l.text]!.contains(a.letter) ? 0 : 1
        case .glottal: return a.kind == .glottal ? 0 : 1
        case .other: return 1
        case .vowel:
            let v = vowels[l.text]!
            switch a.kind {
            case .glottal: return l.strongU && a.letter != "ؤ" ? 0.7 : 0
            case .articleAlef: return 0
            case .long:
                if a.letter == "ي" && l.weakE && !a.servant { return 0.7 }
                return v == (a.letter == "و" ? "u" : a.letter == "ي" ? "i" : "a") ? 0 : 1
            default:
                // الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
                let ending = a.kind == .taMarbuta || (a.letter == "ه" && a.drop == 0.5)
                return ending && (v == "a" || l.text == "e") ? 0 : 1
            }
        }
    }

    private static func align(_ latin: [Latin], _ arabic: [ArabicUnit]) -> Double {
        if latin.isEmpty || arabic.isEmpty { return .infinity }
        var prev = [Double](repeating: 0, count: arabic.count + 1)
        var cur = prev
        for (j, a) in arabic.enumerated() {
            prev[j + 1] = prev[j] + a.drop
            // "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
            if a.kind == .articleLam { prev[j + 1] = min(prev[j + 1], prev[j - 1]) }
        }
        for l in latin {
            cur[0] = prev[0] + l.drop
            for (j, a) in arabic.enumerated() {
                var d = min(prev[j + 1] + l.drop, cur[j] + a.drop, prev[j] + substitute(l, a))
                if a.kind == .articleLam { d = min(d, cur[j - 1]) }
                cur[j + 1] = d
            }
            swap(&prev, &cur)
        }
        return Double(Int(prev[arabic.count] * 10 + 0.5)) / 10 // بدون rounded عشان ما نحتاج Foundation على لينكس
    }
}

extension Arabic {
    /// How far a name in Latin letters is from a name in Arabic letters. 0 means the same name.
    public static func translitDistance(_ latin: String, _ arabic: String) -> Double {
        Names.distance(latin: latin, arabic: arabic)
    }

    /// Whether a Latin spelling and an Arabic name are the same: `Mohammed` and `محمد`.
    public static func isSameName(_ latin: String, _ arabic: String, threshold: Double = 0.6) -> Bool {
        translitDistance(latin, arabic) <= threshold
    }
}
