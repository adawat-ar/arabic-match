# arabic-match (PHP)

Arabic text normalization and fuzzy matching for PHP 8.1+. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

مكتبة PHP تخلي موقعك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث. تشتغل مع Laravel ووردبريس وأي مشروع PHP.

```bash
composer require adawat-ar/arabic-match
```

## الاستخدام

```php
use AdawatAr\ArabicMatch\ArabicMatch;

ArabicMatch::normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦'); // 'قال مصطفي المدرسه 2026'

ArabicMatch::isMatch('مدرسه', 'مدرسة');     // true
ArabicMatch::isMatch('برشلونا', 'برشلونة'); // true
ArabicMatch::isMatch('قطر', 'قطن');         // false
ArabicMatch::isMatch('ظابط', 'ضابط');       // true
ArabicMatch::isMatch('hgvdhq', 'الرياض');   // true

ArabicMatch::fixKeyboard('hgvdhq'); // 'الرياض'

ArabicMatch::findBest('امريكا', ['الهند', ['value' => 'الولايات المتحدة', 'aliases' => ['أمريكا']]])->value; // 'الولايات المتحدة'
```

### البحث في المنتجات

`key` يرجّع لك مفتاح العنصر في المصفوفة، مثل رقم المنتج:

```php
$products = [101 => 'قهوة عربية', 102 => 'شاي أخضر', 103 => 'ماكينة قهوة'];

foreach (ArabicMatch::search('قهوه', $products, limit: 10) as $m) {
    echo $m->key, ' ', $m->value, "\n";
}
// 101 قهوة عربية
// 103 ماكينة قهوة
```

ومع Laravel:

```php
$results = ArabicMatch::search($request->input('q'), Product::pluck('name', 'id'), limit: 20);
$ids = array_column($results, 'key');
```

البحث يمر على القائمة كاملة في الذاكرة، فهو مناسب لقوائم لين كم ألف عنصر. إذا بياناتك أكبر، خزّن ناتج `normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج.

### مطابقة الأسماء

```php
ArabicMatch::isMatch('عبدالرحمن', 'عبد الرحمن', names: true); // true
ArabicMatch::isMatch('محمد', 'محمود', names: true);           // false
ArabicMatch::isMatch('Mo7amed', 'محمد', names: true);         // true
```

### التظليل

```php
ArabicMatch::highlightHtml('ذهبت إلى الرياض', 'الرياض'); // 'ذهبت إلى <mark>الرياض</mark>'
```

باقي الدوال: `similarity` و`distance` و`isSameName` و`translitDistance` و`highlight` و`normalizeDigits` و`toArabicDigits` و`removeDiacritics` و`removeTatweel` و`isArabic` و`areConfusable`.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
