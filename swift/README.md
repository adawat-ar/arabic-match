# arabic-match for Swift

Arabic text normalization and fuzzy matching for Swift: iOS, macOS, watchOS, tvOS, visionOS and Linux. No dependencies. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

تخلي تطبيقك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومطابقة الأسماء. بدون أي مكتبات خارجية.

في Xcode: من قائمة File اختر Add Package Dependencies، والصق هذا الرابط:

```
https://github.com/adawat-ar/arabic-match
```

أو في `Package.swift`:

```swift
.package(url: "https://github.com/adawat-ar/arabic-match", from: "0.7.1")
```

ومعها في الـ target: `.product(name: "ArabicMatch", package: "arabic-match")`.

## الاستخدام

```swift
import ArabicMatch

Arabic.normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦") // "قال مصطفي المدرسه 2026"

Arabic.isMatch("مدرسه", "مدرسة")     // true
Arabic.isMatch("برشلونا", "برشلونة") // true   (خطأ حرف واحد)
Arabic.isMatch("قطر", "قطن")         // false  (الكلمات القصيرة لازم تطابق)
Arabic.isMatch("ظابط", "ضابط")       // true   (ض وظ حروف متشابهة)
Arabic.isMatch("hgvdhq", "الرياض")   // true   (الكيبورد كان على الإنجليزي)

Arabic.fixKeyboard("hgvdhq")         // "الرياض"
```

### مطابقة الأسماء

استخدم وضع الأسماء لأي قائمة أسماء ناس: موظفين، مرضى، عملاء، طلاب. يقبل اختلافات الكتابة بس، ويرفض الأسماء المتقاربة:

```swift
Arabic.isMatch("عبدالرحمن", "عبد الرحمن", options: .names) // true
Arabic.isMatch("محمد", "محمود", options: .names)           // false
Arabic.isMatch("Mo7amed", "محمد", options: .names)         // true
Arabic.isMatch("Hassan", "حسين", options: .names)          // false
```

### البحث في قائمة

```swift
struct City { let id: Int, name: String }
let cities = [City(id: 1, name: "جدة"), City(id: 2, name: "الرياض")]

let best = Arabic.findBest("الرايض", in: cities, by: { $0.name })
print(best?.item.id ?? 0) // 2

for m in Arabic.search("جده", in: cities, by: { $0.name }) {
    print(m.item.id, m.value, m.score) // 1 جدة 0.0
}
```

وإذا القائمة نصوص بس، ما تحتاج `by`. وإذا للعنصر أسماء بديلة أضف `aliases:`.

البحث يمر على القائمة في الذاكرة. إذا بياناتك في قاعدة بيانات كبيرة، خزّن ناتج `normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج. ولـ PostgreSQL فيه [نسخة تشتغل داخل القاعدة نفسها](https://github.com/adawat-ar/arabic-match/tree/main/sql).

### التظليل

```swift
Arabic.highlightHTML("ذهبت إلى الرياض", "الرياض") // "ذهبت إلى <mark>الرياض</mark>"

// أجزاء تلوّنها بنفسك في SwiftUI
Arabic.highlight("ذهبت إلى الرياض", "الرياض").map { ($0.text, $0.isMatch) }
```

باقي الدوال: `similarity` و`distance` و`isSameName` و`translitDistance` و`normalizeDigits` و`toArabicDigits` و`removeDiacritics` و`removeTatweel` و`isArabic` و`areConfusable`.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
