# arabic-match

Arabic text normalization and fuzzy matching for Ruby and Rails, with no dependencies. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

تخلي موقعك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومطابقة الأسماء. بدون أي مكتبات خارجية، وتشتغل على Ruby 2.7 وأحدث.

```bash
bundle add arabic-match
```

## الاستخدام

```ruby
require "arabic-match"

ArabicMatch.normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦") # => "قال مصطفي المدرسه 2026"

ArabicMatch.match?("مدرسه", "مدرسة")     # => true
ArabicMatch.match?("برشلونا", "برشلونة") # => true   (خطأ حرف واحد)
ArabicMatch.match?("قطر", "قطن")         # => false  (الكلمات القصيرة لازم تطابق)
ArabicMatch.match?("ظابط", "ضابط")       # => true   (ض وظ حروف متشابهة)
ArabicMatch.match?("hgvdhq", "الرياض")   # => true   (الكيبورد كان على الإنجليزي)

ArabicMatch.fix_keyboard("hgvdhq")       # => "الرياض"
```

### مطابقة الأسماء

استخدم وضع الأسماء لأي قائمة أسماء ناس: موظفين، مرضى، عملاء، طلاب. يقبل اختلافات الكتابة بس، ويرفض الأسماء المتقاربة:

```ruby
ArabicMatch.match?("عبدالرحمن", "عبد الرحمن", names: true) # => true
ArabicMatch.match?("محمد", "محمود", names: true)           # => false
ArabicMatch.match?("Mo7amed", "محمد", names: true)         # => true
ArabicMatch.match?("Hassan", "حسين", names: true)          # => false
```

### البحث في قائمة

```ruby
City = Struct.new(:id, :name)
cities = [City.new(1, "جدة"), City.new(2, "الرياض")]

best = ArabicMatch.find_best("الرايض", cities) { |city| city.name }
best&.item&.id # => 2

ArabicMatch.search("جده", cities, limit: 20) { |city| city.name }.map(&:value) # => ["جدة"]
```

وإذا القائمة نصوص بس، ما تحتاج الـ block. وإذا للعنصر أسماء بديلة: `aliases: ->(city) { city.other_names }`.

البحث يمر على القائمة في الذاكرة. إذا بياناتك في قاعدة بيانات كبيرة، خزّن ناتج `normalize` في عمود وابحث فيه، واستخدم المكتبة لترتيب النتائج. ولـ PostgreSQL فيه [نسخة تشتغل داخل القاعدة نفسها](https://github.com/adawat-ar/arabic-match/tree/main/sql).

### التظليل

```ruby
ArabicMatch.highlight_html("ذهبت إلى الرياض", "الرياض") # => "ذهبت إلى <mark>الرياض</mark>"
```

باقي الدوال: `similarity` و`distance` و`same_name?` و`translit_distance` و`highlight` و`normalize_digits` و`to_arabic_digits` و`remove_diacritics` و`remove_tatweel` و`arabic?` و`confusable?`.

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
