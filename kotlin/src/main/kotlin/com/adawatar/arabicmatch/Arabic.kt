package com.adawatar.arabicmatch

import kotlin.math.max
import kotlin.math.min

/**
 * Arabic text normalization and fuzzy matching.
 *
 * Gives the same results as the JavaScript library
 * [arabic-match](https://github.com/adawat-ar/arabic-match).
 */
public object Arabic {
    /** Unifies the different ways of writing the same Arabic text, so that `أحْمَد` and `احمد` become equal. */
    @JvmStatic
    @JvmOverloads
    public fun normalize(text: String?, options: NormalizeOptions = NormalizeOptions()): String =
        normalize(text.orEmpty(), options, options.article ?: false)

    internal fun normalize(text: String, o: NormalizeOptions, article: Boolean): String {
        var s = text
        if (o.diacritics || o.tatweel) {
            s = s.filterNot { (o.diacritics && Letters.isDiacritic(it)) || (o.tatweel && it == 'ـ') }
        }
        if (article) s = stripArticle(s, o.keepAl)
        val sb = StringBuilder(s.length)
        for (c in s) {
            sb.append(
                when {
                    o.alef && Letters.isAlef(c) -> 'ا'
                    o.taMarbuta && c == 'ة' -> 'ه'
                    o.alefMaqsura && c == 'ى' -> 'ي'
                    o.hamza && c == 'ؤ' -> 'و'
                    o.hamza && c == 'ئ' -> 'ي'
                    o.persian && (c == '\u06A9' || c == '\u06AF') -> 'ك'
                    o.persian && (c == '\u06CC' || c == '\u06CD' || c == '\u06D0') -> 'ي'
                    o.digits -> Letters.westernDigit(c)
                    else -> c
                },
            )
        }
        s = sb.toString()
        if (o.lowercase) s = s.lowercase()
        return if (o.punctuation || o.spaces) clean(s, o.punctuation, o.spaces) else s
    }

    private fun clean(s: String, punctuation: Boolean, spaces: Boolean): String {
        val sb = StringBuilder(s.length)
        var i = 0
        while (i < s.length) {
            val c = s.codePointAt(i)
            i += Character.charCount(c)
            val space = Letters.isSpace(c)
            val symbol = punctuation && !space && !Letters.isWord(c)
            when {
                spaces && (space || symbol) -> if (sb.isNotEmpty() && sb.last() != ' ') sb.append(' ')
                symbol -> sb.append(' ')
                else -> sb.appendCodePoint(c)
            }
        }
        if (spaces && sb.isNotEmpty() && sb.last() == ' ') sb.setLength(sb.length - 1)
        return sb.toString()
    }

    // يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم
    private fun stripArticle(s: String, extra: Collection<String>): String {
        if ("ال" !in s) return s
        val sb = StringBuilder(s.length)
        var i = 0
        while (i < s.length) {
            val j = scan(s, i, Letters::isLetterOrMark)
            if (j == i) {
                sb.append(s[i++])
                continue
            }
            val word = s.substring(i, j)
            sb.append(if (isArticle(word, extra)) word.substring(2) else word)
            i = j
        }
        return sb.toString()
    }

    private fun isArticle(word: String, extra: Collection<String>): Boolean {
        if (!word.startsWith("ال")) return false
        val light = String(CharArray(word.length) { Letters.light(word[it]) })
        val bare = Letters.codePoints(light).filterNot(Letters::isMark)
        if (bare.size < 4) return false
        val key = StringBuilder().apply { bare.forEach { appendCodePoint(it) } }.toString()
        return key !in Letters.KEEP_AL && extra.none { w -> w.map(Letters::light).joinToString("") == key }
    }

    /** نهاية الحروف المتتالية اللي ينطبق عليها الشرط */
    private inline fun scan(s: String, start: Int, test: (Int) -> Boolean): Int {
        var i = start
        while (i < s.length) {
            val c = s.codePointAt(i)
            if (!test(c)) break
            i += Character.charCount(c)
        }
        return i
    }

    /** Removes only the diacritics: `مُحَمَّد` becomes `محمد`. */
    @JvmStatic
    public fun removeDiacritics(text: String?): String = text.orEmpty().filterNot(Letters::isDiacritic)

    /** Removes only the elongation: `مـــرحبا` becomes `مرحبا`. */
    @JvmStatic
    public fun removeTatweel(text: String?): String = text.orEmpty().replace("ـ", "")

