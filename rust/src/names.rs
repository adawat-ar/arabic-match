//! مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed
//!
//! نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
//! الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
//! أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.

use crate::letters::is_diacritic;

/// الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
fn consonant(u: &str) -> Option<&'static str> {
    Some(match u {
        "b" | "p" => "ب",
        "t" => "تطة",
        "th" => "ثذظت",
        "j" | "dj" => "ج",
        "g" => "جقغك",
        "h" => "حهة",
        "kh" | "5" => "خ",
        "d" => "دض",
        "dh" => "ذضظ",
        "r" => "ر",
        "z" => "زذظ",
        "s" => "سصث",
        "sh" | "ch" => "ش",
        "gh" => "غ",
        "f" | "v" | "ph" => "ف",
        "q" => "قك",
        "k" => "كق",
        "c" => "كقس",
        "l" => "ل",
        "m" => "م",
        "n" => "ن",
        "w" => "و",
        "y" => "ي",
        "2" => "ء",
        "3" => "ع",
        "6" => "ط",
        "7" => "ح",
        "8" => "ق",
        "9" => "ص",
        _ => return None,
    })
}

fn vowel(u: &str) -> Option<char> {
    Some(match u {
        "a" | "aa" => 'a',
        "e" | "i" | "ee" | "ii" | "ei" | "ai" | "ay" | "ie" | "ey" => 'i',
        "o" | "u" | "oo" | "ou" | "uu" | "oe" => 'u',
        _ => return None,
    })
}

fn is_u(u: &str) -> bool {
    vowel(u) == Some('u')
}

const DIPHTHONGS: [&str; 6] = ["ai", "ei", "ay", "ey", "ie", "oe"];
const DIGRAPHS: [&str; 5] = ["kh", "gh", "sh", "th", "dh"];
/// الأطول أول: "أبو" قبل "أ"
const COMPOUND_HEADS: [&str; 8] = ["عبد", "ابو", "أبو", "ابي", "أبي", "ام", "أم", ""];
const SUN_LETTERS: &str = "تثدذرزسشصضطظلن";

#[derive(Clone, Copy, PartialEq)]
enum Kind {
    Consonant,
    Vowel,
    Glottal,
    Other,
    Long,
    TaMarbuta,
    ArticleAlef,
    ArticleLam,
}

#[derive(Clone, Copy)]
struct Latin<'a> {
    text: &'a str,
    kind: Kind,
    /// تكلفة حذفه إذا ما يقابله شي في الاسم الثاني
    drop: f64,
    /// "ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد
    strong_u: bool,
    /// "e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
    weak_e: bool,
}

#[derive(Clone, Copy)]
struct Arabic {
    ch: char,
    kind: Kind,
    drop: f64,
    /// أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
    servant: bool,
}

/// How far a name in Latin letters is from a name in Arabic letters. 0 means
/// the same name.
pub fn translit_distance(latin: &str, arabic: &str) -> f64 {
    let units = arabic_units(arabic);
    let words = latin_words(latin);
    let mut best = f64::INFINITY;
    for split in [false, true] {
        for apart in [false, true] {
            best = best.min(align(&latin_units(&words, split, apart), &units));
        }
    }
    best
}

pub(crate) const SAME_NAME: f64 = 0.6;

/// Whether a Latin spelling and an Arabic name are the same.
///
/// ```
/// assert!(arabic_match::is_same_name("Mohammed", "محمد"));
/// ```
pub fn is_same_name(latin: &str, arabic: &str) -> bool {
    translit_distance(latin, arabic) <= SAME_NAME
}

fn latin_words(text: &str) -> Vec<String> {
    let mut words = vec![String::new()];
    for c in text.chars() {
        for c in c.to_lowercase() {
            let word = words.last_mut().expect("words is never empty");
            match c {
                'y' if word.ends_with('y') => {} // Sayyid ← Sayid
                'a'..='z' | '0'..='9' | '\'' => word.push(c),
                '’' => word.push('\''),
                _ => words.push(String::new()),
            }
        }
    }
    words
}

fn latin_units<'a>(words: &'a [String], split: bool, apart: bool) -> Vec<Latin<'a>> {
    let mut units: Vec<Latin> = Vec::new();
    for word in words {
        for u in latin_word(word, split, apart) {
            // Abdur Rahman ← Abdurahman
            if units.last().map_or(true, |l| l.text != u.text || consonant(u.text).is_none()) {
                units.push(u);
            }
        }
    }
    units
}

