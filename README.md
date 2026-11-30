<div dir="rtl">

# arabic-match

مكتبة JavaScript صغيرة ومفتوحة المصدر تخلي برنامجك يفهم إن **"أحمد"** و**"احمد"** و**"أحْمَد"** نفس الكلمة، وتقبل الأخطاء الإملائية البسيطة في البحث ومقارنة الإجابات.

- بدون أي مكتبات خارجية، وحجمها صغير
- تشتغل في المتصفح وفي Node.js
- فيها أنواع TypeScript

**[جرّبها مباشرة في المتصفح](https://adawat-ar.github.io/arabic-match/)**

## ليش؟

الناس تكتب العربي بطرق مختلفة: بهمزة وبدون، بتاء مربوطة أو هاء، بتشكيل أو بدون، بأرقام عربية أو غربية. لو قارنت النصوص مباشرة، البحث يفشل والإجابات الصحيحة تنرفض. هذي المكتبة تحل المشكلة بسطر واحد.

## التثبيت

```bash
npm install arabic-match
```

## الاستخدام

```js
import { normalize, isMatch, findBest, search } from 'arabic-match';

normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦');
// 'قال مصطفي المدرسه 2026'

isMatch('مدرسه', 'مدرسة');         // true
isMatch('برشلونا', 'برشلونة');     // true  (خطأ حرف واحد)
isMatch('قطر', 'قطن');             // false (الكلمات القصيرة لازم تطابق بالضبط)

findBest('امريكا', [
  { value: 'الهند' },
  { value: 'الولايات المتحدة', aliases: ['أمريكا'] },
]);
// { value: 'الولايات المتحدة', index: 1, score: 0, exact: true, ... }

search('رياض', ['جدة', 'الرياض', 'الدمام']);
// [{ value: 'الرياض', score: 0, ... }]
```

ومع CommonJS:

```js
const { normalize } = require('arabic-match');
```

## الدوال

| الدالة | وش تسوي |
|---|---|
| `normalize(text, options?)` | تطبّع النص: الهمزات، التاء المربوطة، الألف المقصورة، التشكيل، التطويل، الأرقام، الرموز |
| `isMatch(a, b, options?)` | هل النصين نفس الشي مع التسامح في الإملاء؟ |
| `findBest(query, candidates, options?)` | تلقى أقرب عنصر للإجابة من قائمة (تدعم الأسماء البديلة) |
| `search(query, candidates, options?)` | تصفّي قائمة وترتبها من الأقرب للأبعد |
| `similarity(a, b)` | نسبة التشابه من 0 إلى 1 |
| `distance(a, b)` | مسافة ليفنشتاين (عدد التعديلات بين نصين) |
| `removeDiacritics(text)` | تشيل التشكيل فقط |
| `removeTatweel(text)` | تشيل التطويل فقط |
| `normalizeDigits(text)` | ٠١٢ ← 012 |
| `isArabic(text)` | هل النص فيه حروف عربية؟ |

### خيارات `normalize`

كلها شغالة افتراضياً ما عدا `article`:

| الخيار | التأثير |
|---|---|
| `diacritics` | إزالة التشكيل |
| `tatweel` | إزالة التطويل |
| `alef` | أ إ آ ٱ ← ا |
| `taMarbuta` | ة ← ه |
| `alefMaqsura` | ى ← ي |
| `hamza` | ؤ ← و ، ئ ← ي |
| `persian` | ک ← ك ، ی ← ي |
| `digits` | الأرقام العربية والفارسية ← 0-9 |
| `punctuation` | إزالة الرموز وعلامات الترقيم |
| `lowercase` | تصغير الحروف اللاتينية |
| `spaces` | دمج المسافات |
| `article` | حذف "ال" التعريف (افتراضي: `false`) |

### خيارات المطابقة (`findBest` و `isMatch`)

| الخيار | الافتراضي | الشرح |
|---|---|---|
| `tolerance` | حسب الطول | عدد الأخطاء المسموحة: 0 للكلمات 3 حروف وأقل، 1 لين 6 حروف، 2 للأطول. تقدر تعطيه رقم أو دالة |
| `ignoreAlone` | `[]` | كلمات عامة (مثل "مدينة") ما تنقبل لوحدها إلا إذا كانت الاسم كامل |
| `allowTies` | `false` | إذا الإجابة طابقت عنصرين بنفس الدرجة، ترجع `null` عشان ما تحسب إجابة غامضة |

### درجة المطابقة `score`

| الدرجة | المعنى |
|---|---|
| 0 | تطابق كامل بعد التطبيع |
| 1 | الاسم موجود داخل الإجابة |
| 2 | الإجابة جزء من الاسم |
| 3+ | تطابق مع أخطاء إملائية (3 = خطأ واحد، 4 = خطأين) |

## المساهمة

أي اقتراح أو تصحيح مرحب فيه. افتح Issue أو Pull Request.

```bash
npm test        # الاختبارات
npm run build   # يبني dist/ و docs/
```

## الرخصة

MIT، استخدمها في أي مشروع حتى التجاري.

</div>

---

## English

**arabic-match** is a tiny, dependency-free library for normalizing Arabic text and matching it with tolerance for common spelling variations and typos. It treats أحمد / احمد / أحْمَد as the same word, unifies hamza forms, ta marbuta, alef maqsura, strips diacritics and tatweel, converts Arabic-Indic digits, and provides fuzzy matching (`isMatch`, `findBest`, `search`) built on Levenshtein distance with length-aware tolerance. Works in browsers and Node.js, ships ESM + CommonJS + TypeScript types.

```js
import { normalize, isMatch } from 'arabic-match';
normalize('مُحَمَّد'); // 'محمد'
isMatch('مدرسه', 'مدرسة'); // true
```

[Live demo](https://adawat-ar.github.io/arabic-match/) · MIT License
