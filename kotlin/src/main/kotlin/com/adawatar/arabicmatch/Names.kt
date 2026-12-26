package com.adawatar.arabicmatch

import kotlin.math.floor
import kotlin.math.min

/**
 * مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed
 *
 * نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
 * الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
 * أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
 */
internal object Names {
    const val SAME = 0.6

    /** الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها */
    private val CONSONANTS = mapOf(
        "b" to "ب", "p" to "ب", "t" to "تطة", "th" to "ثذظت", "j" to "ج", "dj" to "ج", "g" to "جقغك", "h" to "حهة",
        "kh" to "خ", "d" to "دض", "dh" to "ذضظ", "r" to "ر", "z" to "زذظ", "s" to "سصث", "sh" to "ش", "ch" to "ش",
        "gh" to "غ", "f" to "ف", "v" to "ف", "ph" to "ف", "q" to "قك", "k" to "كق", "c" to "كقس", "l" to "ل",
        "m" to "م", "n" to "ن", "w" to "و", "y" to "ي",
        "2" to "ء", "3" to "ع", "5" to "خ", "6" to "ط", "7" to "ح", "8" to "ق", "9" to "ص",
    )
    private val VOWELS = mapOf(
        "a" to 'a', "e" to 'i', "i" to 'i', "o" to 'u', "u" to 'u',
        "aa" to 'a', "ee" to 'i', "ii" to 'i', "ei" to 'i', "ai" to 'i', "ay" to 'i', "ie" to 'i', "ey" to 'i',
        "oo" to 'u', "ou" to 'u', "uu" to 'u', "oe" to 'u',
    )
    private val DIPHTHONGS = setOf("ai", "ei", "ay", "ey", "ie", "oe")
    private val DIGRAPHS = setOf("kh", "gh", "sh", "th", "dh")

    /** الأطول أول: "أبو" قبل "أ" */
    private val COMPOUND_HEADS = listOf("عبد", "ابو", "أبو", "ابي", "أبي", "ام", "أم", "")
    private const val SUN_LETTERS = "تثدذرزسشصضطظلن"

    private enum class Kind { CONSONANT, VOWEL, GLOTTAL, OTHER, LONG, TA_MARBUTA, ARTICLE_ALEF, ARTICLE_LAM }

    /**
     * @property drop تكلفة حذفه إذا ما يقابله شي في الاسم الثاني
     * @property strongU "ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد
     * @property weakE "e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
     * @property servant أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
     */
    private class Unit(
        val text: String,
        val kind: Kind,
        var drop: Double,
        val servant: Boolean = false,
        var strongU: Boolean = false,
        var weakE: Boolean = false,
    )

    fun distance(latin: String, arabic: String): Double {
        val units = arabicUnits(arabic)
        val words = latinWords(latin)
        var best = Double.POSITIVE_INFINITY
        for (split in listOf(false, true)) {
            for (apart in listOf(false, true)) best = min(best, align(latinUnits(words, split, apart), units))
        }
        return best
    }

    private fun latinWords(text: String): List<String> {
        val words = arrayListOf(StringBuilder())
        for (c in text.lowercase()) {
            val word = words.last()
            when (c) {
                'y' -> if (word.isEmpty() || word.last() != 'y') word.append(c) // Sayyid ← Sayid
                in 'a'..'z', in '0'..'9', '\'' -> word.append(c)
                '’' -> word.append('\'')
                else -> words.add(StringBuilder())
            }
        }
        return words.map { it.toString() }
    }

    private fun latinUnits(words: List<String>, split: Boolean, apart: Boolean): List<Unit> {
        val units = ArrayList<Unit>()
        for (word in words) {
            for (u in latinWord(word, split, apart)) {
                // Abdur Rahman ← Abdurahman
                if (units.isEmpty() || units.last().text != u.text || u.text !in CONSONANTS) units.add(u)
            }
        }
        return units
    }