/// split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
fn latin_word(s: &str, split: bool, apart: bool) -> Vec<Latin<'_>> {
    let mut units: Vec<Latin> = Vec::with_capacity(s.len());
    let mut i = 0;
    while i < s.len() {
        let mut u = &s[i..s.len().min(i + 2)];
        if (consonant(u).is_none() && vowel(u).is_none()) || (apart && DIGRAPHS.contains(&u)) {
            u = &s[i..i + 1];
        }
        i += u.len();
        let unit = |text, kind, drop| Latin { text, kind, drop, strong_u: false, weak_e: false };
        if split && DIPHTHONGS.contains(&u) {
            // Ismail: "ai" ممكن تكون حرفين (ا ، ي). وحرف منها ما يقابله شي: Hussein ≠ حسن
            units.push(unit(&u[..1], Kind::Vowel, 0.5));
            units.push(unit(if u.ends_with('y') { "i" } else { &u[1..] }, Kind::Vowel, 0.5));
        } else if consonant(u).is_some() {
            if units.last().map_or(true, |l| l.text != u) {
                units.push(unit(u, Kind::Consonant, 1.0)); // mm ← m
            }
        } else if vowel(u).is_some() {
            units.push(unit(u, Kind::Vowel, if u.len() == 1 { 0.0 } else { 1.0 }));
        } else if u == "'" {
            units.push(unit(u, Kind::Glottal, 0.0));
        } else {
            units.push(unit(u, Kind::Other, 1.0));
        }
    }
    mark_written(&mut units);
    units
}

/// حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
/// - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
/// - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
/// - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
/// - "i" قبل "a" في آخرها: Nadia ≠ ندى
fn mark_written(units: &mut [Latin]) {
    let count = units.len();
    let vowels: Vec<usize> = (0..count).filter(|&i| units[i].kind == Kind::Vowel).collect();
    let last_text = units.last().map_or("", |u| u.text);
    let earlier = if vowels.len() > 1 { units[vowels[vowels.len() - 2]].text } else { "" };
    for i in 0..count {
        let u = units[i].text;
        let before = if i > 0 { units[i - 1].text } else { "" };
        let is_last = i + 1 == count;
        // حرف العلة الأخير في الكلمة وبعده حرف واحد
        let closing = vowels.last() == Some(&i) && i + 2 == count;
        if units[i].kind == Kind::Vowel && units[i].drop == 0.0 {
            let inside = u == "a" && i > 1 && !is_last;
            let written = i == 0
                || (is_last && u != "e" && !(before == "h" && u == "a")) // Taha = طه
                || (is_u(u) && closing && !earlier.is_empty() && !is_u(earlier))
                || (inside && before == "y" && (vowels[0] == i || vowels[0] + 2 == i)) // Zyad ، Ziyad
                || (inside && before == "i" && vowels[0] + 1 == i) // Ziad
                || (u == "i" && i + 2 == count && last_text == "a");
            if written {
                units[i].drop = 0.7;
            }
        }
        if u == "h" && is_last {
            units[i].drop = 0.5; // Fatimah
        }
        if u == "w" && !is_last && is_u(units[i + 1].text) {
            units[i].drop = 0.3; // Dawood = داود
        }
        units[i].strong_u = is_u(u) && closing && i > 1;
        units[i].weak_e = u == "e" && closing && earlier == "a" && before != "a";
    }
}

