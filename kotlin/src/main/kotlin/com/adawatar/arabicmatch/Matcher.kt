package com.adawatar.arabicmatch

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

private const val NONE = Double.POSITIVE_INFINITY

/** اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي */
private const val PART_PENALTY = 4.5

/** يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة */
internal class Matcher(private val query: String, private val options: MatchOptions) {
    /** @property rank نرتّب عليه */
    class Hit<T>(val match: Match<T>, val rank: Double, val gap: Int)

    private class Score(var score: Double = NONE, var rank: Double = NONE, var via: MatchVia = MatchVia.TEXT, var gap: Int = Int.MAX_VALUE)

    private class Variant(val text: String, val penalty: Int, val via: MatchVia) {
        val compact = compact(text)
        val tokens = text.split(' ').filter { it.length >= 3 }
    }

    private val latin = Letters.hasLatin(query) && !Letters.hasArabic(query)
    private val arabic = Letters.hasArabic(query) && !Letters.hasLatin(query)
    private val variants = ArrayList<Variant>()
    private val length: Int

    /** الإجابة بعد التطبيع */
    val base: String = norm(query)

    init {
        variants.add(Variant(base, 0, MatchVia.TEXT))
        add(norm(query, article = false), 0, MatchVia.TEXT) // نقارن كمان مع "ال" (المانيا = ألمانيا)
        length = variants.last().text.length
        if (options.prefixes ?: !options.names) {
            add(PREFIX.replace(base, "$1"), 1, MatchVia.PREFIX)
            // و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
            if (options.conjunctions) add(CONJUNCTION.replace(base, "$1"), 1, MatchVia.PREFIX)
        }
        if (options.keyboard && (latin || arabic)) add(norm(Arabic.fixKeyboard(query)), 1, MatchVia.KEYBOARD)
    }

    fun norm(text: String, article: Boolean = true): String =
        Arabic.normalize(text, options.normalize, article && (options.normalize.article ?: true))

    private fun add(text: String, penalty: Int, via: MatchVia) {
        if (text.codePointCount(0, text.length) >= 2 && variants.none { it.text == text }) {
            variants.add(Variant(text, penalty, via))
        }
    }

    fun <T> hits(items: Iterable<T>, value: (T) -> String, aliases: (T) -> Iterable<String>, searching: Boolean): List<Hit<T>> {
        val hits = ArrayList<Hit<T>>()
        items.forEachIndexed { index, item ->
            val text = value(item)
            val names = ArrayList<String>(1)
            if (text.isNotEmpty()) names.add(text)
            aliases(item).filterTo(names) { it.isNotEmpty() }
            val s = score(names, searching)
            if (s.score < NONE) hits.add(Hit(Match(text, item, index, s.score, s.via), s.rank, s.gap))
        }
        return hits
    }

    private fun score(names: List<String>, searching: Boolean): Score {
        val keys = LinkedHashSet<String>()
        names.mapTo(keys) { norm(it) }
        names.mapTo(keys) { norm(it, article = false) }
        val best = Score()
        for (key in keys) {
            best.gap = min(best.gap, abs(key.length - length)) // عند التساوي: الأقرب في الطول
            for (v in variants) {
                val found = pair(v, key, searching)
                var d = abs(found)
                // بداية الكلمة تكفي في البحث
                if (searching && d == NONE && v.text.isNotEmpty() && key.startsWith(v.text)) d = 2.0
                d += v.penalty
                val rank = d + if (found < 0) PART_PENALTY else 0.0
                if (rank < best.rank) {
                    best.score = d
                    best.rank = rank
                    best.via = v.via
                }
            }
        }
        if (options.names) {
            val d = transliterated(names)
            if (d < best.rank) {
                best.score = d
                best.rank = d
                best.via = MatchVia.TRANSLITERATION
            }
        }
        return best
    }

    /**
     * درجة المطابقة (الأقل أفضل)، وتطلع بالسالب إذا العنصر يغطي جزء صغير من الإجابة:
     * 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
     * 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، NONE ما فيه تطابق
     */
    private fun pair(v: Variant, m: String, searching: Boolean): Double {
        val n = v.text
        if (n == m) return 0.0
        val mc = compact(m)
        if (v.compact == mc) return 0.0
        // "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
        val sign = if (mc.length < v.compact.length * 0.6) -1.0 else 1.0
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        val inside = if (options.names) m.length >= 3 && containsWord(n, m) else m.length >= 4 && m in n
        if (inside || (m.length >= 3 && m in v.tokens)) return sign
        if (n.length >= 4 && containsWord(m, n)) return 2.0
        var best = if (v.compact.length >= 3 && mc.length >= 3) near(v.compact, mc, searching) else NONE
        if (m.length >= 3) {
            for (t in v.tokens) {
                if (t == n) continue
                val d = near(t, m, loose = false)
                if (d < abs(best)) best = d * sign
            }
        }
        return best
    }

    /** loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال" */
    private fun near(a: String, b: String, loose: Boolean): Double {
        val la = coreLength(a)
        val lb = coreLength(b)
        val shortest = min(la, lb)
        var limit: Double
        if (options.names) {
            limit = if (shortest <= 6) 0.5 else 1.0 // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
        } else {
            val ta = options.tolerance(la)
            val tb = options.tolerance(lb)
            limit = if (loose) max(ta, tb) else min(ta, tb)
            if (limit == 0.0 && shortest >= 3) limit = 0.5 // الكلمات القصيرة تقبل حرف شبيه واحد بس
        }
        if (abs(a.length - b.length) * 0.5 > limit) return NONE // فرق الطول لحاله يتعدّى المسموح
        val d = Arabic.editDistance(a, b, options.names, weighted = true, limit = limit)
        return if (d <= limit) 3 + d else NONE
    }

    /** اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد */
    private fun transliterated(names: List<String>): Double {
        var best = NONE
        for (name in names) {
            val hasArabic = Letters.hasArabic(name)
            val hasLatin = Letters.hasLatin(name)
            val d = when {
                latin && hasArabic && !hasLatin -> Names.distance(query, name)
                arabic && hasLatin && !hasArabic -> Names.distance(name, query)
                else -> NONE
            }
            if (d <= Names.SAME) best = min(best, 3 + d)
        }
        return best
    }

    private companion object {
        /** حروف قبل "ال": بالرياض، والرياض، للمدرسة */
        val PREFIX = Regex("(^|\\s)(?:[وفبك]ال|لل)(?=\\S{3,})")
        val CONJUNCTION = Regex("(^|\\s)[وبلف](?=\\S{3,})")
        val COMPOUND = Regex("(عبد|ابو|ابي|ام)ال")

        /** الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد */
        fun compact(text: String): String {
            val s = text.replace(" ", "")
            return if ("ال" in s) COMPOUND.replace(s, "$1") else s
        }

        /** الطول يُحسب بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها */
        fun coreLength(s: String): Int {
            var length = s.length
            for (i in 0 until s.length - 3) {
                if (s[i] == 'ا' && s[i + 1] == 'ل' && (i == 0 || s[i - 1] == ' ') &&
                    !Letters.isSpace(s[i + 2].code) && !Letters.isSpace(s[i + 3].code)
                ) {
                    length -= 2
                }
            }
            return length
        }

        fun containsWord(text: String, word: String): Boolean = word in text && " $word " in " $text "
    }
}