    /** Converts Arabic and Persian digits to Western ones: `٢٠٢٦` becomes `2026`. */
    @JvmStatic
    public fun normalizeDigits(text: String?): String =
        betweenDigits(text.orEmpty().map(Letters::westernDigit), '0', mapOf('٫' to '.', '٬' to ','))

    /**
     * Converts Western digits to Arabic ones: `2026` becomes `٢٠٢٦`.
     *
     * @param persian Use Persian digits: `۲۰۲۶`.
     * @param separators Also convert the decimal and thousands separators between digits.
     */
    @JvmStatic
    @JvmOverloads
    public fun toArabicDigits(text: String?, persian: Boolean = false, separators: Boolean = false): String {
        val digits = if (persian) Letters.PERSIAN_DIGITS else Letters.ARABIC_DIGITS
        val s = text.orEmpty().map { if (it in '0'..'9') digits[it - '0'] else it }
        return betweenDigits(s, digits[0], if (separators) mapOf('.' to '٫', ',' to '٬') else emptyMap())
    }

    private fun betweenDigits(text: List<Char>, zero: Char, swaps: Map<Char, Char>): String {
        val s = text.toCharArray()
        val digits = zero..(zero + 9)
        for (i in 1 until s.size - 1) {
            val to = swaps[s[i]] ?: continue
            if (s[i - 1] in digits && s[i + 1] in digits) s[i] = to
        }
        return String(s)
    }

    /** Whether the text contains Arabic letters. */
    @JvmStatic
    public fun isArabic(text: String?): Boolean =
        text.orEmpty().any { it.code in 0x0600..0x06FF || it.code in 0x0750..0x077F || it.code in 0x08A0..0x08FF }

    /**
     * Repairs text that was typed with the wrong keyboard layout: `hgvdhq` becomes `الرياض`.
     *
     * @param to The language that was meant. `null` works it out from the text.
     */
    @JvmStatic
    @JvmOverloads
    public fun fixKeyboard(text: String?, to: KeyboardLanguage? = null): String {
        val s = text.orEmpty()
        val english = to?.let { it == KeyboardLanguage.ENGLISH } ?: (Letters.hasArabic(s) && !Letters.hasLatin(s))
        val sb = StringBuilder(s.length)
        var i = 0
        while (i < s.length) {
            val c = s[i]
            if (!english) {
                val lower = c.lowercase()
                sb.append(
                    Letters.ENGLISH_TO_ARABIC[c]
                        ?: (if (lower.length == 1) Letters.ENGLISH_TO_ARABIC[lower[0]] else null)
                        ?: c.toString(),
                )
            } else {
                val two = if (i + 1 < s.length) Letters.ARABIC_TO_ENGLISH[s.substring(i, i + 2)] else null
                if (two != null) i++ // لا ، لأ ...
                sb.append(two ?: Letters.ARABIC_TO_ENGLISH[c.toString()] ?: c)
            }
            i++
        }
        return sb.toString()
    }

    /** Whether two letters are often mixed up, such as `ض` and `ظ`. */
    @JvmStatic
    public fun areConfusable(a: Char, b: Char): Boolean = Letters.areConfusable(a.code, b.code)

    /**
     * Counts the edits between two texts.
     *
     * @param confusable A similar letter, a missing "ء" or a doubled letter (`جددة`) counts as half a mistake, and swapping two neighbors (`الرايض`) counts as one.
     * @param names Any change other than a similar letter or "ء" counts as 10, which means a different name.
     */
    @JvmStatic
    @JvmOverloads
    public fun distance(a: String?, b: String?, confusable: Boolean = false, names: Boolean = false): Double =
        editDistance(a.orEmpty(), b.orEmpty(), names, names || confusable, Double.POSITIVE_INFINITY)

    /** @param limit إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع ما لا نهاية */
    internal fun editDistance(a: String, b: String, names: Boolean, weighted: Boolean, limit: Double): Double {
        val x = Letters.codePoints(a)
        val y = Letters.codePoints(b)
        val hard = if (names) 10.0 else 1.0
        val typing = weighted && !names // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها

        // تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
        fun cost(s: IntArray, i: Int) =
            if ((weighted && s[i] == 'ء'.code) || (typing && i > 0 && s[i] == s[i - 1])) 0.5 else hard

        var before = DoubleArray(y.size + 1)
        var prev = DoubleArray(y.size + 1)
        var cur = DoubleArray(y.size + 1)
        for (j in y.indices) prev[j + 1] = prev[j] + cost(y, j)
        var low = 0.0
        for (i in x.indices) {
            val w = cost(x, i)
            cur[0] = prev[0] + w
            var rowMin = cur[0]
            for (j in y.indices) {
                var d = prev[j]
                if (x[i] != y[j]) {
                    d += if (weighted && Letters.areConfusable(x[i], y[j])) 0.5 else hard
                    if (typing && i > 0 && j > 0 && x[i] == y[j - 1] && y[j] == x[i - 1]) d = min(d, before[j - 1] + 1)
                }
                d = min(d, min(prev[j + 1] + w, cur[j] + cost(y, j)))
                cur[j + 1] = d
                rowMin = min(rowMin, d)
            }
            if (rowMin > limit && low > limit) return Double.POSITIVE_INFINITY
            low = rowMin
            val spare = before
            before = prev
            prev = cur
            cur = spare
        }
        return prev[y.size]
    }

