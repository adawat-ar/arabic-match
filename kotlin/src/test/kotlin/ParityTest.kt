import com.google.gson.JsonArray
import com.google.gson.JsonElement
import com.google.gson.JsonNull
import com.google.gson.JsonObject
import com.google.gson.JsonParser
import com.google.gson.JsonPrimitive
import com.adawatar.arabicmatch.Arabic
import com.adawatar.arabicmatch.KeyboardLanguage
import com.adawatar.arabicmatch.Match
import com.adawatar.arabicmatch.MatchOptions
import com.adawatar.arabicmatch.MatchVia
import com.adawatar.arabicmatch.NormalizeOptions
import java.io.File
import kotlin.math.round
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
 * وهنا نتأكد إن نسخة كوتلن تطلع نفس النتيجة بالضبط.
 */
class ParityTest {
    private fun JsonObject.flag(key: String, default: Boolean) = this[key]?.asBoolean ?: default

    private fun JsonObject.list(key: String) = this[key]?.asJsonArray?.map { it.asString } ?: emptyList()

    private fun norm(o: JsonObject) = NormalizeOptions(
        o.flag("diacritics", true), o.flag("tatweel", true), o.flag("alef", true), o.flag("taMarbuta", true),
        o.flag("alefMaqsura", true), o.flag("hamza", true), o.flag("persian", true), o.flag("digits", true),
        o.flag("punctuation", true), o.flag("lowercase", true), o.flag("spaces", true), o["article"]?.asBoolean, o.list("keepAl"),
    )

    private fun options(o: JsonObject): MatchOptions {
        val tolerance = o["tolerance"]?.asDouble
        return MatchOptions(
            names = o.flag("names", false),
            tolerance = if (tolerance == null) Arabic::defaultTolerance else { _ -> tolerance },
            ignoreAlone = o.list("ignoreAlone"),
            allowTies = o.flag("allowTies", false),
            keyboard = o.flag("keyboard", true),
            prefixes = o["prefixes"]?.asBoolean,
            conjunctions = o.flag("conjunctions", false),
            normalize = norm(o["normalizeOptions"]?.asJsonObject ?: JsonObject()),
        )
    }

    private val value = { x: JsonElement -> if (x is JsonObject) x["value"].asString else x.asString }
    private val aliases = { x: JsonElement -> if (x is JsonObject) x.list("aliases") else emptyList() }

    private fun number(d: Double) = if (d == Double.POSITIVE_INFINITY) "Infinity" else (round(d * 1e12) / 1e12).toString()

    private fun show(m: Match<*>) =
        "{${m.value}|${m.index}|${number(m.score)}|${if (m.via == MatchVia.TEXT) "" else m.via.name.lowercase()}}"

    private fun call(fn: String, args: JsonArray): String {
        fun text(i: Int) = if (i < args.size() && !args[i].isJsonNull) args[i].asString else ""
        fun obj(i: Int) = if (i < args.size()) args[i] as? JsonObject ?: JsonObject() else JsonObject()
        val a = text(0)
        return when (fn) {
            "normalize" -> Arabic.normalize(a, norm(obj(1)))
            "removeDiacritics" -> Arabic.removeDiacritics(a)
            "removeTatweel" -> Arabic.removeTatweel(a)
            "normalizeDigits" -> Arabic.normalizeDigits(a)
            "toArabicDigits" -> Arabic.toArabicDigits(a, obj(1).flag("persian", false), obj(1).flag("separators", false))
            "isArabic" -> Arabic.isArabic(a).toString()
            "fixKeyboard" -> Arabic.fixKeyboard(
                a,
                mapOf("ar" to KeyboardLanguage.ARABIC, "en" to KeyboardLanguage.ENGLISH)[obj(1)["to"]?.asString],
            )
            "areConfusable" -> Arabic.areConfusable(a[0], text(1)[0]).toString()
            "distance" -> number(Arabic.distance(a, text(1), obj(2).flag("confusable", false), obj(2).flag("names", false)))
            "similarity" -> number(Arabic.similarity(a, text(1), norm(obj(2))))
            "translitDistance" -> number(Arabic.translitDistance(a, text(1)))
            "isSameName" -> Arabic.isSameName(a, text(1), obj(2)["threshold"]?.asDouble ?: 0.6).toString()
            "isMatch" -> Arabic.isMatch(a, text(1), options(obj(2))).toString()
            "findBest" -> Arabic.findBest(a, args[1].asJsonArray, options(obj(2)), aliases, value)?.let(::show) ?: "null"
            "search" -> Arabic.search(a, args[1].asJsonArray, options(obj(2)), aliases, value)
                .take(obj(2)["limit"]?.asInt ?: Int.MAX_VALUE).joinToString(",", transform = ::show)
            "highlight" -> Arabic.highlight(a, text(1), obj(2).flag("fuzzy", true), options(obj(2)))
                .joinToString(",") { "{${it.text}|${it.isMatch}}" }
            "highlightHTML" -> Arabic.highlightHtml(
                a, text(1), obj(2)["tag"]?.asString ?: "mark", obj(2).flag("fuzzy", true), options(obj(2)),
            )
            else -> error(fn)
        }
    }

    private fun expected(v: JsonElement): String = when (v) {
        is JsonNull -> "null"
        is JsonArray -> v.joinToString(",", transform = ::expected)
        is JsonObject ->
            if (v.has("text")) {
                "{${v["text"].asString}|${v["match"].asBoolean}}"
            } else {
                val via = v["via"]?.takeUnless { it.isJsonNull }?.asString.orEmpty()
                "{${v["value"].asString}|${v["index"].asInt}|${number(v["score"].asDouble)}|$via}"
            }
        is JsonPrimitive -> if (v.isNumber) number(v.asDouble) else v.asString
        else -> error(v)
    }

    @Test
    fun sameResultsAsJavaScript() {
        val vectors = JsonParser.parseString(File(System.getenv("VECTORS") ?: "../dart/test/vectors.json").readText()).asJsonArray
        assertTrue(vectors.size() > 2000)
        var bad = 0
        for (v in vectors) {
            val (fn, args, want) = v.asJsonArray.toList()
            val got = call(fn.asString, args.asJsonArray)
            if (got != expected(want) && bad++ < 5) println("${fn.asString}$args\n want ${expected(want)}\n  got $got")
        }
        println("${vectors.size()} cases, $bad different")
        assertEquals(0, bad)
    }
}
