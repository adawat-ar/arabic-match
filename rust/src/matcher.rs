use crate::letters::{are_confusable, has_arabic, has_latin, is_space};
use crate::names::{translit_distance, SAME_NAME};
use crate::normalize::{apply, fix_keyboard, NormalizeOptions};

/// How to match. The default is recommended for general text.
#[derive(Debug, Clone)]
pub struct MatchOptions {
    /// A strict mode for people's names. It accepts spelling variants and Latin
    /// spellings, but rejects similar names such as `محمد` and `محمود`.
    pub names: bool,
    /// The number of mistakes allowed for a word of the given length.
    pub tolerance: fn(usize) -> f64,
    /// Generic words, such as `مدينة`, that [`find_best`] does not accept on
    /// their own unless they are the whole name.
    pub ignore_alone: Vec<String>,
    /// Let [`find_best`] return a result when two items match equally well.
    pub allow_ties: bool,
    /// Also try the query as if it was typed with the wrong keyboard layout.
    pub keyboard: bool,
    /// Also try the query without letters before "ال": `بالرياض`. `None` means
    /// on, except with `names`.
    pub prefixes: Option<bool>,
    /// Also try the query without a leading و ب ل ف: `وجدة`.
    pub conjunctions: bool,
    /// The normalization applied before comparing.
    pub normalize: NormalizeOptions,
}

impl Default for MatchOptions {
    fn default() -> Self {
        Self {
            names: false,
            tolerance: default_tolerance,
            ignore_alone: Vec::new(),
            allow_ties: false,
            keyboard: true,
            prefixes: None,
            conjunctions: false,
            normalize: NormalizeOptions::default(),
        }
    }
}

impl MatchOptions {
    /// The strict mode for people's names.
    pub fn names() -> Self {
        Self { names: true, ..Self::default() }
    }
}

/// How a match was found.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Via {
    /// The text itself.
    Text,
    /// After removing letters before the word: `بالرياض`.
    Prefix,
    /// After fixing the keyboard layout.
    Keyboard,
    /// An Arabic name against a Latin one.
    Transliteration,
}

/// One result.
#[derive(Debug, Clone, PartialEq)]
pub struct Match {
    /// The text of the item.
    pub value: String,
    /// The position of the item in the list.
    pub index: usize,
    /// 0 is an exact match, and lower is better.
    pub score: f64,
    /// How the match was found.
    pub via: Via,
}

impl Match {
    /// Whether the texts are equal after normalization.
    pub fn is_exact(&self) -> bool {
        self.score == 0.0
    }
}

/// An item with alternative names.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Candidate {
    /// The main name, returned in [`Match::value`].
    pub value: String,
    /// Other names that also count.
    pub aliases: Vec<String>,
}

impl Candidate {
    /// An item with its alternative names.
    pub fn new<S: Into<String>>(value: impl Into<String>, aliases: impl IntoIterator<Item = S>) -> Self {
        Self { value: value.into(), aliases: aliases.into_iter().map(Into::into).collect() }
    }
}

/// Something that can be searched: a string, or a [`Candidate`] with aliases.
pub trait Item {
    /// The main name.
    fn value(&self) -> &str;
    /// Other names that also count.
    fn aliases(&self) -> &[String] {
        &[]
    }
}

impl Item for &str {
    fn value(&self) -> &str {
        self
    }
}

impl Item for String {
    fn value(&self) -> &str {
        self
    }
}

impl Item for Candidate {
    fn value(&self) -> &str {
        &self.value
    }
    fn aliases(&self) -> &[String] {
        &self.aliases
    }
}

/// The number of spelling mistakes allowed for a word length.
pub fn default_tolerance(length: usize) -> f64 {
    match length {
        0..=3 => 0.0,
        4..=6 => 1.0,
        _ => 2.0,
    }
}

/// Whether two texts are the same, allowing for spelling mistakes.
///
/// ```
/// use arabic_match::is_match;
/// assert!(is_match("مدرسه", "مدرسة"));
/// assert!(!is_match("قطر", "قطن"));
/// ```
pub fn is_match(a: &str, b: &str) -> bool {
    is_match_with(a, b, &MatchOptions::default())
}

/// [`is_match`] with options.
pub fn is_match_with(a: &str, b: &str, options: &MatchOptions) -> bool {
    find_best_with(a, &[b], options).is_some()
}

/// Returns the closest item in a list, or `None` when nothing is close enough
/// or two items match equally well.
pub fn find_best<T: Item>(query: &str, items: &[T]) -> Option<Match> {
    find_best_with(query, items, &MatchOptions::default())
}

