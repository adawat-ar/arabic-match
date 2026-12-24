# ArabicMatch

Arabic text normalization and fuzzy matching for .NET, with no dependencies. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

مكتبة C# تخلي نظامك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومطابقة الأسماء. بدون أي مكتبات خارجية.

تشتغل على .NET 8 وأحدث، وعلى .NET Framework 4.7.2 وأحدث (عن طريق .NET Standard 2.0).

```bash
dotnet add package ArabicMatch
```

## الاستخدام

```csharp
using ArabicMatch;

Arabic.Normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦"); // "قال مصطفي المدرسه 2026"

Arabic.IsMatch("مدرسه", "مدرسة");     // true
Arabic.IsMatch("برشلونا", "برشلونة"); // true   (خطأ حرف واحد)
Arabic.IsMatch("قطر", "قطن");         // false  (الكلمات القصيرة لازم تطابق)
Arabic.IsMatch("ظابط", "ضابط");       // true   (ض وظ حروف متشابهة)
Arabic.IsMatch("hgvdhq", "الرياض");   // true   (الكيبورد كان على الإنجليزي)

Arabic.FixKeyboard("hgvdhq");         // "الرياض"
```

### مطابقة الأسماء

استخدم `Names = true` لأي قائمة أسماء ناس: موظفين، مرضى، عملاء، طلاب. يقبل اختلافات الكتابة بس، ويرفض الأسماء المتقاربة:

```csharp
var names = new MatchOptions { Names = true };

Arabic.IsMatch("عبدالرحمن", "عبد الرحمن", names); // true
Arabic.IsMatch("محمد", "محمود", names);           // false
Arabic.IsMatch("Mo7amed", "محمد", names);         // true
Arabic.IsMatch("Hassan", "حسين", names);          // false
```

### البحث في قائمة كائنات

```csharp
var best = Arabic.FindBest("عبدالله الشمرى", employees, e => e.Name, options: names);
Console.WriteLine(best?.Item.Id);

foreach (var m in Arabic.Search("قهوه", products, p => p.Name).Take(20))
    Console.WriteLine($"{m.Item.Id} {m.Value} {m.Score}");
```

وإذا للعنصر أسماء بديلة: `Arabic.FindBest(query, cities, c => c.Name, c => c.Aliases)`.

البحث يمر على القائمة في الذاكرة. إذا بياناتك في قاعدة بيانات كبيرة، خزّن ناتج `Normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج.

### التظليل

```csharp
Arabic.HighlightHtml("ذهبت إلى الرياض", "الرياض"); // "ذهبت إلى <mark>الرياض</mark>"
```

باقي الدوال: `Similarity` و`Distance` و`IsSameName` و`TranslitDistance` و`Highlight` و`NormalizeDigits` و`ToArabicDigits` و`RemoveDiacritics` و`RemoveTatweel` و`IsArabic` و`AreConfusable`.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
