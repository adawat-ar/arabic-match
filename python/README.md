# arabic-match

Arabic text normalization and fuzzy matching for Python, with no dependencies. It treats أحمد / احمد / أحْمَد as the same word, tolerates typos, fixes text typed with the wrong keyboard layout, and matches names across Arabic and English. It gives the same results as the [JavaScript version](https://www.npmjs.com/package/arabic-match), and is tested against the same cases.

مكتبة بايثون تخلي برنامجك يفهم إن «أحمد» و«احمد» و«أحْمَد» نفس الكلمة، وتقبل الأخطاء الإملائية في البحث ومقارنة الأسماء. بدون أي مكتبات خارجية.

```bash
pip install arabic-match
```

## الاستخدام

```python
from arabic_match import normalize, is_match, find_best, search, fix_keyboard

normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦")  # 'قال مصطفي المدرسه 2026'

is_match("مدرسه", "مدرسة")      # True
is_match("برشلونا", "برشلونة")  # True   (خطأ حرف واحد)
is_match("قطر", "قطن")          # False  (الكلمات القصيرة لازم تطابق)
is_match("ظابط", "ضابط")        # True   (ض وظ حروف متشابهة)
is_match("hgvdhq", "الرياض")    # True   (الكيبورد كان على الإنجليزي)

fix_keyboard("hgvdhq")          # 'الرياض'

find_best("امريكا", ["الهند", ("الولايات المتحدة", ["أمريكا"])]).value  # 'الولايات المتحدة'

[m.value for m in search("رياض", ["جدة", "الرياض", "الدمام"])]  # ['الرياض']
```

### مطابقة الأسماء

استخدم `names=True` لأي قائمة أسماء ناس. يقبل اختلافات الكتابة بس، ويرفض الأسماء المتقاربة:

```python
is_match("عبدالرحمن", "عبد الرحمن", names=True)  # True
is_match("محمد", "محمود", names=True)            # False
is_match("Mo7amed", "محمد", names=True)          # True
is_match("Hassan", "حسين", names=True)           # False
```

### مع pandas

```python
from arabic_match import find_best

official = ["عبد الله الشمري", "فاطمة الزهراني"]

def match_name(name):
    m = find_best(name, official, names=True)
    return m.value if m else None

df["الاسم الرسمي"] = df["الاسم"].map(match_name)
```

### التظليل

```python
from arabic_match import highlight_html

highlight_html("ذهبت إلى الرياض", "الرياض")  # 'ذهبت إلى <mark>الرياض</mark>'
```

## الدوال

| Function | الوظيفة |
|---|---|
| `normalize` | تطبيع النص: الهمزات، التاء المربوطة، التشكيل، التطويل، الأرقام، الرموز |
| `is_match` | هل النصين نفس الشي مع التسامح في الإملاء |
| `find_best` | أقرب عنصر من قائمة، أو `None` |
| `search` | تصفية قائمة وترتيبها من الأقرب للأبعد |
| `similarity` / `distance` | نسبة التشابه من 0 إلى 1 / عدد التعديلات |
| `is_same_name` / `translit_distance` | الاسم بالإنجليزي مقابل الاسم بالعربي |
| `fix_keyboard` | تصليح النص اللي انكتب والكيبورد على اللغة الغلط |
| `highlight` / `highlight_html` | تظليل الكلمة داخل النص والتشكيل يبقى |
| `normalize_digits` / `to_arabic_digits` | تحويل الأرقام بين ١٢٣ و 123 |
| `remove_diacritics` / `remove_tatweel` / `is_arabic` | أدوات بسيطة |

شرح كل الخيارات ودرجات المطابقة: [github.com/adawat-ar/arabic-match](https://github.com/adawat-ar/arabic-match)

MIT License
