# arabic-match for Kotlin and Java

Arabic text normalization and fuzzy matching for Kotlin, Java and Android, with no dependencies other than the Kotlin standard library. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

تخلي تطبيقك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومطابقة الأسماء. تشتغل على Java 8 وأحدث.

```kotlin
implementation("com.adawat-ar:arabic-match:0.7.1") // Gradle
```

```xml
<dependency>
  <groupId>com.adawat-ar</groupId>
  <artifactId>arabic-match</artifactId>
  <version>0.7.1</version>
</dependency>
```

## الاستخدام

```kotlin
import com.adawatar.arabicmatch.*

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

```kotlin
Arabic.isMatch("عبدالرحمن", "عبد الرحمن", MatchOptions.NAMES) // true
Arabic.isMatch("محمد", "محمود", MatchOptions.NAMES)           // false
Arabic.isMatch("Mo7amed", "محمد", MatchOptions.NAMES)         // true
Arabic.isMatch("Hassan", "حسين", MatchOptions.NAMES)          // false
```

### البحث في قائمة

```kotlin
data class City(val id: Int, val name: String)
val cities = listOf(City(1, "جدة"), City(2, "الرياض"))

val best = Arabic.findBest("الرايض", cities) { it.name }
println(best?.item?.id) // 2

for (m in Arabic.search("جده", cities) { it.name }) {
    println("${m.item.id} ${m.value} ${m.score}") // 1 جدة 0.0
}
```

ومن جافا بنفس الدوال:

```java
Match<City> best = Arabic.findBest("الرايض", cities, new MatchOptions(), City::getName);
boolean same = Arabic.isMatch("Mo7amed", "محمد", MatchOptions.NAMES);
```

وإذا القائمة نصوص بس، ما تحتاج الدالة الأخيرة. وإذا للعنصر أسماء بديلة أضف `aliases`.

البحث يمر على القائمة في الذاكرة. إذا بياناتك في قاعدة بيانات كبيرة، خزّن ناتج `normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج. ولـ PostgreSQL فيه [نسخة تشتغل داخل القاعدة نفسها](https://github.com/adawat-ar/arabic-match/tree/main/sql).

### التظليل

```kotlin
Arabic.highlightHtml("ذهبت إلى الرياض", "الرياض") // "ذهبت إلى <mark>الرياض</mark>"
```

باقي الدوال: `similarity` و`distance` و`isSameName` و`translitDistance` و`highlight` و`normalizeDigits` و`toArabicDigits` و`removeDiacritics` و`removeTatweel` و`isArabic` و`areConfusable`.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
