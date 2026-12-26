use unicode_general_category::{get_general_category, GeneralCategory as G};

pub const ARABIC_DIGITS: [char; 10] = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
pub const PERSIAN_DIGITS: [char; 10] = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة)
pub const KEEP_AL: [&str; 19] = [
    "المانيا",
    "البانيا",
    "الف",
    "الفين",
    "الاف",
    "الم",
    "الام",
    "البوم",
    "الماس",
    "الاسكا",
    "الو",
    "الان",
    "الكتروني",
    "الكترونيه",
    "الكترونيات",
    "الغاء",
    "الزامي",
    "الزاميه",
    "الله",
];

/// لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ثم الحرف العربي في نفس المكان.
/// الترتيب مهم: أول حرف إنجليزي يفوز لما نرجع من العربي.
const KEYBOARD: [(char, &str); 44] = [
    ('q', "ض"),
    ('w', "ص"),
    ('e', "ث"),
    ('r', "ق"),
    ('t', "ف"),
    ('y', "غ"),
    ('u', "ع"),
    ('i', "ه"),
    ('o', "خ"),
    ('p', "ح"),
    ('[', "ج"),
    (']', "د"),
    ('a', "ش"),
    ('s', "س"),
    ('d', "ي"),
    ('f', "ب"),
    ('g', "ل"),
    ('h', "ا"),
    ('j', "ت"),
    ('k', "ن"),
    ('l', "م"),
    (';', "ك"),
    ('\'', "ط"),
    ('z', "ئ"),
    ('x', "ء"),
    ('c', "ؤ"),
    ('v', "ر"),
    ('b', "لا"),
    ('n', "ى"),
    ('m', "ة"),
    (',', "و"),
    ('.', "ز"),
    ('/', "ظ"),
    ('`', "ذ"),
    ('H', "أ"),
    ('Y', "إ"),
    ('N', "آ"),
    ('G', "لأ"),
    ('T', "لإ"),
    ('B', "لآ"),
    ('?', "؟"),
    ('K', "،"),
    ('P', "؛"),
    ('J', "ـ"),
];

pub fn to_arabic_key(c: char) -> Option<&'static str> {
    KEYBOARD.iter().find(|(en, _)| *en == c).map(|(_, ar)| *ar)
}

pub fn to_english_key(s: &[char]) -> Option<char> {
    KEYBOARD.iter().find(|(_, ar)| ar.chars().eq(s.iter().copied())).map(|(en, _)| en.to_ascii_lowercase())
}

/// Whether two letters are often mixed up, such as `ض` and `ظ`.
pub fn are_confusable(a: char, b: char) -> bool {
    let pair = |x, y| {
        matches!(
            (x, y),
            ('ض', 'ظ')
                | ('ذ', 'ز')
                | ('ذ', 'د')
                | ('ث', 'س')
                | ('ث', 'ت')
                | ('ص', 'س')
                | ('ط', 'ت')
                | ('ق', 'غ')
                | ('ح', 'ه')
        )
    };
    pair(a, b) || pair(b, a)
}

/// التشكيل والعلامات القرآنية والألف الخنجرية
pub fn is_diacritic(c: char) -> bool {
    matches!(c, '\u{0610}'..='\u{061A}' | '\u{064B}'..='\u{065F}' | '\u{0670}'
        | '\u{06D6}'..='\u{06DC}' | '\u{06DF}'..='\u{06E8}' | '\u{06EA}'..='\u{06ED}')
}

pub fn is_alef(c: char) -> bool {
    matches!(c, '\u{0623}' | '\u{0625}' | '\u{0622}' | '\u{0671}')
}

pub fn is_space(c: char) -> bool {
    c == '\u{FEFF}' || (c != '\u{85}' && c.is_whitespace())
}

pub fn is_mark(c: char) -> bool {
    !c.is_ascii() && matches!(get_general_category(c), G::NonspacingMark | G::SpacingMark | G::EnclosingMark)
}

pub fn is_letter(c: char) -> bool {
    if c.is_ascii() || ('\u{0620}'..='\u{064A}').contains(&c) {
        return c.is_alphabetic();
    }
    matches!(
        get_general_category(c),
        G::UppercaseLetter | G::LowercaseLetter | G::TitlecaseLetter | G::ModifierLetter | G::OtherLetter
    )
}

pub fn is_word(c: char) -> bool {
    is_letter(c) || is_mark(c) || c.is_numeric()
}

pub fn has_arabic(s: &str) -> bool {
    s.chars().any(|c| ('\u{0600}'..='\u{06FF}').contains(&c))
}

pub fn has_latin(s: &str) -> bool {
    s.chars().any(|c| c.is_ascii_alphabetic())
}

pub fn western_digit(c: char) -> char {
    let n = match c {
        '٠'..='٩' => c as u32 - '٠' as u32,
        '۰'..='۹' => c as u32 - '۰' as u32,
        _ => return c,
    };
    (b'0' + n as u8) as char
}

/// توحيد خفيف لمقارنة الكلمات بقائمة [`KEEP_AL`]
pub fn light(c: char) -> char {
    match c {
        'ة' => 'ه',
        'ى' => 'ي',
        c if is_alef(c) => 'ا',
        c => c,
    }
}