/// [`find_best`] with options.
pub fn find_best_with<T: Item>(query: &str, items: &[T], options: &MatchOptions) -> Option<Match> {
    let m = Matcher::new(query, options);
    let base = &m.variants[0].whole;
    if base.chars.len() < 2 {
        return None;
    }
    let hits = m.hits(items, false);
    let mut best = hits.first()?;
    for h in &hits {
        if h.rank < best.rank {
            best = h;
        }
    }
    if best.score > 0.0 {
        let generic = options.ignore_alone.iter().any(|w| m.norm(w, true) == base.text);
        let tie = hits.iter().any(|h| h.index != best.index && h.score == best.score);
        if generic || (tie && !options.allow_ties) {
            return None;
        }
    }
    Some(best.to_match(items))
}

/// Filters a list by a query and sorts it from the closest to the furthest.
///
/// ```
/// let found = arabic_match::search("رياض", &["جدة", "الرياض", "الدمام"]);
/// assert_eq!(found[0].value, "الرياض");
/// ```
pub fn search<T: Item>(query: &str, items: &[T]) -> Vec<Match> {
    search_with(query, items, &MatchOptions::default())
}

/// [`search`] with options.
pub fn search_with<T: Item>(query: &str, items: &[T], options: &MatchOptions) -> Vec<Match> {
    let m = Matcher::new(query, options);
    if m.variants[0].whole.chars.is_empty() {
        return Vec::new();
    }
    let mut hits = m.hits(items, true);
    // عند التساوي: الأقرب في الطول
    hits.sort_by(|a, b| a.rank.total_cmp(&b.rank).then(a.gap.cmp(&b.gap)));
    hits.iter().map(|h| h.to_match(items)).collect()
}

/// كلمة أو جملة بعد التطبيع، مع اللي نحتاجه في المقارنة
struct Phrase {
    text: String,
    chars: Vec<char>,
    /// الطول بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
    core: usize,
}

impl Phrase {
    fn new(text: String) -> Self {
        let chars: Vec<char> = text.chars().collect();
        let articles = (0..chars.len().saturating_sub(3))
            .filter(|&i| {
                chars[i] == 'ا'
                    && chars[i + 1] == 'ل'
                    && (i == 0 || chars[i - 1] == ' ')
                    && !is_space(chars[i + 2])
                    && !is_space(chars[i + 3])
            })
            .count();
        let core = chars.len() - 2 * articles;
        Self { text, chars, core }
    }

    /// الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
    fn compact(text: &str) -> Self {
        let joined = text.replace(' ', "");
        let mut out = String::with_capacity(joined.len());
        let mut rest = joined.as_str();
        while let Some(c) = rest.chars().next() {
            let head = ["عبد", "ابو", "ابي", "ام"]
                .into_iter()
                .find(|h| rest.strip_prefix(h).is_some_and(|r| r.starts_with("ال")));
            let (keep, skip) = match head {
                Some(h) => (h.len(), h.len() + "ال".len()),
                None => (c.len_utf8(), c.len_utf8()),
            };
            out.push_str(&rest[..keep]);
            rest = &rest[skip..];
        }
        Self::new(out)
    }
}

struct Variant {
    whole: Phrase,
    compact: Phrase,
    tokens: Vec<Phrase>,
    penalty: f64,
    via: Via,
}

struct Hit {
    index: usize,
    score: f64,
    /// نرتّب عليه
    rank: f64,
    via: Via,
    gap: usize,
}

impl Hit {
    fn to_match<T: Item>(&self, items: &[T]) -> Match {
        Match { value: items[self.index].value().to_owned(), index: self.index, score: self.score, via: self.via }
    }
}

/// اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
const PART_PENALTY: f64 = 4.5;

struct Matcher<'a> {
    query: &'a str,
    options: &'a MatchOptions,
    variants: Vec<Variant>,
    length: usize,
    latin: bool,
    arabic: bool,
}

impl<'a> Matcher<'a> {
    fn new(query: &'a str, options: &'a MatchOptions) -> Self {
        let latin = has_latin(query);
        let arabic = has_arabic(query);
        let mut m =
            Self { query, options, variants: Vec::new(), length: 0, latin: latin && !arabic, arabic: arabic && !latin };
        let base = m.norm(query, true);
        m.push(base.clone(), 0.0, Via::Text);
        m.add(m.norm(query, false), 0.0, Via::Text); // نقارن كمان مع "ال" (المانيا = ألمانيا)
        m.length = m.variants[m.variants.len() - 1].whole.chars.len();
        if options.prefixes.unwrap_or(!options.names) {
            m.add(strip_prefix(&base, article_prefix), 1.0, Via::Prefix);
            // و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
            if options.conjunctions {
                m.add(strip_prefix(&base, conjunction), 1.0, Via::Prefix);
            }
        }
        if options.keyboard && (m.latin || m.arabic) {
            m.add(m.norm(&fix_keyboard(query), true), 1.0, Via::Keyboard);
        }
        m
    }

