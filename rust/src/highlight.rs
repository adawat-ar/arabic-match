use crate::letters::is_word;
use crate::matcher::{is_match_with, MatchOptions};
use crate::normalize::{apply, clean, NormalizeOptions};

/// A piece of a highlighted text.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Part {
    /// Exactly as in the original text.
    pub text: String,
    /// Whether this piece is the match.
    pub is_match: bool,
}

/// How to highlight.
#[derive(Debug, Clone)]
pub struct HighlightOptions {
    /// Accept spelling mistakes.
    pub fuzzy: bool,
    /// The HTML tag for [`highlight_html_with`].
    pub tag: String,
    /// How to match the words.
    pub matching: MatchOptions,
}

impl Default for HighlightOptions {
    fn default() -> Self {
        Self { fuzzy: true, tag: "mark".to_owned(), matching: MatchOptions::default() }
    }
}

/// Finds the query inside a text, even with diacritics or spelling mistakes,
/// and returns the text in parts. The original text is not changed.
pub fn highlight(text: &str, query: &str) -> Vec<Part> {
    highlight_with(text, query, &HighlightOptions::default())
}

/// [`highlight`] with options.
pub fn highlight_with(text: &str, query: &str, options: &HighlightOptions) -> Vec<Part> {
    if text.is_empty() {
        return Vec::new();
    }
    let whole = || vec![Part { text: text.to_owned(), is_match: false }];
    // تطبيع كل حرف لحاله (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
    let char_options = NormalizeOptions { punctuation: false, spaces: false, ..Default::default() };
    let char_key = |c: char| apply(c.encode_utf8(&mut [0; 4]), &char_options, false);
    let q: Vec<char> = query.chars().map(char_key).collect::<String>().chars().collect();
    let q = clean(&q, false, true);
    if q.is_empty() {
        return whole();
    }

    // النص بعد التطبيع، ومع كل حرف مكانه في الأصل
    let src: Vec<char> = text.chars().collect();
    let keys: Vec<String> = src.iter().map(|&c| char_key(c)).collect();
    let (flat, place): (Vec<char>, Vec<usize>) =
        keys.iter().enumerate().flat_map(|(i, k)| k.chars().map(move |c| (c, i))).unzip();
    // 1) تطابق مباشر بعد التطبيع
    let exact: Vec<(usize, usize)> = flat
        .windows(q.len())
        .enumerate()
        .filter(|(_, w)| *w == q)
        .map(|(at, w)| (place[at], place[at + w.len() - 1] + 1))
        .collect();
    let mut spans = exact.clone();
    // 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
    if options.fuzzy {
        let matching = MatchOptions { keyboard: false, ..options.matching.clone() };
        let count = q.iter().filter(|&&c| c == ' ').count() + 1;
        for w in word_spans(&src).windows(count) {
            let (a, b) = (w[0].0, w[count - 1].1);
            if exact.iter().any(|&(x, y)| x < b && y > a) {
                continue; // فيها تطابق مباشر: نكتفي فيه
            }
            if is_match_with(&src[a..b].iter().collect::<String>(), query, &matching) {
                spans.push((a, b));
            }
        }
    }
    if spans.is_empty() {
        return whole();
    }

    // نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
    spans.sort_by_key(|s| s.0);
    let mut merged: Vec<(usize, usize)> = Vec::new();
    for (start, mut end) in spans {
        while end < src.len() && keys[end].is_empty() && is_word(src[end]) {
            end += 1;
        }
        match merged.last_mut() {
            Some(last) if start <= last.1 => last.1 = last.1.max(end),
            _ => merged.push((start, end)),
        }
    }
    let mut parts = Vec::new();
    let mut push = |from: usize, to: usize, is_match| {
        if to > from {
            parts.push(Part { text: src[from..to].iter().collect(), is_match });
        }
    };
    let mut pos = 0;
    for (start, end) in merged {
        push(pos, start, false);
        push(start, end, true);
        pos = end;
    }
    push(pos, src.len(), false);
    parts
}

/// Returns the text as escaped HTML with the match inside `<mark>`.
///
/// ```
/// let html = arabic_match::highlight_html("ذهبت إلى الرياض", "الرياض");
/// assert_eq!(html, "ذهبت إلى <mark>الرياض</mark>");
/// ```
pub fn highlight_html(text: &str, query: &str) -> String {
    highlight_html_with(text, query, &HighlightOptions::default())
}

/// [`highlight_html`] with options.
pub fn highlight_html_with(text: &str, query: &str, options: &HighlightOptions) -> String {
    let mut out = String::with_capacity(text.len() + 16);
    for part in highlight_with(text, query, options) {
        if part.is_match {
            out.extend(["<", &options.tag, ">"]);
        }
        for c in part.text.chars() {
            match c {
                '&' => out.push_str("&amp;"),
                '<' => out.push_str("&lt;"),
                '>' => out.push_str("&gt;"),
                '"' => out.push_str("&quot;"),
                '\'' => out.push_str("&#39;"),
                c => out.push(c),
            }
        }
        if part.is_match {
            out.extend(["</", &options.tag, ">"]);
        }
    }
    out
}

fn word_spans(s: &[char]) -> Vec<(usize, usize)> {
    let mut words = Vec::new();
    let mut i = 0;
    while i < s.len() {
        let j = i + s[i..].iter().take_while(|&&c| is_word(c)).count();
        if j > i {
            words.push((i, j));
        }
        i = j.max(i + 1);
    }
    words
}