    /** How alike two texts are after normalization, from 0 to 1. */
    @JvmStatic
    @JvmOverloads
    public fun similarity(a: String?, b: String?, options: NormalizeOptions = NormalizeOptions()): Double {
        val x = normalize(a.orEmpty(), options, options.article ?: true).replace(" ", "")
        val y = normalize(b.orEmpty(), options, options.article ?: true).replace(" ", "")
        val length = max(x.codePointCount(0, x.length), y.codePointCount(0, y.length))
        return if (length == 0) 1.0 else 1 - distance(x, y, confusable = true) / length
    }

    /** How far a name in Latin letters is from a name in Arabic letters. 0 means the same name. */
    @JvmStatic
    public fun translitDistance(latin: String?, arabic: String?): Double = Names.distance(latin.orEmpty(), arabic.orEmpty())

    /** Whether a Latin spelling and an Arabic name are the same: `Mohammed` and `محمد`. */
    @JvmStatic
    @JvmOverloads
    public fun isSameName(latin: String?, arabic: String?, threshold: Double = Names.SAME): Boolean =
        translitDistance(latin, arabic) <= threshold

    /** The number of spelling mistakes allowed for a word length. */
    @JvmStatic
    public fun defaultTolerance(length: Int): Double = if (length <= 3) 0.0 else if (length <= 6) 1.0 else 2.0

    /** Whether two texts are the same, allowing for spelling mistakes. */
    @JvmStatic
    @JvmOverloads
    public fun isMatch(a: String?, b: String?, options: MatchOptions = MatchOptions()): Boolean =
        findBest(a, listOf(b.orEmpty()), options) != null

    /** Returns the closest text in a list, or `null` when nothing is close enough or two items match equally well. */
    @JvmStatic
    @JvmOverloads
    public fun findBest(query: String?, items: Iterable<String>, options: MatchOptions = MatchOptions()): Match<String>? =
        findBest(query, items, options) { it }

    /**
     * Returns the closest item in a list, or `null` when nothing is close enough or two items match equally well.
     *
     * @param aliases Other names that also count for an item.
     * @param value The text to compare.
     */
    @JvmStatic
    @JvmOverloads
    public fun <T> findBest(
        query: String?,
        items: Iterable<T>,
        options: MatchOptions = MatchOptions(),
        aliases: (T) -> Iterable<String> = { emptyList() },
        value: (T) -> String,
    ): Match<T>? {
        val matcher = Matcher(query.orEmpty(), options)
        if (matcher.base.codePointCount(0, matcher.base.length) < 2) return null
        val hits = matcher.hits(items, value, aliases, searching = false)
        var best = hits.firstOrNull() ?: return null
        for (hit in hits) if (hit.rank < best.rank) best = hit
        val match = best.match
        if (match.isExact) return match
        if (options.ignoreAlone.any { matcher.norm(it) == matcher.base }) return null
        if (!options.allowTies && hits.any { it !== best && it.match.score == match.score }) return null
        return match
    }

    /** Filters a list of texts by a query and sorts it from the closest to the furthest. */
    @JvmStatic
    @JvmOverloads
    public fun search(query: String?, items: Iterable<String>, options: MatchOptions = MatchOptions()): List<Match<String>> =
        search(query, items, options) { it }

    /**
     * Filters a list by a query and sorts it from the closest to the furthest.
     *
     * @param aliases Other names that also count for an item.
     * @param value The text to search.
     */
    @JvmStatic
    @JvmOverloads
    public fun <T> search(
        query: String?,
        items: Iterable<T>,
        options: MatchOptions = MatchOptions(),
        aliases: (T) -> Iterable<String> = { emptyList() },
        value: (T) -> String,
    ): List<Match<T>> {
        val matcher = Matcher(query.orEmpty(), options)
        if (matcher.base.isEmpty()) return emptyList()
        return matcher.hits(items, value, aliases, searching = true)
            .sortedWith(compareBy({ it.rank }, { it.gap })) // عند التساوي: الأقرب في الطول
            .map { it.match }
    }

