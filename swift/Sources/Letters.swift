/// نشتغل على رموز Unicode مباشرة، لأن مقارنة النصوص في Swift تعتبر "آ" و"ا" مع مدّة نفس الشي.
typealias Scalar = Unicode.Scalar
typealias Scalars = [Unicode.Scalar]

extension String {
    var scalars: Scalars { Array(unicodeScalars) }

    init(_ scalars: some Sequence<Scalar>) {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        self.init(view)
    }
}

enum Letters {
    static let arabicDigits = "٠١٢٣٤٥٦٧٨٩".scalars
    static let persianDigits = "۰۱۲۳۴۵۶۷۸۹".scalars
    static let al = "ال".scalars

    /// كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة)
    static let keepAl = Set(
        ("المانيا البانيا الف الفين الاف الم الام البوم الماس الاسكا الو "
            + "الان الكتروني الكترونيه الكترونيات الغاء الزامي الزاميه الله").split(separator: " ").map { String($0).scalars })

    /// لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ثم الحرف العربي في نفس المكان.
    /// الترتيب مهم: أول حرف إنجليزي يفوز لما نرجع من العربي.
    static let keyboard: [(Scalar, String)] = [
        ("q", "ض"), ("w", "ص"), ("e", "ث"), ("r", "ق"), ("t", "ف"), ("y", "غ"), ("u", "ع"), ("i", "ه"), ("o", "خ"),
        ("p", "ح"), ("[", "ج"), ("]", "د"), ("a", "ش"), ("s", "س"), ("d", "ي"), ("f", "ب"), ("g", "ل"), ("h", "ا"),
        ("j", "ت"), ("k", "ن"), ("l", "م"), (";", "ك"), ("'", "ط"), ("z", "ئ"), ("x", "ء"), ("c", "ؤ"), ("v", "ر"),
        ("b", "لا"), ("n", "ى"), ("m", "ة"), (",", "و"), (".", "ز"), ("/", "ظ"), ("`", "ذ"), ("H", "أ"), ("Y", "إ"),
        ("N", "آ"), ("G", "لأ"), ("T", "لإ"), ("B", "لآ"), ("?", "؟"), ("K", "،"), ("P", "؛"), ("J", "ـ"),
    ]
    static let englishToArabic = Dictionary(uniqueKeysWithValues: keyboard.map { ($0.0, $0.1.scalars) })
    static let arabicToEnglish = Dictionary(
        keyboard.map { ($0.1.scalars, asciiLowercase($0.0)) }, uniquingKeysWith: { first, _ in first })

    /// حروف تتلخبط في الكتابة واللهجة
    private static let confusable: Set<Scalars> = Set(
        ["ضظ", "ذز", "ذد", "ثس", "ثت", "صس", "طت", "قغ", "حه"].flatMap { [$0.scalars, $0.scalars.reversed()] })

    static func areConfusable(_ a: Scalar, _ b: Scalar) -> Bool {
        // كل الحروف المتشابهة بين الهمزة والياء
        guard (0x0621...0x064A).contains(a.value), (0x0621...0x064A).contains(b.value) else { return false }
        return confusable.contains([a, b])
    }

    static func asciiLowercase(_ c: Scalar) -> Scalar {
        ("A"..."Z").contains(c) ? Scalar(UInt8(c.value + 32)) : c
    }

    /// التشكيل والعلامات القرآنية والألف الخنجرية
    static func isDiacritic(_ c: Scalar) -> Bool {
        switch c.value {
        case 0x0610...0x061A, 0x064B...0x065F, 0x0670, 0x06D6...0x06DC, 0x06DF...0x06E8, 0x06EA...0x06ED: return true
        default: return false
        }
    }

    static func isAlef(_ c: Scalar) -> Bool {
        switch c.value {
        case 0x0623, 0x0625, 0x0622, 0x0671: return true
        default: return false
        }
    }

    static func isSpace(_ c: Scalar) -> Bool {
        c.value == 0xFEFF || (c.value != 0x85 && c.properties.isWhitespace)
    }

    static func isMark(_ c: Scalar) -> Bool {
        if c.isASCII { return false }
        switch c.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: return true
        default: return false
        }
    }

    static func isLetterOrMark(_ c: Scalar) -> Bool {
        if c.isASCII { return ("a"..."z").contains(asciiLowercase(c)) }
        switch c.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
            .nonspacingMark, .spacingMark, .enclosingMark:
            return true
        default: return false
        }
    }

    static func isWord(_ c: Scalar) -> Bool {
        if isLetterOrMark(c) { return true }
        switch c.properties.generalCategory {
        case .decimalNumber, .letterNumber, .otherNumber: return true
        default: return false
        }
    }

    static func hasArabic(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
    }

    static func hasLatin(_ s: String) -> Bool {
        s.unicodeScalars.contains { ("a"..."z").contains(asciiLowercase($0)) }
    }

    static func westernDigit(_ c: Scalar) -> Scalar {
        switch c.value {
        case 0x0660...0x0669: return Scalar(UInt8(c.value - 0x0660 + 48))
        case 0x06F0...0x06F9: return Scalar(UInt8(c.value - 0x06F0 + 48))
        default: return c
        }
    }

    /// توحيد خفيف لمقارنة الكلمات بقائمة ``keepAl``
    static func light(_ c: Scalar) -> Scalar {
        isAlef(c) ? "ا" : c == "ة" ? "ه" : c == "ى" ? "ي" : c
    }
}
