use crate::letters::*;

/// Which normalization steps to apply. Every step is on by default, except
/// removing the definite article.
#[derive(Debug, Clone)]
pub struct NormalizeOptions {
    /// Remove diacritics: `مُحَمَّد` becomes `محمد`.
    pub diacritics: bool,
    /// Remove elongation: `مـــرحبا` becomes `مرحبا`.
    pub tatweel: bool,
    /// `أ إ آ ٱ` become `ا`.
    pub alef: bool,
    /// `ة` becomes `ه`.
    pub ta_marbuta: bool,
    /// `ى` becomes `ي`.
    pub alef_maqsura: bool,
    /// `ؤ` becomes `و`, and `ئ` becomes `ي`.
    pub hamza: bool,
    /// Persian letters become Arabic ones.
    pub persian: bool,
    /// Arabic and Persian digits become 0-9.
    pub digits: bool,
    /// Remove symbols and punctuation.
    pub punctuation: bool,
    /// Lowercase Latin letters.
    pub lowercase: bool,
    /// Collapse and trim spaces.
    pub spaces: bool,
    /// Remove the definite article "ال" from the start of words. `None` means
    /// off when normalizing, and on when matching.
    pub article: Option<bool>,
    /// Extra words that start with "ال" as part of the word itself.
    pub keep_al: Vec<String>,
}

impl Default for NormalizeOptions {
    fn default() -> Self {
        Self {
            diacritics: true,
            tatweel: true,
            alef: true,
            ta_marbuta: true,
            alef_maqsura: true,
            hamza: true,
            persian: true,
            digits: true,
            punctuation: true,
            lowercase: true,
            spaces: true,
            article: None,
            keep_al: Vec::new(),
        }
    }
}

/// Unifies the different ways of writing the same Arabic text.
///
/// ```
/// use arabic_match::normalize;
/// assert_eq!(normalize("أحْمَد"), normalize("احمد"));
/// ```
pub fn normalize(text: &str) -> String {
    normalize_with(text, &NormalizeOptions::default())
}

/// [`normalize`] with options.
pub fn normalize_with(text: &str, options: &NormalizeOptions) -> String {
    apply(text, options, options.article.unwrap_or(false))
}

pub(crate) fn apply(text: &str, o: &NormalizeOptions, article: bool) -> String {
    let mut s: Vec<char> =
        text.chars().filter(|&c| !((o.diacritics && is_diacritic(c)) || (o.tatweel && c == 'ـ'))).collect();
    if article {
        s = strip_article(&s, &o.keep_al);
    }
    let mut out = Vec::with_capacity(s.len());
    for c in s {
        let c = match c {
            c if o.alef && is_alef(c) => 'ا',
            'ة' if o.ta_marbuta => 'ه',
            'ى' if o.alef_maqsura => 'ي',
            'ؤ' if o.hamza => 'و',
            'ئ' if o.hamza => 'ي',
            '\u{06A9}' | '\u{06AF}' if o.persian => 'ك',
            '\u{06CC}' | '\u{06CD}' | '\u{06D0}' if o.persian => 'ي',
            c if o.digits => western_digit(c),
            c => c,
        };
        if o.lowercase {
            out.extend(c.to_lowercase());
        } else {
            out.push(c);
        }
    }
    clean(&out, o.punctuation, o.spaces).into_iter().collect()
}

pub(crate) fn clean(s: &[char], punctuation: bool, spaces: bool) -> Vec<char> {
    let mut out: Vec<char> = Vec::with_capacity(s.len());
    for &c in s {
        let space = is_space(c);
        let symbol = punctuation && !space && !is_word(c);
        if spaces && (space || symbol) {
            if out.last().is_some_and(|&l| l != ' ') {
                out.push(' ');
            }
        } else {
            out.push(if symbol { ' ' } else { c });
        }
    }
    if spaces && out.last() == Some(&' ') {
        out.pop();
    }
    out
}

// يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم
fn strip_article(s: &[char], extra: &[String]) -> Vec<char> {
    let mut out = Vec::with_capacity(s.len());
    let mut i = 0;
    while i < s.len() {
        let j = i + s[i..].iter().take_while(|&&c| is_letter(c) || is_mark(c)).count();
        if j == i {
            out.push(s[i]);
            i += 1;
            continue;
        }
        let word = &s[i..j];
        out.extend_from_slice(if is_article(word, extra) { &word[2..] } else { word });
        i = j;
    }
    out
}