    fn norm(&self, text: &str, article: bool) -> String {
        let o = &self.options.normalize;
        apply(text, o, article && o.article.unwrap_or(true))
    }

    fn add(&mut self, text: String, penalty: f64, via: Via) {
        if text.chars().count() >= 2 && self.variants.iter().all(|v| v.whole.text != text) {
            self.push(text, penalty, via);
        }
    }

    fn push(&mut self, text: String, penalty: f64, via: Via) {
        let tokens = text.split(' ').map(|t| Phrase::new(t.to_owned())).filter(|t| t.chars.len() >= 3).collect();
        self.variants.push(Variant { compact: Phrase::compact(&text), whole: Phrase::new(text), tokens, penalty, via });
    }

    fn hits<T: Item>(&self, items: &[T], searching: bool) -> Vec<Hit> {
        items
            .iter()
            .enumerate()
            .filter_map(|(index, item)| {
                let mut names = vec![item.value()];
                names.extend(item.aliases().iter().map(String::as_str));
                names.retain(|n| !n.is_empty());
                self.score(index, &names, searching)
            })
            .collect()
    }

    fn score(&self, index: usize, names: &[&str], searching: bool) -> Option<Hit> {
        let mut best = Hit { index, score: f64::INFINITY, rank: f64::INFINITY, via: Via::Text, gap: usize::MAX };
        let mut keys: Vec<String> = Vec::with_capacity(names.len() * 2);
        for article in [true, false] {
            for name in names {
                let key = self.norm(name, article);
                if !keys.contains(&key) {
                    keys.push(key);
                }
            }
        }
        for key in keys {
            let compact = Phrase::compact(&key);
            let key = Phrase::new(key);
            best.gap = best.gap.min(key.chars.len().abs_diff(self.length));
            for v in &self.variants {
                let (mut d, part) = self.pair(v, &key, &compact, searching);
                if searching && d == f64::INFINITY && !v.whole.text.is_empty() && key.text.starts_with(&v.whole.text) {
                    d = 2.0; // بداية الكلمة تكفي في البحث
                }
                d += v.penalty;
                let rank = d + if part { PART_PENALTY } else { 0.0 };
                if rank < best.rank {
                    (best.score, best.rank, best.via) = (d, rank, v.via);
                }
            }
        }
        if self.options.names {
            let d = self.transliterated(names);
            if d < best.rank {
                (best.score, best.rank, best.via) = (d, d, Via::Transliteration);
            }
        }
        (best.score < f64::INFINITY).then_some(best)
    }

    /// درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة:
    /// 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
    /// 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، INFINITY ما فيه تطابق
    fn pair(&self, v: &Variant, key: &Phrase, key_compact: &Phrase, searching: bool) -> (f64, bool) {
        let whole = &v.whole;
        if whole.text == key.text || v.compact.text == key_compact.text {
            return (0.0, false);
        }
        let n = key.chars.len();
        // "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
        let part = (key_compact.chars.len() as f64) < v.compact.chars.len() as f64 * 0.6;
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        let inside = if self.options.names {
            n >= 3 && contains_word(&whole.text, &key.text)
        } else {
            n >= 4 && whole.text.contains(&key.text)
        };
        if inside || (n >= 3 && v.tokens.iter().any(|t| t.text == key.text)) {
            return (1.0, part);
        }
        if whole.chars.len() >= 4 && contains_word(&key.text, &whole.text) {
            return (2.0, false);
        }
        let mut best = (f64::INFINITY, false);
        if v.compact.chars.len() >= 3 && key_compact.chars.len() >= 3 {
            best.0 = self.near(&v.compact, key_compact, searching);
        }
        if n >= 3 {
            for t in v.tokens.iter().filter(|t| t.text != whole.text) {
                let d = self.near(t, key, false);
                if d < best.0 {
                    best = (d, part);
                }
            }
        }
        best
    }

    /// loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
    fn near(&self, a: &Phrase, b: &Phrase, loose: bool) -> f64 {
        let shortest = a.core.min(b.core);
        let limit = if self.options.names {
            // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
            if shortest <= 6 {
                0.5
            } else {
                1.0
            }
        } else {
            let (x, y) = ((self.options.tolerance)(a.core), (self.options.tolerance)(b.core));
            let limit = if loose { x.max(y) } else { x.min(y) };
            if limit == 0.0 && shortest >= 3 {
                0.5 // الكلمات القصيرة تقبل حرف شبيه واحد بس
            } else {
                limit
            }
        };
        // فرق الطول لحاله يتعدّى المسموح
        if a.chars.len().abs_diff(b.chars.len()) as f64 * 0.5 > limit {
            return f64::INFINITY;
        }
        let d = edit_distance(&a.chars, &b.chars, self.options.names, true, limit);
        if d <= limit {
            3.0 + d
        } else {
            f64::INFINITY
        }
    }