    private val CHAR_OPTIONS = NormalizeOptions(punctuation = false, spaces = false)

    /**
     * Finds the query inside a text, even with diacritics or spelling mistakes, and returns the text in parts.
     * The original text is not changed.
     *
     * @param fuzzy Accept spelling mistakes.
     */
    @JvmStatic
    @JvmOverloads
    public fun highlight(
        text: String?,
        query: String?,
        fuzzy: Boolean = true,
        options: MatchOptions = MatchOptions(),
    ): List<HighlightPart> {
        val src = text.orEmpty()
        if (src.isEmpty()) return emptyList()
        val q = clean(charKeys(query.orEmpty()).joinToString(""), punctuation = false, spaces = true)
        if (q.isEmpty()) return listOf(HighlightPart(src, false))

        // النص بعد التطبيع، ومع كل خانة مكان حرفها في الأصل
        val keys = charKeys(src)
        val flat = keys.joinToString("")
        val place = keys.flatMapIndexed { i, key -> key.map { i } }
        // 1) تطابق مباشر بعد التطبيع
        val exact = ArrayList<IntArray>()
        var at = flat.indexOf(q)
        while (at >= 0) {
            val last = place[at + q.length - 1]
            exact.add(intArrayOf(place[at], last + Character.charCount(src.codePointAt(last))))
            at = flat.indexOf(q, at + 1)
        }
        val spans = ArrayList(exact)
        // 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
        if (fuzzy) {
            val words = words(src)
            val count = q.count { it == ' ' } + 1
            val matching = options.copy(keyboard = false)
            for (w in 0..words.size - count) {
                val a = words[w][0]
                val b = words[w + count - 1][1]
                if (exact.any { it[0] < b && it[1] > a }) continue // فيها تطابق مباشر: نكتفي فيه
                if (isMatch(src.substring(a, b), query, matching)) spans.add(intArrayOf(a, b))
            }
        }
        if (spans.isEmpty()) return listOf(HighlightPart(src, false))

        // نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
        val merged = ArrayList<IntArray>()
        for ((start, stop) in spans.sortedBy { it[0] }) {
            var end = stop
            while (end < src.length && keys[end].isEmpty() && Letters.isWord(src.codePointAt(end))) end++
            val last = merged.lastOrNull()
            if (last != null && start <= last[1]) last[1] = max(last[1], end) else merged.add(intArrayOf(start, end))
        }
        val parts = ArrayList<HighlightPart>()
        var pos = 0
        for ((start, end) in merged) {
            if (start > pos) parts.add(HighlightPart(src.substring(pos, start), false))
            parts.add(HighlightPart(src.substring(start, end), true))
            pos = end
        }
        if (pos < src.length) parts.add(HighlightPart(src.substring(pos), false))
        return parts
    }

    /** Returns the text as escaped HTML with the match inside `<mark>`. */
    @JvmStatic
    @JvmOverloads
    public fun highlightHtml(
        text: String?,
        query: String?,
        tag: String = "mark",
        fuzzy: Boolean = true,
        options: MatchOptions = MatchOptions(),
    ): String {
        val sb = StringBuilder()
        for (part in highlight(text, query, fuzzy, options)) {
            if (part.isMatch) sb.append('<').append(tag).append('>')
            for (c in part.text) {
                when (c) {
                    '&' -> sb.append("&amp;")
                    '<' -> sb.append("&lt;")
                    '>' -> sb.append("&gt;")
                    '"' -> sb.append("&quot;")
                    '\'' -> sb.append("&#39;")
                    else -> sb.append(c)
                }
            }
            if (part.isMatch) sb.append("</").append(tag).append('>')
        }
        return sb.toString()
    }

    // تطبيع كل حرف لحاله (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
    private fun charKeys(s: String): Array<String> {
        val keys = Array(s.length) { "" }
        var i = 0
        while (i < s.length) {
            val size = Character.charCount(s.codePointAt(i))
            keys[i] = normalize(s.substring(i, i + size), CHAR_OPTIONS, article = false)
            i += size
        }
        return keys
    }

    private fun words(s: String): List<IntArray> {
        val words = ArrayList<IntArray>()
        var i = 0
        while (i < s.length) {
            val j = scan(s, i, Letters::isWord)
            if (j > i) words.add(intArrayOf(i, j))
            i = if (j > i) j else i + Character.charCount(s.codePointAt(i))
        }
        return words
    }
}
