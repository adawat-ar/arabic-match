# arabic-match

Arabic text normalization and fuzzy matching for Rust. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

تخلي برنامجك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومطابقة الأسماء. 

```bash
cargo add arabic-match
```

## الاستخدام

```rust
use arabic_match::{fix_keyboard, is_match, normalize};

assert_eq!(normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦"), "قال مصطفي المدرسه 2026");

assert!(is_match("مدرسه", "مدرسة"));
assert!(is_match("برشلونا", "برشلونة")); // خطأ حرف واحد
assert!(!is_match("قطر", "قطن"));        // الكلمات القصيرة لازم تطابق
assert!(is_match("ظابط", "ضابط"));       // ض وظ حروف متشابهة
assert!(is_match("hgvdhq", "الرياض"));   // الكيبورد كان على الإنجليزي

assert_eq!(fix_keyboard("hgvdhq"), "الرياض");
```

### مطابقة الأسماء

استخدم وضع الأسماء لأي قائمة أسماء ناس: موظفين، مرضى، عملاء، طلاب. يقبل اختلافات الكتابة بس، ويرفض الأسماء المتقاربة:

```rust
use arabic_match::{is_match_with, MatchOptions};

let names = MatchOptions::names();
assert!(is_match_with("عبدالرحمن", "عبد الرحمن", &names));
assert!(!is_match_with("محمد", "محمود", &names));
assert!(is_match_with("Mo7amed", "محمد", &names));
assert!(!is_match_with("Hassan", "حسين", &names));
```

### البحث في قائمة

```rust
use arabic_match::{find_best, search};

let cities = ["جدة", "الرياض", "الدمام"];

let best = find_best("الرايض", &cities).unwrap();
assert_eq!((best.value.as_str(), best.index), ("الرياض", 1));

for m in search("جده", &cities) {
    println!("{} {} {}", m.index, m.value, m.score); // 0 جدة 0
}
```

`index` هو مكان العنصر في قائمتك. وتقدر تطبّق `Item` على نوعك وتبحث في قائمة كائنات مباشرة، أو تستخدم `Candidate::new("...", ["اسم بديل"])`.

البحث يمر على القائمة في الذاكرة. إذا بياناتك في قاعدة بيانات كبيرة، خزّن ناتج `normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج. ولـ PostgreSQL فيه [نسخة تشتغل داخل القاعدة نفسها](https://github.com/adawat-ar/arabic-match/tree/main/sql).

### التظليل

```rust
use arabic_match::highlight_html;

assert_eq!(highlight_html("ذهبت إلى الرياض", "الرياض"), "ذهبت إلى <mark>الرياض</mark>");
```

باقي الدوال: `similarity` و`distance` و`is_same_name` و`translit_distance` و`highlight` و`normalize_digits` و`to_arabic_digits` و`remove_diacritics` و`remove_tatweel` و`is_arabic` و`are_confusable`. والدوال اللي تنتهي بـ `_with` تاخذ خيارات.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