    /** split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق) */
    private fun latinWord(s: String, split: Boolean, apart: Boolean): List<Unit> {
        val units = ArrayList<Unit>(s.length)
        var i = 0
        while (i < s.length) {
            var u = s.substring(i, min(i + 2, s.length))
            if ((u !in CONSONANTS && u !in VOWELS) || (apart && u in DIGRAPHS)) u = u.substring(0, 1)
            i += u.length
            when {
                split && u in DIPHTHONGS -> {
                    // Ismail: "ai" ممكن تكون حرفين (ا ، ي). وحرف منها ما يقابله شي: Hussein ≠ حسن
                    units.add(Unit(u.substring(0, 1), Kind.VOWEL, 0.5))
                    units.add(Unit(if (u[1] == 'y') "i" else u.substring(1), Kind.VOWEL, 0.5))
                }
                u in CONSONANTS -> if (units.isEmpty() || units.last().text != u) units.add(Unit(u, Kind.CONSONANT, 1.0)) // mm ← m
                u in VOWELS -> units.add(Unit(u, Kind.VOWEL, if (u.length == 1) 0.0 else 1.0))
                u == "'" -> units.add(Unit(u, Kind.GLOTTAL, 0.0))
                else -> units.add(Unit(u, Kind.OTHER, 1.0))
            }
        }
        markWritten(units)
        return units
    }

    private fun isU(u: String) = VOWELS[u] == 'u'

    /**
     * حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
     * - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
     * - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
     * - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
     * - "i" قبل "a" في آخرها: Nadia ≠ ندى
     */
    private fun markWritten(units: List<Unit>) {
        val end = units.size - 1
        val vowels = units.indices.filter { units[it].kind == Kind.VOWEL }
        val earlier = if (vowels.size > 1) units[vowels[vowels.size - 2]].text else ""
        for ((i, x) in units.withIndex()) {
            val u = x.text
            val before = if (i > 0) units[i - 1].text else ""
            val closing = i == vowels.lastOrNull() && i == end - 1 // حرف العلة الأخير في الكلمة وبعده حرف واحد
            if (x.kind == Kind.VOWEL && x.drop == 0.0) {
                val first = vowels[0]
                val inside = u == "a" && i > 1 && i < end
                val written = i == 0 ||
                    (i == end && u != "e" && !(before == "h" && u == "a")) || // Taha = طه
                    (isU(u) && closing && earlier.isNotEmpty() && !isU(earlier)) ||
                    (inside && before == "y" && (first == i || first == i - 2)) || // Zyad ، Ziyad
                    (inside && before == "i" && first == i - 1) || // Ziad
                    (u == "i" && i == end - 1 && units[end].text == "a")
                if (written) x.drop = 0.7
            }
            if (u == "h" && i == end) x.drop = 0.5 // Fatimah
            if (u == "w" && i < end && isU(units[i + 1].text)) x.drop = 0.3 // Dawood = داود
            x.strongU = isU(u) && closing && i > 1
            x.weakE = u == "e" && closing && earlier == "a" && before != "a"
        }
    }

