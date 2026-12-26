package com.adawatar.arabicmatch

/**
 * Which normalization steps to apply. Every step is on by default, except
 * removing the definite article.
 *
 * @property diacritics Remove diacritics: `مُحَمَّد` becomes `محمد`.
 * @property tatweel Remove elongation: `مـــرحبا` becomes `مرحبا`.
 * @property alef `أ إ آ ٱ` become `ا`.
 * @property taMarbuta `ة` becomes `ه`.
 * @property alefMaqsura `ى` becomes `ي`.
 * @property hamza `ؤ` becomes `و`, and `ئ` becomes `ي`.
 * @property persian Persian letters become Arabic ones.
 * @property digits Arabic and Persian digits become 0-9.
 * @property punctuation Remove symbols and punctuation.
 * @property lowercase Lowercase Latin letters.
 * @property spaces Collapse and trim spaces.
 * @property article Remove the definite article "ال" from the start of words. `null` means off when normalizing, and on when matching.
 * @property keepAl Extra words that start with "ال" as part of the word itself.
 */
public data class NormalizeOptions(
    val diacritics: Boolean = true,
    val tatweel: Boolean = true,
    val alef: Boolean = true,
    val taMarbuta: Boolean = true,
    val alefMaqsura: Boolean = true,
    val hamza: Boolean = true,
    val persian: Boolean = true,
    val digits: Boolean = true,
    val punctuation: Boolean = true,
    val lowercase: Boolean = true,
    val spaces: Boolean = true,
    val article: Boolean? = null,
    val keepAl: Collection<String> = emptyList(),
)

/**
 * How to match. The defaults are recommended for general text.
 *
 * @property names A strict mode for people's names. It accepts spelling variants and Latin spellings, but rejects similar names such as `محمد` and `محمود`.
 * @property tolerance The number of mistakes allowed for a word of the given length.
 * @property ignoreAlone Generic words, such as `مدينة`, that `findBest` does not accept on their own unless they are the whole name.
 * @property allowTies Let `findBest` return a result when two items match equally well.
 * @property keyboard Also try the query as if it was typed with the wrong keyboard layout.
 * @property prefixes Also try the query without letters before "ال": `بالرياض`. `null` means on, except with [names].
 * @property conjunctions Also try the query without a leading و ب ل ف: `وجدة`.
 * @property normalize The normalization applied before comparing.
 */
public data class MatchOptions @JvmOverloads constructor(
    val names: Boolean = false,
    val tolerance: (Int) -> Double = Arabic::defaultTolerance,
    val ignoreAlone: Collection<String> = emptyList(),
    val allowTies: Boolean = false,
    val keyboard: Boolean = true,
    val prefixes: Boolean? = null,
    val conjunctions: Boolean = false,
    val normalize: NormalizeOptions = NormalizeOptions(),
) {
    public companion object {
        /** The strict mode for people's names. */
        @JvmField
        public val NAMES: MatchOptions = MatchOptions(names = true)
    }
}

/** The keyboard layout to convert text to. */
public enum class KeyboardLanguage {
    /** `hgvdhq` becomes `الرياض`. */
    ARABIC,

    /** The opposite direction. */
    ENGLISH,
}

/** How a match was found. */
public enum class MatchVia {
    /** The text itself. */
    TEXT,

    /** After removing letters before the word: `بالرياض`. */
    PREFIX,

    /** After fixing the keyboard layout. */
    KEYBOARD,

    /** An Arabic name against a Latin one. */
    TRANSLITERATION,
}

/**
 * One result.
 *
 * @property value The text of the item.
 * @property item The original item.
 * @property index The position of the item in the list.
 * @property score 0 is an exact match, and lower is better.
 * @property via How the match was found.
 */
public data class Match<out T>(
    val value: String,
    val item: T,
    val index: Int,
    val score: Double,
    val via: MatchVia,
) {
    /** Whether the texts are equal after normalization. */
    val isExact: Boolean get() = score == 0.0
}

/**
 * A piece of a highlighted text.
 *
 * @property text Exactly as in the original text.
 * @property isMatch Whether this piece is the match.
 */
public data class HighlightPart(val text: String, val isMatch: Boolean)
