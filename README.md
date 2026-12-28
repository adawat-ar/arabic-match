# arabic-match

**[العربية](#بالعربي)** | **[Try it in your browser](https://adawat-ar.github.io/arabic-match/?en)**

People type the same Arabic word in many ways: أحمد, احمد and أحْمَد are one name, but a plain comparison says they are three. Searches miss, and correct answers get rejected. This small open-source library fixes that.

- Unifies hamza forms, ta marbuta, alef maqsura, diacritics, tatweel and digits
- Tolerates typos, with less tolerance for short words, so قطر (Qatar) never matches قطن (cotton)
- Knows which letters people mix up: ظابط matches ضابط
- Fixes text typed with the wrong keyboard layout: `hgvdhq` becomes الرياض
- Matches compound names (عبدالله = عبد الله) and Latin spellings (Mohammed = محمد)
- Highlights the word inside diacritized text and keeps the diacritics
- No dependencies. Runs in browsers and Node.js, with ESM, CommonJS and TypeScript types

## Install

```bash
npm install arabic-match
```

The same library, with the same results, in other languages:

| Language | Install |
|---|---|
| [Dart and Flutter](dart/) | `flutter pub add arabic_match` |
| [Python](python/) | `pip install arabic-match` |
| [PHP (Laravel, WordPress)](php/) | `composer require adawat-ar/arabic-match` |
| [C# and .NET](csharp/) | `dotnet add package ArabicMatch` |
| [Kotlin, Java and Android](kotlin/) | `implementation("com.adawat-ar:arabic-match:0.7.2")` |
| [Swift (iOS, macOS)](swift/) | Add `https://github.com/adawat-ar/arabic-match` in Xcode |
| [Go](go/) | `go get github.com/adawat-ar/arabic-match/go` |
| [Rust](rust/) | `cargo add arabic-match` |
| [Ruby](ruby/) | `bundle add arabic-match` |
| [PostgreSQL and Supabase](sql/) | Run [arabic_match.sql](sql/arabic_match.sql) once |

## Use

```js
import { normalize, isMatch, findBest, search, fixKeyboard, toArabicDigits } from 'arabic-match';

normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦');
// 'قال مصطفي المدرسه 2026'

isMatch('مدرسه', 'مدرسة');         // true
isMatch('برشلونا', 'برشلونة');     // true  (one wrong letter)
isMatch('قطر', 'قطن');             // false (short words must match exactly)
isMatch('ظابط', 'ضابط');           // true  (letters people mix up)
isMatch('hgvdhq', 'الرياض');       // true  (typed with the English layout)
isMatch('عبدالله', 'عبد الله');    // true
isMatch('بالرياض', 'الرياض');      // true  ("in Riyadh" and "Riyadh")

fixKeyboard('hgvdhq');             // 'الرياض'
fixKeyboard('ثةشهم');              // 'email'

toArabicDigits('عام 2026');        // 'عام ٢٠٢٦'

findBest('امريكا', [
  { value: 'الهند' },
  { value: 'الولايات المتحدة', aliases: ['أمريكا'] },
]);
// { value: 'الولايات المتحدة', index: 1, score: 0, exact: true, ... }

search('رياض', ['جدة', 'الرياض', 'الدمام']);
// [{ value: 'الرياض', score: 0, ... }]
```

With CommonJS: `const { normalize } = require('arabic-match');`

Use `normalize` for comparing and searching only, and keep the original text for display. Normalizing removes details that can't be restored.

### Names of people

Two different names can be one letter apart. With `{ names: true }`, only differences in **spelling style** are accepted, and any extra or missing letter is rejected. Use it for lists of employees, patients, customers or students.

```js
isMatch('محمد', 'محمود');                      // true  (the default allows one letter)
isMatch('محمد', 'محمود', { names: true });     // false
isMatch('عبدالرحمن', 'عبد الرحمن', { names: true });  // true
isMatch('اسامه', 'أسامة', { names: true });           // true
```

It also compares an Arabic name with its Latin or Arabizi spelling:

```js
isMatch('Mohammed', 'محمد', { names: true });        // true
isMatch('Mo7amed', 'محمد', { names: true });         // true
isMatch('Hassan', 'حسين', { names: true });          // false
```

Latin letters can't separate some names: Rashid can be راشد or رشيد, and the library accepts both. Ahmed also matches both أحمد and الأحمد. If the match decides something important, such as a patient file or a salary, have a person check it or compare a second field.

### Highlighting

```js
import { highlight, highlightHTML } from 'arabic-match';

highlight('الخَيْلُ وَاللّيْلُ وَالقَلَمُ', 'الليل');
// [
//   { text: 'الخَيْلُ وَ', match: false },
//   { text: 'اللّيْلُ', match: true },
//   { text: ' وَالقَلَمُ', match: false }
// ]

highlightHTML('ذهب الضابط', 'ظابط');
// 'ذهب <mark>الضابط</mark>'
```

`highlightHTML` escapes the text first. Change the tag with `{ tag: 'strong' }`, and turn typo tolerance off with `{ fuzzy: false }`.

## Functions

| Function | What it does |
|---|---|
| `normalize(text, options?)` | Unifies the different ways of writing the same text |
| `isMatch(a, b, options?)` | Are the two texts the same, allowing for spelling? |
| `findBest(query, candidates, options?)` | The closest item in a list, with support for aliases |
| `search(query, candidates, options?)` | Filters a list and sorts it, closest first |
| `highlight(text, query, options?)` | Splits the text into parts and marks the ones that match |
| `highlightHTML(text, query, options?)` | The same as HTML, with the match inside `<mark>` |
| `similarity(a, b)` | How close two texts are, from 0 to 1 |
| `fixKeyboard(text, { to? })` | Fixes text typed with the wrong layout: `'ar'`, `'en'` or `'auto'` |
| `distance(a, b, { confusable? })` | Levenshtein distance. With `confusable: true`, a mixed-up or repeated letter costs half, and two swapped letters cost one |
| `isSameName(latin, arabic)` | Is Mohammed the same name as محمد? |
| `translitDistance(latin, arabic)` | How far a Latin spelling is from an Arabic name. 0 means the same name |
| `areConfusable(a, b)` | Are these two letters often mixed up? |
| `removeDiacritics(text)` | Removes diacritics only |
| `removeTatweel(text)` | Removes tatweel only |
| `normalizeDigits(text)` | ٠١٢ to 012, and the decimal mark ٫ to a point |
| `toArabicDigits(text, options?)` | 012 to ٠١٢. `{ persian: true }` gives Persian digits, and `{ separators: true }` also converts 3.5 and 1,000 |
| `isArabic(text)` | Does the text contain Arabic letters? |

### `normalize` options

All are on by default except `article`.

| Option | Effect |
|---|---|
| `diacritics` | Removes diacritics |
| `tatweel` | Removes tatweel |
| `alef` | أ إ آ ٱ to ا |
| `taMarbuta` | ة to ه |
| `alefMaqsura` | ى to ي |
| `hamza` | ؤ to و, and ئ to ي |
| `persian` | ک to ك, and ی to ي |
| `digits` | Arabic and Persian digits to 0-9 |
| `punctuation` | Removes punctuation and symbols |
| `lowercase` | Lowercases Latin letters |
| `spaces` | Collapses spaces |
| `article` | Removes the article ال (default `false`). Words where ال is part of the word, such as ألمانيا (Germany), are kept |
| `keepAl` | More words that start with ال as part of the word |

### `isMatch`, `findBest` and `search` options

| Option | Default | Meaning |
|---|---|---|
| `tolerance` | by length | Allowed errors: 0 up to 3 letters, 1 up to 6, 2 for longer words. A number or a function |
| `names` | `false` | Names mode, described above |
| `keyboard` | `true` | Also tries the text as if typed with the wrong layout |
| `prefixes` | `true` | Also tries the word without letters attached before ال: بالرياض, والرياض, للمدرسة |
| `conjunctions` | `false` | Also tries the word without a leading و, ب, ل or ف. Off because the letter is often part of the word |
| `ignoreAlone` | `[]` | General words, such as مدينة (city), that don't count as a match alone |
| `allowTies` | `false` | When two items match equally, `findBest` returns `null` instead of guessing |

### Score

| Score | Meaning |
|---|---|
| 0 | Identical after normalizing |
| 1 | The item is inside the query |
| 2 | The query is part of the item |
| 3+ | Matched with typos: 3.5 is one mixed-up letter, 4 is one error, 5 is two |

A match through the wrong keyboard layout or a removed prefix adds 1, and `via` says how it matched: `'keyboard'`, `'prefix'`, `'transliteration'` or `null`.

## Contributing

Words that should match and don't, or match and shouldn't, are the most useful reports. [Open an issue](https://github.com/adawat-ar/arabic-match/issues) with the two words.

```bash
npm test        # tests
npm run build   # builds dist/ and docs/
```

## License

MIT, for any project, commercial ones included.

---

<div dir="rtl">

## بالعربي

مكتبة JavaScript صغيرة ومفتوحة المصدر تخلي برنامجك يفهم إن **"أحمد"** و**"احمد"** و**"أحْمَد"** نفس الكلمة، وتقبل الأخطاء الإملائية البسيطة في البحث ومقارنة الإجابات.

- تفهم **الكيبورد الغلط**: `hgvdhq` تصير "الرياض"
- تتسامح مع **الحروف المتشابهة**: "ظابط" تطابق "ضابط"
- تفهم **الأسماء المركّبة**: "عبدالله" = "عبد الله"
- **تظلل** الكلمة في النص المشكّل بدون ما تخرب تشكيله
- بدون أي مكتبات خارجية، وحجمها صغير
- تشتغل في المتصفح وفي Node.js
- فيها أنواع TypeScript
- ولها نسخ بنفس النتائج: [**Dart و Flutter**](dart/) و[**Python**](python/) و[**PHP**](php/) و[**C#**](csharp/) و[**Kotlin و Java**](kotlin/) و[**Swift**](swift/) و[**Go**](go/) و[**Rust**](rust/) و[**Ruby**](ruby/) و[**PostgreSQL**](sql/)

**[جرّبها مباشرة في المتصفح](https://adawat-ar.github.io/arabic-match/)**

### ليش؟

الناس تكتب العربي بطرق مختلفة: بهمزة وبدون، بتاء مربوطة أو هاء، بتشكيل أو بدون، بأرقام عربية أو غربية. لو قارنت النصوص مباشرة، البحث يفشل والإجابات الصحيحة تنرفض. هذي المكتبة تحل المشكلة بسطر واحد.

### التثبيت

```bash
npm install arabic-match
```

ولتطبيقات Flutter و Dart:

```bash
flutter pub add arabic_match
```

ولـ Python:

```bash
pip install arabic-match
```

ولـ PHP (Laravel ووردبريس):

```bash
composer require adawat-ar/arabic-match
```

ولـ C# و .NET:

```bash
dotnet add package ArabicMatch
```

وبقية اللغات:

| اللغة | التثبيت |
|---|---|
| [Kotlin و Java و Android](kotlin/) | `implementation("com.adawat-ar:arabic-match:0.7.2")` |
| [Swift (آيفون وماك)](swift/) | من Xcode أضف الرابط `https://github.com/adawat-ar/arabic-match` |
| [Go](go/) | `go get github.com/adawat-ar/arabic-match/go` |
| [Rust](rust/) | `cargo add arabic-match` |
| [Ruby](ruby/) | `bundle add arabic-match` |
| [PostgreSQL و Supabase](sql/) | شغّل ملف [arabic_match.sql](sql/arabic_match.sql) مرة وحدة |

### الاستخدام

```js
import { normalize, isMatch, findBest, search, fixKeyboard, toArabicDigits } from 'arabic-match';

normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦');
// 'قال مصطفي المدرسه 2026'

isMatch('مدرسه', 'مدرسة');         // true
isMatch('برشلونا', 'برشلونة');     // true  (خطأ حرف واحد)
isMatch('قطر', 'قطن');             // false (الكلمات القصيرة لازم تطابق بالضبط)
isMatch('ظابط', 'ضابط');           // true  (ض وظ حروف متشابهة)
isMatch('hgvdhq', 'الرياض');       // true  (الكيبورد كان على الإنجليزي)
isMatch('عبدالله', 'عبد الله');    // true
isMatch('بالرياض', 'الرياض');      // true

fixKeyboard('hgvdhq');             // 'الرياض'
fixKeyboard('ثةشهم');              // 'email'

toArabicDigits('عام 2026');        // 'عام ٢٠٢٦'

findBest('امريكا', [
  { value: 'الهند' },
  { value: 'الولايات المتحدة', aliases: ['أمريكا'] },
]);
// { value: 'الولايات المتحدة', index: 1, score: 0, exact: true, ... }

search('رياض', ['جدة', 'الرياض', 'الدمام']);
// [{ value: 'الرياض', score: 0, ... }]
```

#### مطابقة الأسماء

الأسماء تحتاج حذر أكثر، لأن اسمين مختلفين ممكن يكون بينهم حرف واحد بس. في وضع الأسماء، المكتبة تقبل اختلافات **الكتابة** بس (الهمزات، التاء المربوطة، الألف المقصورة، الحروف المتشابهة، الأسماء المركّبة)، وترفض أي حرف زايد أو ناقص:

```js
isMatch('محمد', 'محمود');                      // true  (الوضع العادي يتسامح مع حرف)
isMatch('محمد', 'محمود', { names: true });     // false ✓
isMatch('منير', 'منيرة', { names: true });     // false ✓
isMatch('عبد الرحمن', 'عبد الرحيم', { names: true }); // false ✓

isMatch('عبدالرحمن', 'عبد الرحمن', { names: true });  // true
isMatch('اسامه', 'أسامة', { names: true });           // true
isMatch('ظافر', 'ضافر', { names: true });             // true
```

**استخدم `{ names: true }` لأي مطابقة على أسماء ناس:** قوائم موظفين، ومرضى، وعملاء، وطلاب.

##### الأسماء بين العربي والإنجليزي

وضع الأسماء يطابق كمان بين الاسم العربي وكتابته بالحروف اللاتينية أو بالعربيزي، ويبقى يفرّق بين الأسماء المتقاربة:

```js
isMatch('Mohammed', 'محمد', { names: true });        // true
isMatch('Mo7amed', 'محمد', { names: true });         // true
isMatch('Abdurrahman', 'عبد الرحمن', { names: true }); // true
isMatch('Hassan', 'حسين', { names: true });          // false ✓
isMatch('Munir', 'منيرة', { names: true });          // false ✓

isSameName('Fatima', 'فاطمة');                       // true
translitDistance('Mahmoud', 'محمد');                 // 1 (اسم ثاني)
```

**حدودها:** الحروف اللاتينية ما تفرّق بين بعض الأسماء، مثل Rashid اللي ممكن تكون "راشد" أو "رشيد"، وKarim اللي ممكن تكون "كريم" أو "كرم". في هالحالات المكتبة تقبل الاثنين. و"ال" ما تفرق: Ahmed تطابق "أحمد" و"الأحمد". فإذا المطابقة عليها قرار مهم (ملف مريض، راتب)، خل شخص يراجعها أو قارن معها رقم ثاني.

#### التظليل

تبحث بدون تشكيل، والكلمة تتظلل في النص الأصلي بتشكيلها:

```js
import { highlight, highlightHTML } from 'arabic-match';

highlight('الخَيْلُ وَاللّيْلُ وَالقَلَمُ', 'الليل');
// [
//   { text: 'الخَيْلُ وَ', match: false },
//   { text: 'اللّيْلُ', match: true },
//   { text: ' وَالقَلَمُ', match: false }
// ]

highlightHTML('ذهب الضابط', 'ظابط');
// 'ذهب <mark>الضابط</mark>'
```

`highlightHTML` يحمي النص من الأكواد قبل ما يرجّعه، وتقدر تغيّر الوسم بـ `{ tag: 'strong' }`. وإذا تبي التطابق المباشر بس بدون أخطاء إملائية، استخدم `{ fuzzy: false }`.

ومع CommonJS:

```js
const { normalize } = require('arabic-match');
```

### الدوال

| الدالة | وش تسوي |
|---|---|
| `normalize(text, options?)` | تطبّع النص: الهمزات، التاء المربوطة، الألف المقصورة، التشكيل، التطويل، الأرقام، الرموز |
| `isMatch(a, b, options?)` | هل النصين نفس الشي مع التسامح في الإملاء؟ |
| `findBest(query, candidates, options?)` | تلقى أقرب عنصر للإجابة من قائمة (تدعم الأسماء البديلة) |
| `search(query, candidates, options?)` | تصفّي قائمة وترتبها من الأقرب للأبعد |
| `highlight(text, query, options?)` | تقسّم النص لأجزاء وتعلّم الأجزاء اللي تطابق البحث، والتشكيل يبقى |
| `highlightHTML(text, query, options?)` | نفسها بس ترجع HTML والكلمة داخل `<mark>` |
| `similarity(a, b)` | نسبة التشابه من 0 إلى 1 |
| `fixKeyboard(text, { to? })` | يصلّح النص اللي انكتب واللغة غلط: `'ar'` أو `'en'` أو `'auto'` |
| `distance(a, b, { confusable? })` | مسافة ليفنشتاين. مع `confusable: true` الحرف المتشابه والمكرر يُحسب نص خطأ، وتبديل حرفين خطأ واحد |
| `isSameName(latin, arabic)` | هل الاسم اللاتيني (Mohammed) هو نفس الاسم العربي (محمد)؟ |
| `translitDistance(latin, arabic)` | كم يبعد الاسم اللاتيني عن العربي (0 = نفس الاسم) |
| `areConfusable(a, b)` | هل الحرفين من الحروف اللي تتلخبط؟ |
| `removeDiacritics(text)` | تشيل التشكيل فقط |
| `removeTatweel(text)` | تشيل التطويل فقط |
| `normalizeDigits(text)` | ٠١٢ ← 012 (والفاصلة العشرية ٫ ← .) |
| `toArabicDigits(text, options?)` | 012 ← ٠١٢. مع `{ persian: true }` للأرقام الفارسية، و`{ separators: true }` للفاصلة العشرية ٣٫٥ وفاصل الآلاف ١٬٠٠٠ |
| `isArabic(text)` | هل النص فيه حروف عربية؟ |

#### خيارات `normalize`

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
| `keepAl` | كلمات تبدأ بـ "ال" وهي مو أداة تعريف، تنضاف على القائمة الجاهزة |

**متى تنحذف "ال"؟** بس لما تكون أداة تعريف. "**أ**لمانيا" و"**أ**لف" مكتوبة بالهمزة، يعني "ال" جزء من الكلمة وما تنحذف. والكلمات المشهورة اللي الناس يكتبونها بدون همزة (المانيا، الف، الكتروني...) موجودة في قائمة جاهزة، وتقدر تزيد عليها بـ `keepAl`. وفي المطابقة، الكلمة تنقارن مرة مع "ال" ومرة بدونها.

#### خيارات المطابقة (`findBest` و `isMatch`)

| الخيار | الافتراضي | الشرح |
|---|---|---|
| `tolerance` | حسب الطول | عدد الأخطاء المسموحة: 0 للكلمات 3 حروف وأقل، 1 لين 6 حروف، 2 للأطول. تقدر تعطيه رقم أو دالة |
| `ignoreAlone` | `[]` | كلمات عامة (مثل "مدينة") ما تنقبل لوحدها إلا إذا كانت الاسم كامل |
| `allowTies` | `false` | إذا الإجابة طابقت عنصرين بنفس الدرجة، ترجع `null` عشان ما تحسب إجابة غامضة |
| `keyboard` | `true` | تجرب الإجابة كأنها انكتبت واللغة غلط في الكيبورد |
| `prefixes` | `true` | تجرب الإجابة بدون الحروف اللي قبل "ال": بالرياض، والرياض، للمدرسة |
| `names` | `false` | وضع الأسماء: يقبل اختلافات الكتابة بس، ويرفض محمد/محمود ومنير/منيرة |
| `conjunctions` | `false` | تجرب الإجابة بدون و ب ل ف في أولها: وجدة، بجدة. مطفية افتراضياً لأن الحرف غالباً من أصل الكلمة (وردة، وزير، بحر) |

النتيجة فيها `via` يقول لك كيف تطابقت: `'keyboard'` أو `'prefix'` أو `'transliteration'` أو `null`.

#### الحروف المتشابهة

تبديل حرف بشبيهه يُحسب **نص خطأ**: ض/ظ، ذ/ز، ذ/د، ث/س، ث/ت، ص/س، ط/ت، ق/غ، ح/ه. ونسيان الهمزة "ء" يُحسب نص خطأ بعد: "سما" = "سماء"، ومثله تكرار الحرف بالغلط: "جددة" = "جدة". وتبديل مكان حرفين جنب بعض ("الرايض") يُحسب خطأ واحد. وعشان كذا الكلمة القصيرة (3 حروف) تقبل حرف شبيه واحد، بس ما تقبل أي خطأ ثاني.

#### درجة المطابقة `score`

| الدرجة | المعنى |
|---|---|
| 0 | تطابق كامل بعد التطبيع |
| 1 | الاسم موجود داخل الإجابة |
| 2 | الإجابة جزء من الاسم |
| 3+ | تطابق مع أخطاء إملائية (3.5 = حرف متشابه، 4 = خطأ واحد، 5 = خطأين) |

والعنصر اللي يغطي جزء صغير من الإجابة (أقل من 60%) يترتّب بعد العنصر اللي يطابقها كاملة مع خطأ إملائي: "مطار الأمير سلطانن" تطلّع "مطار الأمير سلطان" قبل "سلطان".

وإذا تطابقت عن طريق الكيبورد الغلط أو حذف حرف قبل "ال"، تنضاف 1 على الدرجة.

### مقارنة

نفس الكلمات على [arabic-utils](https://www.npmjs.com/package/arabic-utils) (الإصدار 6.0.1) وعلى arabic-match، وكل مكتبة بإعداداتها الافتراضية:

| الإجابة | الصحيح | arabic-utils | arabic-match |
|---|---|:---:|:---:|
| احمد | أحمد | ✗ | ✓ |
| محمد | مُحَمَّد | ✓ | ✓ |
| مدرسه | مدرسة | ✗ | ✓ |
| مصطفي | مصطفى | ✗ | ✓ |
| برشلونا | برشلونة | ✗ | ✓ |
| ظابط | ضابط | ✗ | ✓ |
| hgvdhq | الرياض | ✗ | ✓ |
| عبدالله | عبد الله | ✗ | ✓ |
| بالرياض | الرياض | ✗ | ✓ |
| ٢٠٢٦ | 2026 | ✗ | ✓ |
| قطر | قطن | ✗ | ✗ |

الصف الأخير مقصود: "قطر" و"قطن" كلمتين مختلفتين، والمفروض ما يتطابقون.

### المساهمة

أي اقتراح أو تصحيح مرحب فيه. افتح Issue أو Pull Request.

```bash
npm test        # الاختبارات
npm run build   # يبني dist/ و docs/
```

### الرخصة

MIT، استخدمها في أي مشروع حتى التجاري.

</div>