fn is_article(word: &[char], extra: &[String]) -> bool {
    if !word.starts_with(&['ا', 'ل']) {
        return false;
    }
    let bare: String = word.iter().filter(|&&c| !is_mark(c)).map(|&c| light(c)).collect();
    bare.chars().count() >= 4
        && !KEEP_AL.contains(&bare.as_str())
        && !extra.iter().any(|w| w.chars().map(light).eq(bare.chars()))
}

/// Removes only the diacritics: `مُحَمَّد` becomes `محمد`.
pub fn remove_diacritics(text: &str) -> String {
    text.chars().filter(|&c| !is_diacritic(c)).collect()
}

/// Removes only the elongation: `مـــرحبا` becomes `مرحبا`.
pub fn remove_tatweel(text: &str) -> String {
    text.replace('ـ', "")
}

/// Converts Arabic and Persian digits to Western ones: `٢٠٢٦` becomes `2026`.
pub fn normalize_digits(text: &str) -> String {
    between_digits(text.chars().map(western_digit).collect(), '0', [('٫', '.'), ('٬', ',')])
}

/// Which digits [`to_arabic_digits_with`] writes.
#[derive(Debug, Clone, Copy, Default)]
pub struct DigitOptions {
    /// Use Persian digits: `۲۰۲۶`.
    pub persian: bool,
    /// Also convert the decimal and thousands separators between digits.
    pub separators: bool,
}

/// Converts Western digits to Arabic ones: `2026` becomes `٢٠٢٦`.
pub fn to_arabic_digits(text: &str) -> String {
    to_arabic_digits_with(text, DigitOptions::default())
}

/// [`to_arabic_digits`] with options.
pub fn to_arabic_digits_with(text: &str, options: DigitOptions) -> String {
    let digits = if options.persian { PERSIAN_DIGITS } else { ARABIC_DIGITS };
    let s: Vec<char> = text.chars().map(|c| c.to_digit(10).map_or(c, |d| digits[d as usize])).collect();
    if options.separators {
        between_digits(s, digits[0], [('.', '٫'), (',', '٬')])
    } else {
        s.into_iter().collect()
    }
}

fn between_digits(mut s: Vec<char>, zero: char, swaps: [(char, char); 2]) -> String {
    let digit = |c: char| (c as u32).wrapping_sub(zero as u32) <= 9;
    for i in 1..s.len().saturating_sub(1) {
        if digit(s[i - 1]) && digit(s[i + 1]) {
            if let Some((_, to)) = swaps.iter().find(|(from, _)| *from == s[i]) {
                s[i] = *to;
            }
        }
    }
    s.into_iter().collect()
}

/// Whether the text contains Arabic letters.
pub fn is_arabic(text: &str) -> bool {
    text.chars().any(|c| matches!(c, '\u{0600}'..='\u{06FF}' | '\u{0750}'..='\u{077F}' | '\u{08A0}'..='\u{08FF}'))
}

/// The keyboard layout that [`fix_keyboard_to`] converts to.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Language {
    /// `hgvdhq` becomes `الرياض`.
    Arabic,
    /// The opposite direction.
    English,
}

/// Repairs text that was typed with the wrong keyboard layout, and works out
/// the direction from the text.
///
/// ```
/// assert_eq!(arabic_match::fix_keyboard("hgvdhq"), "الرياض");
/// ```
pub fn fix_keyboard(text: &str) -> String {
    let to = if has_arabic(text) && !has_latin(text) { Language::English } else { Language::Arabic };
    fix_keyboard_to(text, to)
}

/// [`fix_keyboard`] in a given direction.
pub fn fix_keyboard_to(text: &str, to: Language) -> String {
    let s: Vec<char> = text.chars().collect();
    let mut out = String::with_capacity(text.len() * 2);
    let mut i = 0;
    while i < s.len() {
        let c = s[i];
        i += 1;
        if to == Language::Arabic {
            let lower = || {
                let mut l = c.to_lowercase();
                if l.len() == 1 {
                    l.next().and_then(to_arabic_key)
                } else {
                    None
                }
            };
            match to_arabic_key(c).or_else(lower) {
                Some(ar) => out.push_str(ar),
                None => out.push(c),
            }
        } else if let Some(en) = s.get(i - 1..=i).and_then(to_english_key) {
            out.push(en); // لا ، لأ ...
            i += 1;
        } else {
            out.push(to_english_key(&[c]).unwrap_or(c));
        }
    }
    out
}