    private fun arabicUnits(text: String): List<Unit> {
        val sb = StringBuilder(text.length)
        for (c in text) {
            if (Letters.isDiacritic(c) || c == 'ـ' || c == '\u06DD' || c == '\u06DE' || c == '\u06E9') continue
            sb.append(if (c in '\u0621'..'\u064A') c else ' ')
        }
        val all = ArrayList<Unit>()
        var previous = ""
        for (word in sb.split(' ')) {
            if (word.isEmpty()) continue
            var start = 0
            var servant = false
            // "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
            val head = COMPOUND_HEADS.firstOrNull { word.length >= it.length + 4 && word.startsWith(it + "ال") }
            if (head != null) {
                servant = head.ifEmpty { previous } == "عبد"
                for (c in head) all.add(arabicUnit(c, first = all.isEmpty(), last = false, afterAl = false, servant = false))
                all.add(Unit("ا", Kind.ARTICLE_ALEF, 0.0))
                all.add(Unit("ل", Kind.ARTICLE_LAM, 0.0, servant))
                start = head.length + 2
            }
            for (i in start until word.length) {
                all.add(arabicUnit(word[i], i == start, i == word.length - 1, start > 0, servant))
            }
            // حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
            if (word.length > start + 1 && word[start] in "عءأإآ" && word[start + 1] in "اوي" &&
                !(word[start + 1] == 'ا' && word.last() == 'ي')
            ) {
                all[all.size - (word.length - start)].drop = 0.3
            }
            previous = word
        }
        // الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
        val units = all.filterIndexed { i, u ->
            !(
                i > 0 && all[i - 1].text == u.text && all[i - 1].kind != Kind.ARTICLE_LAM &&
                    u.kind != Kind.LONG && u.kind != Kind.ARTICLE_LAM
                )
        }
        // لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
        for ((i, u) in units.withIndex()) {
            if (u.kind == Kind.ARTICLE_LAM && !u.servant && !(i + 1 < units.size && units[i + 1].text in SUN_LETTERS)) u.drop = 1.0
        }
        return units
    }

    private fun arabicUnit(c: Char, first: Boolean, last: Boolean, afterAl: Boolean, servant: Boolean): Unit {
        val text = c.toString()
        return when {
            // علي ≠ عالي ، بس Ismail = إسماعيل
            c in "عءأإآئؤ" || (c == 'ا' && first && !afterAl) -> Unit(text, Kind.GLOTTAL, if (first) 0.7 else 0.3, servant)
            c in "اىوي" -> Unit(text, Kind.LONG, 1.0, servant)
            c == 'ة' -> Unit(text, Kind.TA_MARBUTA, 1.0, servant)
            else -> Unit(text, Kind.CONSONANT, if (c == 'ه' && last) 0.5 else 1.0, servant)
        }
    }

    private fun substitute(l: Unit, a: Unit): Double {
        val same = when (l.kind) {
            Kind.CONSONANT -> a.text in CONSONANTS.getValue(l.text)
            Kind.GLOTTAL -> a.kind == Kind.GLOTTAL
            Kind.VOWEL -> {
                val v = VOWELS[l.text]
                when (a.kind) {
                    Kind.GLOTTAL -> if (l.strongU && a.text != "ؤ") return 0.7 else true
                    Kind.ARTICLE_ALEF -> true
                    Kind.LONG -> when (a.text) {
                        "ي" -> if (l.weakE && !a.servant) return 0.7 else v == 'i'
                        "و" -> v == 'u'
                        else -> v == 'a'
                    }
                    // الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
                    else -> (a.kind == Kind.TA_MARBUTA || (a.text == "ه" && a.drop == 0.5)) && (v == 'a' || l.text == "e")
                }
            }
            else -> false
        }
        return if (same) 0.0 else 1.0
    }

    private fun align(latin: List<Unit>, arabic: List<Unit>): Double {
        if (latin.isEmpty() || arabic.isEmpty()) return Double.POSITIVE_INFINITY
        var prev = DoubleArray(arabic.size + 1)
        var cur = DoubleArray(arabic.size + 1)
        for ((j, a) in arabic.withIndex()) {
            prev[j + 1] = prev[j] + a.drop
            // "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
            if (a.kind == Kind.ARTICLE_LAM) prev[j + 1] = min(prev[j + 1], prev[j - 1])
        }
        for (l in latin) {
            cur[0] = prev[0] + l.drop
            for ((j, a) in arabic.withIndex()) {
                var d = min(min(prev[j + 1] + l.drop, cur[j] + a.drop), prev[j] + substitute(l, a))
                if (a.kind == Kind.ARTICLE_LAM) d = min(d, cur[j - 1])
                cur[j + 1] = d
            }
            prev = cur.also { cur = prev }
        }
        return floor(prev[arabic.size] * 10 + 0.5) / 10
    }
}
