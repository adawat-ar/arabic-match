# arabic-match for Go

Arabic text normalization and fuzzy matching for Go, with no dependencies. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

تخلي برنامجك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومطابقة الأسماء. بدون أي مكتبات خارجية.

```bash
go get github.com/adawat-ar/arabic-match/go
```

## الاستخدام

```go
import arabicmatch "github.com/adawat-ar/arabic-match/go"

arabicmatch.Normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦") // "قال مصطفي المدرسه 2026"

arabicmatch.IsMatch("مدرسه", "مدرسة")     // true
arabicmatch.IsMatch("برشلونا", "برشلونة") // true   (خطأ حرف واحد)
arabicmatch.IsMatch("قطر", "قطن")         // false  (الكلمات القصيرة لازم تطابق)
arabicmatch.IsMatch("ظابط", "ضابط")       // true   (ض وظ حروف متشابهة)
arabicmatch.IsMatch("hgvdhq", "الرياض")   // true   (الكيبورد كان على الإنجليزي)

arabicmatch.FixKeyboard("hgvdhq")         // "الرياض"
```

### مطابقة الأسماء

استخدم وضع الأسماء لأي قائمة أسماء ناس: موظفين، مرضى، عملاء، طلاب. يقبل اختلافات الكتابة بس، ويرفض الأسماء المتقاربة:

```go
names := arabicmatch.MatchOptions{Names: true}

arabicmatch.IsMatch("عبدالرحمن", "عبد الرحمن", names) // true
arabicmatch.IsMatch("محمد", "محمود", names)           // false
arabicmatch.IsMatch("Mo7amed", "محمد", names)         // true
arabicmatch.IsMatch("Hassan", "حسين", names)          // false
```

### البحث في قائمة

```go
cities := []string{"جدة", "الرياض", "الدمام"}

if best, ok := arabicmatch.FindBest("الرايض", cities); ok {
	fmt.Println(best.Value, best.Index) // الرياض 1
}
for _, m := range arabicmatch.Search("جده", cities) {
	fmt.Println(m.Index, m.Value, m.Score) // 0 جدة 0
}
```

`Index` هو مكان العنصر في قائمتك. وإذا للعنصر أسماء بديلة استخدم `FindBestCandidate` و`SearchCandidates` مع `[]Candidate{{Value: "...", Aliases: ...}}`.

البحث يمر على القائمة في الذاكرة. إذا بياناتك في قاعدة بيانات كبيرة، خزّن ناتج `Normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج. ولـ PostgreSQL فيه [نسخة تشتغل داخل القاعدة نفسها](https://github.com/adawat-ar/arabic-match/tree/main/sql).

### التظليل

```go
arabicmatch.HighlightHTML("ذهبت إلى الرياض", "الرياض") // "ذهبت إلى <mark>الرياض</mark>"
```

باقي الدوال: `Similarity` و`Distance` و`IsSameName` و`TranslitDistance` و`Highlight` و`NormalizeDigits` و`ToArabicDigits` و`RemoveDiacritics` و`RemoveTatweel` و`IsArabic` و`AreConfusable`.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
