package com.adawatar.arabicmatch

/** جداول الحروف وفحصها */
internal object Letters {
    const val ARABIC_DIGITS = "٠١٢٣٤٥٦٧٨٩"
    const val PERSIAN_DIGITS = "۰۱۲۳۴۵۶۷۸۹"

    /** كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة) */
    val KEEP_AL: Set<String> = (
        "المانيا البانيا الف الفين الاف الم الام البوم الماس الاسكا الو " +
            "الان الكتروني الكترونيه الكترونيات الغاء الزامي الزاميه الله"
        ).split(' ').toSet()

    /** لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ← الحرف العربي في نفس المكان */
    val ENGLISH_TO_ARABIC: Map<Char, String> = linkedMapOf(
        'q' to "ض", 'w' to "ص", 'e' to "ث", 'r' to "ق", 't' to "ف", 'y' to "غ", 'u' to "ع", 'i' to "ه", 'o' to "خ",
        'p' to "ح", '[' to "ج", ']' to "د", 'a' to "ش", 's' to "س", 'd' to "ي", 'f' to "ب", 'g' to "ل", 'h' to "ا",
        'j' to "ت", 'k' to "ن", 'l' to "م", ';' to "ك", '\'' to "ط", 'z' to "ئ", 'x' to "ء", 'c' to "ؤ", 'v' to "ر",
        'b' to "لا", 'n' to "ى", 'm' to "ة", ',' to "و", '.' to "ز", '/' to "ظ", '`' to "ذ", 'H' to "أ", 'Y' to "إ",
        'N' to "آ", 'G' to "لأ", 'T' to "لإ", 'B' to "لآ", '?' to "؟", 'K' to "،", 'P' to "؛", 'J' to "ـ",
    )

    /** أول حرف إنجليزي في الترتيب يفوز */
    val ARABIC_TO_ENGLISH: Map<String, Char> = HashMap<String, Char>().apply {
        for ((en, ar) in ENGLISH_TO_ARABIC) if (ar !in this) put(ar, asciiLowercase(en))
    }

    /** حروف تتلخبط في الكتابة واللهجة */
    private val CONFUSABLE: Set<Int> = HashSet<Int>().apply {
        for (p in listOf("ضظ", "ذز", "ذد", "ثس", "ثت", "صس", "طت", "قغ", "حه")) {
            add(pair(p[0].code, p[1].code))
            add(pair(p[1].code, p[0].code))
        }
    }

    private fun pair(a: Int, b: Int) = (a shl 16) or b

    fun areConfusable(a: Int, b: Int): Boolean =
        a in 0x0621..0x064A && b in 0x0621..0x064A && pair(a, b) in CONFUSABLE

    fun asciiLowercase(c: Char): Char = if (c in 'A'..'Z') c + 32 else c

    /** التشكيل والعلامات القرآنية والألف الخنجرية */
    fun isDiacritic(c: Char): Boolean = when (c.code) {
        in 0x0610..0x061A, in 0x064B..0x065F, 0x0670, in 0x06D6..0x06DC, in 0x06DF..0x06E8, in 0x06EA..0x06ED -> true
        else -> false
    }

    fun isAlef(c: Char): Boolean = when (c.code) {
        0x0623, 0x0625, 0x0622, 0x0671 -> true
        else -> false
    }

    fun isSpace(c: Int): Boolean = when (c) {
        in 0x09..0x0D, 0x20, 0xA0, 0x1680, in 0x2000..0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF -> true
        else -> false
    }

    fun isMark(c: Int): Boolean = when (Character.getType(c).toByte()) {
        Character.NON_SPACING_MARK, Character.COMBINING_SPACING_MARK, Character.ENCLOSING_MARK -> true
        else -> false
    }

    fun isLetterOrMark(c: Int): Boolean = Character.isLetter(c) || isMark(c)

    fun isWord(c: Int): Boolean = isLetterOrMark(c) || when (Character.getType(c).toByte()) {
        Character.DECIMAL_DIGIT_NUMBER, Character.LETTER_NUMBER, Character.OTHER_NUMBER -> true
        else -> false
    }

    fun hasArabic(s: String): Boolean = s.any { it.code in 0x0600..0x06FF }

    fun hasLatin(s: String): Boolean = s.any { asciiLowercase(it) in 'a'..'z' }

    fun westernDigit(c: Char): Char = when (c) {
        in '٠'..'٩' -> '0' + (c - '٠')
        in '۰'..'۹' -> '0' + (c - '۰')
        else -> c
    }

    /** توحيد خفيف لمقارنة الكلمات بقائمة [KEEP_AL] */
    fun light(c: Char): Char = if (isAlef(c)) 'ا' else if (c == 'ة') 'ه' else if (c == 'ى') 'ي' else c

    fun codePoints(s: String): IntArray {
        val out = IntArray(s.codePointCount(0, s.length))
        var i = 0
        for (n in out.indices) {
            out[n] = s.codePointAt(i)
            i += Character.charCount(out[n])
        }
        return out
    }
}
