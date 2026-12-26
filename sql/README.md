# arabic-match for PostgreSQL

Arabic search inside your database, with no extensions: works on Supabase, Neon, RDS and any PostgreSQL 13 or later. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

بحث عربي داخل قاعدة البيانات نفسها، بدون أي إضافات.

## التثبيت

افتح [arabic_match.sql](arabic_match.sql)، انسخه كامل، والصقه في محرر SQL (في Supabase: ‏SQL Editor) وشغّله مرة وحدة. أو من سطر الأوامر:

```bash
curl -O https://raw.githubusercontent.com/adawat-ar/arabic-match/main/sql/arabic_match.sql
psql "$DATABASE_URL" -f arabic_match.sql
```

كل الدوال تنحط في مكان لحالها اسمه `arabic`، وما تلمس جداولك. للتحديث شغّل الملف الجديد، وللحذف: `DROP SCHEMA arabic CASCADE;`

## الاستخدام

```sql
SELECT arabic.normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦'); -- قال مصطفي المدرسه 2026

SELECT arabic.is_match('مدرسه', 'مدرسة');       -- true
SELECT arabic.is_match('hgvdhq', 'الرياض');     -- true   (الكيبورد كان على الإنجليزي)
SELECT arabic.is_match('قطر', 'قطن');           -- false  (الكلمات القصيرة لازم تطابق)

-- وضع الأسماء: لأي قائمة أسماء ناس
SELECT arabic.is_match('Mo7amed', 'محمد', true); -- true
SELECT arabic.is_match('محمد', 'محمود', true);   -- false
```

### البحث في جدول

`arabic.rank` تعطي كل صف درجة: 0 تطابق كامل، والأقل أفضل، و`NULL` يعني ما يطابق.

```sql
SELECT c.*
FROM cities AS c, arabic.rank('الرايض', c.name) AS r
WHERE r IS NOT NULL
ORDER BY r, length(c.name)
LIMIT 20;
```

هذي الطريقة تمر على كل الصفوف، وتناسب الجداول الصغيرة: عشرة آلاف صف تاخذ تقريباً من ثانية إلى ثلاث.

### الجداول الكبيرة

نخزّن النص مطبّع في عمود، ونسوي له فهرس، ونخلي الفهرس يختار المرشحين والمكتبة ترتبهم:

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;

ALTER TABLE cities ADD COLUMN name_key text GENERATED ALWAYS AS (arabic.normalize(name, true)) STORED;
CREATE INDEX cities_name_key ON cities USING gin (name_key gin_trgm_ops);

SELECT c.*
FROM (
  SELECT * FROM cities
  WHERE name_key LIKE '%' || arabic.normalize('الرياض', true) || '%'  -- موجود جواه
     OR name_key % arabic.normalize('الرياض', true)                   -- أو قريب منه
  LIMIT 500
) AS c, arabic.rank('الرياض', c.name) AS r
WHERE r IS NOT NULL
ORDER BY r, length(c.name)
LIMIT 20;
```

الفهرس أسرع بكثير، بس ممكن يفوّت أخطاء في الكلمات القصيرة. إذا ما رجع شي، جرّب نفس البحث بـ `arabic.fix_keyboard`.

## الدوال

| الدالة | وش تسوي |
|---|---|
| `arabic.normalize(text, article)` | توحيد الكتابة. `article => true` يحذف "ال" كمان |
| `arabic.is_match(query, value, names)` | هل النصين نفس الشي؟ |
| `arabic.rank(query, value, names)` | درجة الصف في البحث |
| `arabic.find_best(query, items[], names)` | أقرب نص من قائمة |
| `arabic.search(query, items[], names)` | تصفية قائمة وترتيبها |
| `arabic.is_same_name(latin, name)` | هل الاسمين نفس الشخص بلغتين؟ |
| `arabic.similarity(a, b)` | نسبة التشابه من 0 إلى 1 |
| `arabic.distance(a, b, confusable, names)` | عدد الأخطاء بين نصين |
| `arabic.fix_keyboard(text)` | يصلح الكيبورد الغلط |
| `arabic.normalize_digits` و`to_arabic_digits` و`remove_diacritics` و`is_arabic` و`translit_distance` | مثل مكتبة جافاسكربت |

التظليل وباقي الخيارات (مثل `tolerance` و`ignoreAlone`) مو موجودة في هذي النسخة، ومكانها الأنسب في التطبيق نفسه.

MIT License