fn arabic_units(text: &str) -> Vec<Arabic> {
    let text: String = text
        .chars()
        .filter(|&c| !is_diacritic(c) && !matches!(c, 'ـ' | '\u{06DD}' | '\u{06DE}' | '\u{06E9}'))
        .map(|c| if ('\u{0621}'..='\u{064A}').contains(&c) { c } else { ' ' })
        .collect();
    let mut all: Vec<Arabic> = Vec::new();
    let mut previous = "";
    for w in text.split_whitespace() {
        let word: Vec<char> = w.chars().collect();
        let (mut start, mut servant) = (0, false);
        // "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
        for head in COMPOUND_HEADS {
            let length = head.chars().count();
            if word.len() < length + 4 || !w.strip_prefix(head).is_some_and(|rest| rest.starts_with("ال")) {
                continue;
            }
            servant = head == "عبد" || (head.is_empty() && previous == "عبد");
            for c in head.chars() {
                let first = all.is_empty();
                all.push(arabic_unit(c, first, false, false));
            }
            all.push(Arabic { ch: 'ا', kind: Kind::ArticleAlef, drop: 0.0, servant });
            all.push(Arabic { ch: 'ل', kind: Kind::ArticleLam, drop: 0.0, servant });
            start = length + 2;
            break;
        }
        let stem = &word[start..];
        for (i, &c) in stem.iter().enumerate() {
            let mut u = arabic_unit(c, i == 0, i + 1 == stem.len(), start > 0);
            u.servant = servant;
            // حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
            if i == 0
                && stem.len() > 1
                && matches!(c, 'ع' | 'ء' | 'أ' | 'إ' | 'آ')
                && matches!(stem[1], 'ا' | 'و' | 'ي')
                && !(stem[1] == 'ا' && stem.last() == Some(&'ي'))
            {
                u.drop = 0.3;
            }
            all.push(u);
        }
        previous = w;
    }
    // الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
    let mut units: Vec<Arabic> = Vec::with_capacity(all.len());
    for (i, &u) in all.iter().enumerate() {
        let doubled = i > 0
            && all[i - 1].ch == u.ch
            && all[i - 1].kind != Kind::ArticleLam
            && !matches!(u.kind, Kind::Long | Kind::ArticleLam);
        if !doubled {
            units.push(u);
        }
    }
    // لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
    for i in 0..units.len() {
        if units[i].kind == Kind::ArticleLam && !units[i].servant {
            let sun = units.get(i + 1).is_some_and(|next| SUN_LETTERS.contains(next.ch));
            units[i].drop = if sun { 0.0 } else { 1.0 };
        }
    }
    units
}

fn arabic_unit(ch: char, first: bool, last: bool, after_al: bool) -> Arabic {
    let (kind, drop) = match ch {
        // علي ≠ عالي ، بس Ismail = إسماعيل
        'ع' | 'ء' | 'أ' | 'إ' | 'آ' | 'ئ' | 'ؤ' => (Kind::Glottal, if first { 0.7 } else { 0.3 }),
        'ا' if first && !after_al => (Kind::Glottal, 0.7),
        'ا' | 'ى' | 'و' | 'ي' => (Kind::Long, 1.0),
        'ة' => (Kind::TaMarbuta, 1.0),
        'ه' if last => (Kind::Consonant, 0.5),
        _ => (Kind::Consonant, 1.0),
    };
    Arabic { ch, kind, drop, servant: false }
}

fn substitute(l: &Latin, a: &Arabic) -> f64 {
    let same = match l.kind {
        Kind::Consonant => consonant(l.text).is_some_and(|s| s.contains(a.ch)),
        Kind::Glottal => a.kind == Kind::Glottal,
        Kind::Vowel => {
            let v = vowel(l.text);
            match (a.kind, a.ch) {
                (Kind::Glottal, ch) if l.strong_u && ch != 'ؤ' => return 0.7,
                (Kind::Glottal | Kind::ArticleAlef, _) => true,
                (Kind::Long, 'ي') if l.weak_e && !a.servant => return 0.7,
                (Kind::Long, 'ي') => v == Some('i'),
                (Kind::Long, 'و') => v == Some('u'),
                (Kind::Long, _) => v == Some('a'),
                // الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
                (kind, ch) => {
                    (kind == Kind::TaMarbuta || (ch == 'ه' && a.drop == 0.5)) && (v == Some('a') || l.text == "e")
                }
            }
        }
        _ => false,
    };
    if same {
        0.0
    } else {
        1.0
    }
}

fn align(latin: &[Latin], arabic: &[Arabic]) -> f64 {
    if latin.is_empty() || arabic.is_empty() {
        return f64::INFINITY;
    }
    let mut prev = vec![0.0f64; arabic.len() + 1];
    let mut cur = prev.clone();
    for (j, a) in arabic.iter().enumerate() {
        prev[j + 1] = prev[j] + a.drop;
        // "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
        if a.kind == Kind::ArticleLam {
            prev[j + 1] = prev[j + 1].min(prev[j - 1]);
        }
    }
    for l in latin {
        cur[0] = prev[0] + l.drop;
        for (j, a) in arabic.iter().enumerate() {
            let mut d = (prev[j + 1] + l.drop).min(cur[j] + a.drop).min(prev[j] + substitute(l, a));
            if a.kind == Kind::ArticleLam {
                d = d.min(cur[j - 1]);
            }
            cur[j + 1] = d;
        }
        std::mem::swap(&mut prev, &mut cur);
    }
    (prev[arabic.len()] * 10.0 + 0.5).floor() / 10.0
}
