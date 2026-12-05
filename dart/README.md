# arabic_match

Arabic text normalization and fuzzy matching for Dart and Flutter. It is the Dart version of the [`arabic-match`](https://www.npmjs.com/package/arabic-match) npm package and gives the same results; both versions are tested against the same 2,500+ cases.

<div dir="rtl">

مكتبة تخلي تطبيقك يفهم إن **"أحمد"** و**"احمد"** و**"أحْمَد"** نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومقارنة الإجابات. نفس مكتبة [arabic-match](https://github.com/adawat-ar/arabic-match) على npm، وتطلع نفس النتائج بالضبط.

- تفهم **الكيبورد الغلط**: `hgvdhq` تصير "الرياض"
- تتسامح مع **الحروف المتشابهة**: "ظابط" تطابق "ضابط"
- تفهم **الأسماء المركّبة**: "عبدالله" = "عبد الله"
- تطابق **الأسماء بين العربي والإنجليزي**: Mohammed = محمد، وترفض Hassan مع حسين
- **تظلل** الكلمة في النص المشكّل بدون ما تخرب تشكيله
- بدون أي مكتبات خارجية، وتشتغل في Flutter (أندرويد وآيفون والويب) وفي Dart

## التثبيت

</div>

```bash
dart pub add arabic_match
# أو في Flutter:
flutter pub add arabic_match
```

<div dir="rtl">

## الاستخدام

</div>

```dart
import 'package:arabic_match/arabic_match.dart';

normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦'); // 'قال مصطفي المدرسه 2026'

isMatch('مدرسه', 'مدرسة');       // true
isMatch('برشلونا', 'برشلونة');   // true  (خطأ حرف واحد)
isMatch('قطر', 'قطن');           // false (الكلمات القصيرة لازم تطابق بالضبط)
isMatch('ظابط', 'ضابط');         // true  (ض وظ حروف متشابهة)
isMatch('hgvdhq', 'الرياض');     // true  (الكيبورد كان على الإنجليزي)
isMatch('بالرياض', 'الرياض');    // true

fixKeyboard('hgvdhq');           // 'الرياض'
toArabicDigits('عام 2026');      // 'عام ٢٠٢٦'

findBest('امريكا', [
  Candidate('الهند'),
  Candidate('الولايات المتحدة', ['أمريكا']),
]); // Match(الولايات المتحدة, score: 0)

searchIn('رياض', ['جدة', 'الرياض', 'الدمام']); // [Match(الرياض, score: 0)]
```

<div dir="rtl">

### مطابقة الأسماء

في وضع الأسماء `names: true` المكتبة تقبل اختلافات **الكتابة** بس، وترفض الأسماء المتقاربة:

</div>

```dart
isMatch('عبدالرحمن', 'عبد الرحمن', names: true); // true
isMatch('محمد', 'محمود', names: true);           // false
isMatch('منير', 'منيرة', names: true);           // false

isSameName('Mohammed', 'محمد');   // true
isSameName('Mo7amed', 'محمد');    // true
isSameName('Hassan', 'حسين');     // false
```

<div dir="rtl">

### التظليل

</div>

```dart
highlight('خُلِقْتَ طَلِيقًا كَطَيْفِ النَّسِيمِ', 'النسيم');
// [خُلِقْتَ طَلِيقًا كَطَيْفِ ][النَّسِيمِ]   ← النص الأصلي بتشكيله، والجزء المطابق match: true

highlightHTML('ذهبت إلى الرياض', 'الرياض'); // 'ذهبت إلى <mark>الرياض</mark>'
```

<div dir="rtl">

## الدوال

| الدالة | وش تسوي |
|---|---|
| `normalize` | تطبيع النص: الهمزات، التاء المربوطة، الألف المقصورة، التشكيل، التطويل، الأرقام، الرموز |
| `isMatch` | هل النصين نفس الشي مع التسامح في الإملاء |
| `findBest` / `findBestIn` | أقرب عنصر من قائمة (أو null) |
| `search` / `searchIn` | تصفية قائمة وترتيبها من الأقرب للأبعد |
| `similarity` | نسبة التشابه من 0 إلى 1 |
| `distance` | عدد التعديلات بين نصين |
| `fixKeyboard` | تصليح النص اللي انكتب والكيبورد على اللغة الغلط |
| `isSameName` / `translitDistance` | الاسم بالإنجليزي مقابل الاسم بالعربي |
| `highlight` / `highlightHTML` | تظليل الكلمة داخل النص |
| `toArabicDigits` / `normalizeDigits` | تحويل الأرقام بين ١٢٣ و 123 |

## الترخيص

MIT

</div>