    /// اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
    fn transliterated(&self, names: &[&str]) -> f64 {
        let mut best = f64::INFINITY;
        for name in names {
            let (arabic, latin) = (has_arabic(name), has_latin(name));
            let d = if self.latin && arabic && !latin {
                translit_distance(self.query, name)
            } else if self.arabic && latin && !arabic {
                translit_distance(name, self.query)
            } else {
                continue;
            };
            if d <= SAME_NAME {
                best = best.min(3.0 + d);
            }
        }
        best
    }
}

/// حروف قبل "ال": بالرياض، والرياض، للمدرسة
fn article_prefix(s: &[char]) -> usize {
    match s {
        ['و' | 'ف' | 'ب' | 'ك', 'ا', 'ل', ..] => 3,
        ['ل', 'ل', ..] => 2,
        _ => 0,
    }
}

fn conjunction(s: &[char]) -> usize {
    usize::from(matches!(s, ['و' | 'ب' | 'ل' | 'ف', ..]))
}

/// يحذف البادئة من أول كل كلمة إذا باقي بعدها 3 حروف على الأقل
fn strip_prefix(text: &str, prefix: fn(&[char]) -> usize) -> String {
    let s: Vec<char> = text.chars().collect();
    let mut out = String::with_capacity(text.len());
    let mut i = 0;
    while i < s.len() {
        if i == 0 || is_space(s[i - 1]) {
            let n = prefix(&s[i..]);
            if n > 0 && s.get(i + n..i + n + 3).is_some_and(|next| !next.iter().any(|&c| is_space(c))) {
                i += n;
            }
        }
        out.push(s[i]);
        i += 1;
    }
    out
}

fn contains_word(text: &str, word: &str) -> bool {
    text.contains(word) && format!(" {text} ").contains(&format!(" {word} "))
}

/// How [`distance`] counts mistakes.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum DistanceMode {
    /// The ordinary Levenshtein distance.
    #[default]
    Plain,
    /// A similar letter, a missing "ء" or a doubled letter (`جددة`) counts as
    /// half a mistake, and swapping two neighbors (`الرايض`) counts as one.
    Confusable,
    /// Any change other than a similar letter or "ء" counts as 10, which means
    /// a different name.
    Names,
}

/// Counts the edits between two texts.
pub fn distance(a: &str, b: &str, mode: DistanceMode) -> f64 {
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    edit_distance(&a, &b, mode == DistanceMode::Names, mode != DistanceMode::Plain, f64::INFINITY)
}

/// limit: إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع INFINITY
fn edit_distance(a: &[char], b: &[char], names: bool, weighted: bool, limit: f64) -> f64 {
    let hard = if names { 10.0 } else { 1.0 };
    let typing = weighted && !names; // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
                                     // تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
    let cost = |s: &[char], i: usize| {
        if (weighted && s[i] == 'ء') || (typing && i > 0 && s[i] == s[i - 1]) {
            0.5
        } else {
            hard
        }
    };
    let mut before = vec![0.0f64; b.len() + 1];
    let mut prev = before.clone();
    let mut cur = before.clone();
    for j in 0..b.len() {
        prev[j + 1] = prev[j] + cost(b, j);
    }
    let mut low = 0.0;
    for (i, &x) in a.iter().enumerate() {
        let w = cost(a, i);
        cur[0] = prev[0] + w;
        let mut row_min = cur[0];
        for (j, &y) in b.iter().enumerate() {
            let mut d = prev[j];
            if x != y {
                d += if weighted && are_confusable(x, y) { 0.5 } else { hard };
                if typing && i > 0 && j > 0 && x == b[j - 1] && y == a[i - 1] {
                    d = d.min(before[j - 1] + 1.0);
                }
            }
            d = d.min(prev[j + 1] + w).min(cur[j] + cost(b, j));
            cur[j + 1] = d;
            row_min = row_min.min(d);
        }
        if row_min > limit && low > limit {
            return f64::INFINITY;
        }
        low = row_min;
        std::mem::swap(&mut before, &mut prev);
        std::mem::swap(&mut prev, &mut cur);
    }
    prev[b.len()]
}

/// How alike two texts are after normalization, from 0 to 1.
pub fn similarity(a: &str, b: &str) -> f64 {
    similarity_with(a, b, &NormalizeOptions::default())
}

/// [`similarity`] with options.
pub fn similarity_with(a: &str, b: &str, options: &NormalizeOptions) -> f64 {
    let form =
        |s| -> Vec<char> { apply(s, options, options.article.unwrap_or(true)).chars().filter(|&c| c != ' ').collect() };
    let (x, y) = (form(a), form(b));
    let length = x.len().max(y.len());
    if length == 0 {
        return 1.0;
    }
    1.0 - edit_distance(&x, &y, false, true, f64::INFINITY) / length as f64
}
