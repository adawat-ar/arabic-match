-- arabic-match for PostgreSQL 13 and later (Supabase, Neon, RDS and others). No extensions needed.
-- https://github.com/adawat-ar/arabic-match
--
-- Install or update: run this whole file once in your database.
-- Remove:            DROP SCHEMA arabic CASCADE;
--
-- الدوال اللي تبدأ بـ "_" داخلية، والباقي للاستخدام. النتائج نفس مكتبة جافاسكربت.

BEGIN;

CREATE SCHEMA IF NOT EXISTS arabic;
GRANT USAGE ON SCHEMA arabic TO PUBLIC;

CREATE OR REPLACE FUNCTION arabic.version() RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$ SELECT '0.7.1' $$;

-- ───────────────────────────── التطبيع ─────────────────────────────

-- كل الرموز وعلامات الترقيم في يونيكود (كل شي غير الحروف والحركات والأرقام والمسافات)
CREATE OR REPLACE FUNCTION arabic._symbols() RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT
    '\u0001-\u0008\u000E-\u001F\u0021-\u002F\u003A-\u0040\u005B-\u0060\u007B-\u009F\u00A1-\u00A9' ||
    '\u00AB-\u00B1\u00B4\u00B6-\u00B8\u00BB\u00BF\u00D7\u00F7\u02C2-\u02C5\u02D2-\u02DF\u02E5-\u02EB' ||
    '\u02ED\u02EF-\u02FF\u0375\u037E\u0384-\u0385\u0387\u03F6\u0482\u055A-\u055F\u0589-\u058F\u05BE\u05C0' ||
    '\u05C3\u05C6\u05F3-\u060F\u061B-\u061F\u066A-\u066D\u06D4\u06DD-\u06DE\u06E9\u06FD-\u06FE' ||
    '\u0700-\u070F\u07F6-\u07F9\u07FE-\u07FF\u0830-\u083E\u085E\u0888\u0890-\u0891\u08E2\u0964-\u0965' ||
    '\u0970\u09F2-\u09F3\u09FA-\u09FB\u09FD\u0A76\u0AF0-\u0AF1\u0B70\u0BF3-\u0BFA\u0C77\u0C7F\u0C84\u0D4F' ||
    '\u0D79\u0DF4\u0E3F\u0E4F\u0E5A-\u0E5B\u0F01-\u0F17\u0F1A-\u0F1F\u0F34\u0F36\u0F38\u0F3A-\u0F3D\u0F85' ||
    '\u0FBE-\u0FC5\u0FC7-\u0FDA\u104A-\u104F\u109E-\u109F\u10FB\u1360-\u1368\u1390-\u1399\u1400' ||
    '\u166D-\u166E\u169B-\u169C\u16EB-\u16ED\u1735-\u1736\u17D4-\u17D6\u17D8-\u17DB\u1800-\u180A\u180E' ||
    '\u1940-\u1945\u19DE-\u19FF\u1A1E-\u1A1F\u1AA0-\u1AA6\u1AA8-\u1AAD\u1B4E-\u1B4F\u1B5A-\u1B6A' ||
    '\u1B74-\u1B7F\u1BFC-\u1BFF\u1C3B-\u1C3F\u1C7E-\u1C7F\u1CC0-\u1CC7\u1CD3\u1FBD\u1FBF-\u1FC1' ||
    '\u1FCD-\u1FCF\u1FDD-\u1FDF\u1FED-\u1FEF\u1FFD-\u1FFE\u200B-\u2027\u202A-\u202E\u2030-\u205E' ||
    '\u2060-\u206F\u207A-\u207E\u208A-\u208E\u20A0-\u20C1\u2100-\u2101\u2103-\u2106\u2108-\u2109\u2114' ||
    '\u2116-\u2118\u211E-\u2123\u2125\u2127\u2129\u212E\u213A-\u213B\u2140-\u2144\u214A-\u214D\u214F' ||
    '\u218A-\u244A\u249C-\u24E9\u2500-\u2775\u2794-\u2BFF\u2CE5-\u2CEA\u2CF9-\u2CFC\u2CFE-\u2CFF\u2D70' ||
    '\u2E00-\u2E2E\u2E30-\u2FFF\u3001-\u3004\u3008-\u3020\u3030\u3036-\u3037\u303D-\u303F\u309B-\u309C' ||
    '\u30A0\u30FB\u3190-\u3191\u3196-\u319F\u31C0-\u31EF\u3200-\u321E\u322A-\u3247\u3250\u3260-\u327F' ||
    '\u328A-\u32B0\u32C0-\u33FF\u4DC0-\u4DFF\uA490-\uA4C6\uA4FE-\uA4FF\uA60D-\uA60F\uA673\uA67E' ||
    '\uA6F2-\uA716\uA720-\uA721\uA789-\uA78A\uA828-\uA82B\uA836-\uA839\uA874-\uA877\uA8CE-\uA8CF' ||
    '\uA8F8-\uA8FA\uA8FC\uA92E-\uA92F\uA95F\uA9C1-\uA9CD\uA9DE-\uA9DF\uAA5C-\uAA5F\uAA77-\uAA79' ||
    '\uAADE-\uAADF\uAAF0-\uAAF1\uAB5B\uAB6A-\uAB6B\uABEB\uE000-\uF8FF\uFB29\uFBB2-\uFBD2\uFD3E-\uFD4F' ||
    '\uFD90-\uFD91\uFDC8-\uFDCF\uFDFC-\uFDFF\uFE10-\uFE19\uFE30-\uFE6B\uFF01-\uFF0F\uFF1A-\uFF20' ||
    '\uFF3B-\uFF40\uFF5B-\uFF65\uFFE0-\uFFFD\U00010100-\U00010102\U00010137-\U0001013F' ||
    '\U00010179-\U00010189\U0001018C-\U000101FC\U0001039F\U000103D0\U0001056F\U00010857' ||
    '\U00010877-\U00010878\U0001091F\U0001093F\U00010A50-\U00010A58\U00010A7F\U00010AC8' ||
    '\U00010AF0-\U00010AF6\U00010B39-\U00010B3F\U00010B99-\U00010B9C\U00010D6E\U00010D8E-\U00010D8F' ||
    '\U00010EAD\U00010ED0-\U00010ED8\U00010F55-\U00010F59\U00010F86-\U00010F89\U00011047-\U0001104D' ||
    '\U000110BB-\U000110C1\U000110CD\U00011140-\U00011143\U00011174-\U00011175\U000111C5-\U000111C8' ||
    '\U000111CD\U000111DB\U000111DD-\U000111DF\U00011238-\U0001123D\U000112A9\U000113D4-\U000113D8' ||
    '\U0001144B-\U0001144F\U0001145A-\U0001145D\U000114C6\U000115C1-\U000115D7\U00011641-\U00011643' ||
    '\U00011660-\U0001166C\U000116B9\U0001173C-\U0001173F\U0001183B\U00011944-\U00011946\U000119E2' ||
    '\U00011A3F-\U00011A46\U00011A9A-\U00011A9C\U00011A9E-\U00011AA2\U00011B00-\U00011B09\U00011BE1' ||
    '\U00011C41-\U00011C45\U00011C70-\U00011C71\U00011EF7-\U00011EF8\U00011F43-\U00011F4F' ||
    '\U00011FD5-\U00011FFF\U00012470-\U00012474\U00012FF1-\U00012FF2\U00013430-\U0001343F' ||
    '\U00016A6E-\U00016A6F\U00016AF5\U00016B37-\U00016B3F\U00016B44-\U00016B45\U00016D6D-\U00016D6F' ||
    '\U00016E97-\U00016E9A\U00016FE2\U0001BC9C\U0001BC9F-\U0001CCEF\U0001CCFA-\U0001CEF0' ||
    '\U0001CF50-\U0001D164\U0001D16A-\U0001D16C\U0001D173-\U0001D17A\U0001D183-\U0001D184' ||
    '\U0001D18C-\U0001D1A9\U0001D1AE-\U0001D241\U0001D245\U0001D300-\U0001D356\U0001D6C1\U0001D6DB' ||
    '\U0001D6FB\U0001D715\U0001D735\U0001D74F\U0001D76F\U0001D789\U0001D7A9\U0001D7C3' ||
    '\U0001D800-\U0001D9FF\U0001DA37-\U0001DA3A\U0001DA6D-\U0001DA74\U0001DA76-\U0001DA83' ||
    '\U0001DA85-\U0001DA8B\U0001E14F\U0001E2FF\U0001E5FF\U0001E95E-\U0001E95F\U0001ECAC\U0001ECB0' ||
    '\U0001ED2E\U0001EEF0-\U0001F0F5\U0001F10D-\U0001FBEF\U0001FBFA\U000E0001-\U000E007F' ||
    '\U000F0000-\U0010FFFD'
$$;

-- Unifies the different ways of writing the same Arabic text: arabic.normalize('أَحْمَد') = 'احمد'
-- article: also remove "ال" from the start of words, unless it is part of the word itself (ألمانيا).
-- IMMUTABLE, so it can be used in an index or a generated column.
CREATE OR REPLACE FUNCTION arabic.normalize(value text, article boolean DEFAULT false) RETURNS text
LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  s text COLLATE "C" := value;
BEGIN
  -- الحركات والتطويل
  s := regexp_replace(s, '[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED]', '', 'g');
  -- الرموز والمسافات
  s := regexp_replace(s, '[' || arabic._symbols() || ' \t-\r\u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000]+', ' ', 'g');
  s := btrim(s, ' ');
  IF article THEN
    -- كلمات "ال" فيها جزء من الكلمة ما نلمسها: ألمانيا، ألف، الله...
    s := regexp_replace(s,
      '(^|[ 0-9٠-٩۰-۹])ال(?!(?:م[اأإآٱ]ني[اأإآٱ]|ب[اأإآٱ]ني[اأإآٱ]|ف|فين|[اأإآٱ]ف|م|[اأإآٱ]م|بوم|م[اأإآٱ]س|[اأإآٱ]سك[اأإآٱ]|و|[اأإآٱ]ن|'
      'كترون[يى]|كتروني[هة]|كتروني[اأإآٱ]ت|غ[اأإآٱ]ء|ز[اأإآٱ]م[يى]|ز[اأإآٱ]مي[هة]|له)(?:$|[ 0-9٠-٩۰-۹]))(?=[^ 0-9٠-٩۰-۹]{2})',
      '\1', 'g');
  END IF;
  RETURN lower(translate(replace(s, 'İ', U&'i\0307'),
    'أإآٱةىؤئکگیۍې٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞ',
    'ااااهيويككييي01234567890123456789àáâãäåæçèéêëìíîïðñòóôõöøùúûüýþ'));
END $$;

-- Removes only the diacritics.
CREATE OR REPLACE FUNCTION arabic.remove_diacritics(value text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT regexp_replace(value COLLATE "C", '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED]', '', 'g')
$$;

-- Converts Arabic and Persian digits to Western ones: arabic.normalize_digits('٢٠٢٦') = '2026'
CREATE OR REPLACE FUNCTION arabic.normalize_digits(value text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT regexp_replace(regexp_replace(
    translate(value COLLATE "C", '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'),
    '([0-9])٫(?=[0-9])', '\1.', 'g'), '([0-9])٬(?=[0-9])', '\1,', 'g')
$$;

-- Converts Western digits to Arabic ones: arabic.to_arabic_digits('2026') = '٢٠٢٦'
CREATE OR REPLACE FUNCTION arabic.to_arabic_digits(value text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT translate(value COLLATE "C", '0123456789', '٠١٢٣٤٥٦٧٨٩')
$$;

-- Whether the text contains Arabic letters.
CREATE OR REPLACE FUNCTION arabic.is_arabic(value text) RETURNS boolean
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT value COLLATE "C" ~ '[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]'
$$;

-- 'ar' فيه عربي بس، 'en' فيه لاتيني بس، '' غير كذا
CREATE OR REPLACE FUNCTION arabic._script(s text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT CASE
    WHEN s COLLATE "C" ~ '[\u0600-\u06FF]' THEN CASE WHEN s COLLATE "C" ~ '[a-zA-Z]' THEN '' ELSE 'ar' END
    WHEN s COLLATE "C" ~ '[a-zA-Z]' THEN 'en'
    ELSE ''
  END
$$;

-- Repairs text that was typed with the wrong keyboard layout: arabic.fix_keyboard('hgvdhq') = 'الرياض'
-- target: the language that was meant, 'ar' or 'en'. NULL works it out from the text.
CREATE OR REPLACE FUNCTION arabic.fix_keyboard(value text, target text DEFAULT NULL) RETURNS text
LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE AS $$
DECLARE
  s text COLLATE "C" := value;
BEGIN
  IF target IS NOT NULL AND target NOT IN ('ar', 'en') THEN
    RAISE EXCEPTION 'target must be ''ar'' or ''en''';
  END IF;
  IF COALESCE(target, CASE arabic._script(s) WHEN 'ar' THEN 'en' ELSE 'ar' END) = 'en' THEN
    s := replace(replace(replace(replace(s, 'لا', 'b'), 'لأ', 'g'), 'لإ', 't'), 'لآ', 'b');
    RETURN translate(s, 'ضصثقفغعهخحجدشسيبلاتنمكطئءؤرىةوزظذأإآ؟،؛ـ', 'qwertyuiop[]asdfghjkl;''zxcvnm,./`hyn?kpj');
  END IF;
  s := replace(replace(replace(replace(s, 'b', 'لا'), 'G', 'لأ'), 'T', 'لإ'), 'B', 'لآ');
  RETURN translate(s,
    'qwertyuiop[]asdfghjkl;''zxcvnm,./`HYN?KPJQWERUIOASDFLZXCVM',
    'ضصثقفغعهخحجدشسيبلاتنمكطئءؤرىةوزظذأإآ؟،؛ـضصثقعهخشسيبمئءؤرة');
END $$;

-- ───────────────────────────── المسافة ─────────────────────────────

-- إذا المسافة أكيد بتتعدّى max_cost نوقف بدري ونرجّع ما لا نهاية
CREATE OR REPLACE FUNCTION arabic._edits(a text, b text, names boolean, weighted boolean, max_cost float8) RETURNS float8
LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  x text[] := string_to_array(a, NULL);
  y text[] := string_to_array(b, NULL);
  n int := length(b);
  hard float8 := CASE WHEN names THEN 10 ELSE 1 END;
  typing boolean := weighted AND NOT names; -- أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين
  wy float8[] := '{}';
  older float8[];
  prev float8[] := '{0}';
  cur float8[];
  w float8;
  d float8;
  row_min float8;
  low float8 := 0;
  c text;
  o text;
  before text;
BEGIN
  -- تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
  FOR j IN 1..n LOOP
    w := CASE WHEN (weighted AND y[j] = 'ء') OR (typing AND j > 1 AND y[j] = y[j - 1]) THEN 0.5 ELSE hard END;
    wy[j] := w;
    prev[j + 1] := prev[j] + w;
  END LOOP;
  FOR i IN 1..length(a) LOOP
    c := x[i];
    w := CASE WHEN (weighted AND c = 'ء') OR (typing AND c = before) THEN 0.5 ELSE hard END;
    row_min := prev[1] + w;
    cur := prev;
    cur[1] := row_min;
    FOR j IN 1..n LOOP
      o := y[j];
      IF c = o THEN
        d := prev[j];
      ELSE
        d := prev[j] + CASE WHEN weighted AND c <> ' ' AND o <> ' ' AND strpos('ضظض ذزذ ذدذ ثسث ثتث صسص طتط قغق حهح', c || o) > 0 THEN 0.5 ELSE hard END;
        IF typing AND i > 1 AND j > 1 AND c = y[j - 1] AND o = before THEN
          d := least(d, older[j - 1] + 1);
        END IF;
      END IF;
      d := least(d, prev[j + 1] + w, cur[j] + wy[j]);
      cur[j + 1] := d;
      IF d < row_min THEN row_min := d; END IF;
    END LOOP;
    IF row_min > max_cost AND low > max_cost THEN RETURN 'Infinity'; END IF;
    low := row_min;
    older := prev;
    prev := cur;
    before := c;
  END LOOP;
  RETURN prev[n + 1];
END $$;

-- Counts the edits between two texts.
-- confusable: a similar letter, a missing "ء" or a doubled letter counts as half a mistake, and swapping two neighbors as one.
-- names: any change other than a similar letter or "ء" counts as 10, which means a different name.
CREATE OR REPLACE FUNCTION arabic.distance(a text, b text, confusable boolean DEFAULT false, names boolean DEFAULT false) RETURNS float8
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT arabic._edits(a COLLATE "C", b COLLATE "C", names, names OR confusable, 'Infinity')
$$;

-- How alike two texts are after normalization, from 0 to 1.
CREATE OR REPLACE FUNCTION arabic.similarity(a text, b text) RETURNS float8
LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  x text COLLATE "C" := replace(arabic.normalize(a, true), ' ', '');
  y text COLLATE "C" := replace(arabic.normalize(b, true), ' ', '');
  size int := greatest(length(x), length(y));
BEGIN
  IF size = 0 THEN RETURN 1; END IF;
  RETURN 1 - arabic._edits(x, y, false, true, 'Infinity') / size;
END $$;

-- ───────────────────── الأسماء: عربي مقابل لاتيني ─────────────────────
-- محمد = Mohammed = Muhammad = Mo7amed
--
-- نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
-- الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
-- أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
--
-- كل وحدة في أربع مصفوفات: الحرف، ونوعه، وتكلفة حذفه إذا ما يقابله شي، وعلامة.
-- النوع: c حرف، v علة لاتيني، g همزة أو عين، l حرف طويل، t تاء مربوطة، A و L ألف ولام "ال"، o غير كذا

-- الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
CREATE OR REPLACE FUNCTION arabic._sounds(u text) RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT CASE u
    WHEN 'b' THEN 'ب' WHEN 'p' THEN 'ب' WHEN 't' THEN 'تطة' WHEN 'th' THEN 'ثذظت' WHEN 'j' THEN 'ج' WHEN 'dj' THEN 'ج'
    WHEN 'g' THEN 'جقغك' WHEN 'h' THEN 'حهة' WHEN 'kh' THEN 'خ' WHEN 'd' THEN 'دض' WHEN 'dh' THEN 'ذضظ' WHEN 'r' THEN 'ر'
    WHEN 'z' THEN 'زذظ' WHEN 's' THEN 'سصث' WHEN 'sh' THEN 'ش' WHEN 'ch' THEN 'ش' WHEN 'gh' THEN 'غ' WHEN 'f' THEN 'ف'
    WHEN 'v' THEN 'ف' WHEN 'ph' THEN 'ف' WHEN 'q' THEN 'قك' WHEN 'k' THEN 'كق' WHEN 'c' THEN 'كقس' WHEN 'l' THEN 'ل'
    WHEN 'm' THEN 'م' WHEN 'n' THEN 'ن' WHEN 'w' THEN 'و' WHEN 'y' THEN 'ي'
    WHEN '2' THEN 'ء' WHEN '3' THEN 'ع' WHEN '5' THEN 'خ' WHEN '6' THEN 'ط' WHEN '7' THEN 'ح' WHEN '8' THEN 'ق' WHEN '9' THEN 'ص'
  END
$$;

CREATE OR REPLACE FUNCTION arabic._vowel(u text) RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT CASE
    WHEN u IN ('a', 'aa') THEN 'a'
    WHEN u IN ('e', 'i', 'ee', 'ii', 'ei', 'ai', 'ay', 'ie', 'ey') THEN 'i'
    WHEN u IN ('o', 'u', 'oo', 'ou', 'uu', 'oe') THEN 'u'
  END
$$;

-- split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
-- العلامة: u يعني "ou" في آخر الكلمة ما تقابل "ع" (Masoud ≠ مسعد)، و e يعني كسرة مو ياء (Salem ≠ سليم)
CREATE OR REPLACE FUNCTION arabic._latin_units(
  latin text, split boolean, apart boolean, OUT t text[], OUT k text[], OUT d float8[], OUT f text[]
) LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  word text;
  u text;
  i int;
  wt text[]; wk text[]; wd float8[];
  n int;
  vowels int[];
  first_vowel int;
  last_vowel int;
  earlier text;
  before text;
  closing boolean;
  inside boolean;
  flag text;
BEGIN
  t := '{}'; k := '{}'; d := '{}'; f := '{}';
  FOREACH word IN ARRAY regexp_split_to_array(replace(replace(lower(latin), 'İ', 'i.'), '’', ''''), '[^a-z0-9'']') LOOP
    CONTINUE WHEN word = '';
    word := regexp_replace(word, 'yy+', 'y', 'g'); -- Sayyid ← Sayid
    wt := '{}'; wk := '{}'; wd := '{}'; vowels := '{}';
    n := 0;
    i := 1;
    WHILE i <= length(word) LOOP
      u := substr(word, i, 2);
      IF COALESCE(arabic._sounds(u), arabic._vowel(u)) IS NULL OR (apart AND u IN ('kh', 'gh', 'sh', 'th', 'dh')) THEN
        u := left(u, 1);
      END IF;
      i := i + length(u);
      IF split AND u IN ('ai', 'ei', 'ay', 'ey', 'ie', 'oe') THEN
        -- Ismail: "ai" ممكن تكون حرفين (ا ، ي). وحرف منها ما يقابله شي: Hussein ≠ حسن
        wt := wt || ARRAY[left(u, 1), replace(right(u, 1), 'y', 'i')];
        wk := wk || ARRAY['v', 'v'];
        wd := wd || ARRAY[0.5, 0.5]::float8[];
        vowels := vowels || ARRAY[n + 1, n + 2];
        n := n + 2;
        CONTINUE;
      END IF;
      CONTINUE WHEN n > 0 AND wt[n] = u AND arabic._sounds(u) IS NOT NULL; -- mm ← m
      n := n + 1;
      wt[n] := u;
      IF arabic._sounds(u) IS NOT NULL THEN
        wk[n] := 'c'; wd[n] := 1;
      ELSIF arabic._vowel(u) IS NOT NULL THEN
        wk[n] := 'v'; wd[n] := length(u) - 1; vowels := vowels || n;
      ELSIF u = '''' THEN
        wk[n] := 'g'; wd[n] := 0;
      ELSE
        wk[n] := 'o'; wd[n] := 1;
      END IF;
    END LOOP;

    -- حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها
    first_vowel := vowels[1];
    last_vowel := vowels[cardinality(vowels)];
    earlier := wt[vowels[cardinality(vowels) - 1]];
    before := NULL;
    FOR j IN 1..n LOOP
      u := wt[j];
      flag := '';
      closing := j = n - 1 AND j = last_vowel; -- حرف العلة الأخير في الكلمة وبعده حرف واحد
      IF wk[j] = 'v' THEN
        inside := u = 'a' AND j > 2 AND j < n;
        IF wd[j] = 0 AND (
          j = 1                                                                      -- Ahmed ≠ الحميد
          OR (j = n AND u <> 'e' AND NOT (before = 'h' AND u = 'a'))                 -- Maliki ≠ الملك ، بس Taha = طه
          OR (closing AND arabic._vowel(u) = 'u' AND arabic._vowel(earlier) <> 'u')  -- Mahmud ≠ محمد ، بس Yusuf = يوسف
          OR (inside AND before = 'y' AND first_vowel IN (j, j - 2))                 -- Ziyad ≠ زيد
          OR (inside AND before = 'i' AND first_vowel = j - 1)                       -- Ziad
          OR (u = 'i' AND j = n - 1 AND wt[n] = 'a')                                 -- Nadia ≠ ندى
        ) THEN
          wd[j] := 0.7;
        END IF;
        IF closing AND j > 2 AND arabic._vowel(u) = 'u' THEN
          flag := 'u';
        ELSIF closing AND u = 'e' AND earlier = 'a' AND before <> 'a' THEN
          flag := 'e';
        END IF;
      ELSIF u = 'h' AND j = n THEN
        wd[j] := 0.5; -- Fatimah
      ELSIF u = 'w' AND j < n AND arabic._vowel(wt[j + 1]) = 'u' THEN
        wd[j] := 0.3; -- Dawood = داود
      END IF;
      before := u;
      -- Abdur Rahman ← Abdurahman
      CONTINUE WHEN cardinality(t) > 0 AND t[cardinality(t)] = u AND wk[j] = 'c';
      t := t || u; k := k || wk[j]; d := d || wd[j]; f := f || flag;
    END LOOP;
  END LOOP;
END $$;

-- العلامة: s اسم من أسماء "عبد" (Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم)
CREATE OR REPLACE FUNCTION arabic._arabic_units(
  name text, OUT t text[], OUT k text[], OUT d float8[], OUT f text[]
) LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  word text;
  previous text := '';
  head text;
  rest text;
  c text;
  flag text;
  kind text;
  cost float8;
  n int := 0;
  at_n int;
  is_first boolean;
  at_t text[] := '{}'; at_k text[] := '{}'; at_d float8[] := '{}'; at_f text[] := '{}';
BEGIN
  name := regexp_replace(name, '[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED]', '', 'g');
  FOREACH word IN ARRAY regexp_split_to_array(name, '[^\u0621-\u064A]+') LOOP
    CONTINUE WHEN word = '';
    -- "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
    head := (regexp_match(word, '^(عبد|[اأ]بو|[اأ]بي|[اأ]م|)ال(?=..)'))[1];
    flag := '';
    rest := word;
    IF head IS NOT NULL THEN
      flag := CASE WHEN COALESCE(NULLIF(head, ''), previous) = 'عبد' THEN 's' ELSE '' END;
      rest := substr(word, length(head) + 3);
    END IF;
    -- حروف أول الاسم المركّب، وبعدها "ال"، وبعدها الباقي
    FOR i IN 1..COALESCE(length(head), 0) LOOP
      c := substr(head, i, 1);
      n := n + 1;
      at_t[n] := c;
      at_f[n] := '';
      IF c IN ('ع', 'أ') OR (c = 'ا' AND n = 1) THEN at_k[n] := 'g'; at_d[n] := CASE WHEN n = 1 THEN 0.7 ELSE 0.3 END;
      ELSIF c IN ('ا', 'و', 'ي') THEN at_k[n] := 'l'; at_d[n] := 1;
      ELSE at_k[n] := 'c'; at_d[n] := 1;
      END IF;
    END LOOP;
    IF head IS NOT NULL THEN
      at_t := at_t || ARRAY['ا', 'ل']; at_k := at_k || ARRAY['A', 'L'];
      at_d := at_d || ARRAY[0, 0]::float8[]; at_f := at_f || ARRAY['', flag];
      n := n + 2;
    END IF;
    at_n := n + 1;
    FOR i IN 1..length(rest) LOOP
      c := substr(rest, i, 1);
      is_first := i = 1;
      n := n + 1;
      cost := 1;
      IF strpos('عءأإآئؤ', c) > 0 OR (c = 'ا' AND is_first AND head IS NULL) THEN
        kind := 'g'; cost := CASE WHEN is_first THEN 0.7 ELSE 0.3 END; -- علي ≠ عالي ، بس Ismail = إسماعيل
      ELSIF strpos('اىوي', c) > 0 THEN kind := 'l';
      ELSIF c = 'ة' THEN kind := 't';
      ELSE
        kind := 'c';
        IF c = 'ه' AND i = length(rest) THEN cost := 0.5; END IF;
      END IF;
      at_t[n] := c; at_k[n] := kind; at_d[n] := cost; at_f[n] := flag;
    END LOOP;
    -- حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
    IF rest ~ '^[عءأإآ][اوي]' AND rest !~ '^.ا.*ي$' THEN at_d[at_n] := 0.3; END IF;
    previous := word;
  END LOOP;

  t := '{}'; k := '{}'; d := '{}'; f := '{}';
  FOR i IN 1..n LOOP
    -- الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
    CONTINUE WHEN i > 1 AND at_t[i - 1] = at_t[i] AND at_k[i - 1] <> 'L' AND at_k[i] NOT IN ('l', 'L');
    t := t || at_t[i]; k := k || at_k[i]; d := d || at_d[i]; f := f || at_f[i];
  END LOOP;
  -- لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
  FOR i IN 1..cardinality(t) LOOP
    IF k[i] = 'L' AND f[i] = '' AND strpos('تثدذرزسشصضطظلن', COALESCE(t[i + 1], '؟')) = 0 THEN d[i] := 1; END IF;
  END LOOP;
END $$;

-- إذا المسافة أكيد بتتعدّى max_cost نوقف بدري
CREATE OR REPLACE FUNCTION arabic._translit(latin text, name text, max_cost float8) RETURNS float8
LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  l record;
  a record;
  n int;
  best float8 := 'Infinity';
  readings int;
  prev float8[];
  cur float8[];
  row_min float8;
  cost float8;
  lk text; lt text; ld float8; lf text; v text; sounds text;
  at text; ak text;
BEGIN
  a := arabic._arabic_units(name);
  n := cardinality(a.t);
  IF n = 0 THEN RETURN best; END IF;
  -- أربع قراءات للاسم اللاتيني، ونتخطى اللي ما تفرق
  readings := CASE WHEN latin ~* '[aei]y|[ae]i|[io]e' THEN 1 ELSE 0 END + CASE WHEN latin ~* '[kgstd]h' THEN 2 ELSE 0 END;
  FOR reading IN 0..3 LOOP
    CONTINUE WHEN (reading & readings) <> reading;
    l := arabic._latin_units(latin, (reading & 1) > 0, (reading & 2) > 0);
    CONTINUE WHEN cardinality(l.t) = 0;
    prev := '{0}';
    FOR j IN 1..n LOOP
      prev[j + 1] := prev[j] + a.d[j];
      -- "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
      IF a.k[j] = 'L' THEN prev[j + 1] := least(prev[j + 1], prev[j - 1]); END IF;
    END LOOP;
    FOR i IN 1..cardinality(l.t) LOOP
      lt := l.t[i]; lk := l.k[i]; ld := l.d[i]; lf := l.f[i];
      sounds := arabic._sounds(lt);
      v := arabic._vowel(lt);
      cur := prev;
      row_min := prev[1] + ld;
      cur[1] := row_min;
      FOR j IN 1..n LOOP
        at := a.t[j];
        ak := a.k[j];
        cost := CASE lk
          WHEN 'c' THEN CASE WHEN strpos(sounds, at) > 0 THEN 0 ELSE 1 END
          WHEN 'g' THEN CASE WHEN ak = 'g' THEN 0 ELSE 1 END
          WHEN 'v' THEN CASE
            WHEN ak = 'g' THEN CASE WHEN lf = 'u' AND at <> 'ؤ' THEN 0.7 ELSE 0 END
            WHEN ak = 'A' THEN 0
            WHEN ak = 'l' THEN CASE
              WHEN at = 'ي' AND lf = 'e' AND a.f[j] = '' THEN 0.7
              WHEN v = CASE at WHEN 'ي' THEN 'i' WHEN 'و' THEN 'u' ELSE 'a' END THEN 0
              ELSE 1 END
            -- الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
            WHEN (ak = 't' OR (at = 'ه' AND a.d[j] = 0.5)) AND (v = 'a' OR lt = 'e') THEN 0
            ELSE 1 END
          ELSE 1 END;
        cost := least(prev[j] + cost, prev[j + 1] + ld, cur[j] + a.d[j]);
        IF ak = 'L' THEN cost := least(cost, cur[j - 1]); END IF;
        cur[j + 1] := cost;
        IF cost < row_min THEN row_min := cost; END IF;
      END LOOP;
      prev := cur;
      EXIT WHEN row_min > max_cost;
    END LOOP;
    CONTINUE WHEN row_min > max_cost;
    best := least(best, floor(prev[n + 1] * 10 + 0.5) / 10);
  END LOOP;
  RETURN best;
END $$;

-- How far a name in Latin letters is from a name in Arabic letters. 0 means the same name.
CREATE OR REPLACE FUNCTION arabic.translit_distance(latin text, name text) RETURNS float8
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT arabic._translit(latin COLLATE "C", name COLLATE "C", 'Infinity')
$$;

-- Whether a Latin spelling and an Arabic name are the same: arabic.is_same_name('Mohammed', 'محمد')
CREATE OR REPLACE FUNCTION arabic.is_same_name(latin text, name text, threshold float8 DEFAULT 0.6) RETURNS boolean
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$ SELECT arabic.translit_distance(latin, name) <= threshold $$;

-- ───────────────────────────── المطابقة ─────────────────────────────

-- الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
CREATE OR REPLACE FUNCTION arabic._compact(s text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT regexp_replace(replace(s, ' ', ''), '(عبد|ابو|ابي|ام)ال', '\1', 'g')
$$;

-- loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
CREATE OR REPLACE FUNCTION arabic._near(a text, b text, names boolean, loose boolean) RETURNS float8
LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  -- الطول يُحسب بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
  la int := CASE WHEN strpos(a, 'ال') = 0 THEN length(a) ELSE length(regexp_replace(a, '(^| )ال(?=[^ ]{2})', '\1', 'g')) END;
  lb int := CASE WHEN strpos(b, 'ال') = 0 THEN length(b) ELSE length(regexp_replace(b, '(^| )ال(?=[^ ]{2})', '\1', 'g')) END;
  size int := CASE WHEN loose AND NOT names THEN greatest(la, lb) ELSE least(la, lb) END;
  max_cost float8;
  d float8;
BEGIN
  IF names THEN
    max_cost := CASE WHEN size <= 6 THEN 0.5 ELSE 1 END; -- حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة
  ELSE
    max_cost := CASE WHEN size <= 3 THEN 0 WHEN size <= 6 THEN 1 ELSE 2 END;
    -- الكلمات القصيرة تقبل حرف شبيه واحد بس
    IF max_cost = 0 AND least(la, lb) >= 3 THEN max_cost := 0.5; END IF;
  END IF;
  -- فرق الطول لحاله يتعدّى المسموح
  IF abs(length(a) - length(b)) * 0.5 > max_cost THEN RETURN 'Infinity'; END IF;
  -- وكل حرف ما له مثيل في الثاني نص خطأ على الأقل
  IF greatest(length(translate(a, b, '')), length(translate(b, a, ''))) * 0.5 > max_cost THEN RETURN 'Infinity'; END IF;
  d := arabic._edits(a, b, names, true, max_cost);
  RETURN CASE WHEN d <= max_cost THEN 3 + d ELSE 'Infinity' END;
END $$;

-- درجة العنصر (الأقل أفضل): 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
-- 3+ تطابق مع أخطاء إملائية، NULL ما فيه تطابق. ونرتّب على rank مو score
CREATE OR REPLACE FUNCTION arabic._score(
  query text, value text, names boolean, searching boolean, OUT score float8, OUT rank float8, OUT gap int
) LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE AS $$
DECLARE
  q text COLLATE "C" := query;
  item text COLLATE "C" := value;
  script text := arabic._script(q);
  other text;
  base text COLLATE "C" := arabic.normalize(q, true);
  forms text[] := ARRAY[base];
  penalties int[] := '{0}';
  size int;
  s text COLLATE "C";
  n text COLLATE "C";
  nc text COLLATE "C";
  m text COLLATE "C";
  mc text COLLATE "C";
  token text COLLATE "C";
  tokens text[];
  d float8;
  near float8;
  r float8;
  part float8; -- اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
BEGIN
  IF value = '' OR base = '' OR (NOT searching AND length(base) < 2) THEN RETURN; END IF;

  s := arabic.normalize(q); -- نقارن كمان مع "ال" (المانيا = ألمانيا)
  IF length(s) >= 2 AND s <> base THEN forms := forms || s::text; penalties := penalties || 0; END IF;
  size := length(forms[cardinality(forms)]);
  IF NOT names THEN
    s := regexp_replace(base, '(^| )(?:[وفبك]ال|لل)(?=[^ ]{3})', '\1', 'g'); -- بالرياض، والرياض، للمدرسة
    IF length(s) >= 2 AND s <> ALL (forms) THEN forms := forms || s::text; penalties := penalties || 1; END IF;
  END IF;
  IF script <> '' THEN
    s := arabic.normalize(arabic.fix_keyboard(q), true);
    IF length(s) >= 2 AND s <> ALL (forms) THEN forms := forms || s::text; penalties := penalties || 1; END IF;
  END IF;

  FOR pass IN 1..2 LOOP
    s := arabic.normalize(item, pass = 1);
    EXIT WHEN pass = 2 AND s = m;
    m := s;
    mc := arabic._compact(m);
    gap := least(gap, abs(length(m) - size)); -- عند التساوي: الأقرب في الطول
    FOR i IN 1..cardinality(forms) LOOP
      n := forms[i];
      nc := arabic._compact(n);
      tokens := string_to_array(n, ' ');
      part := CASE WHEN length(mc) < length(nc) * 0.6 THEN 4.5 ELSE 0 END; -- "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
      r := 0;
      IF n = m OR nc = mc THEN
        d := 0;
      -- وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
      ELSIF (length(m) >= 3 AND (m = ANY (tokens) OR (names AND strpos(' ' || n || ' ', ' ' || m || ' ') > 0)))
        OR (NOT names AND length(m) >= 4 AND strpos(n, m) > 0) THEN
        d := 1;
        r := part;
      ELSIF length(n) >= 4 AND strpos(' ' || m || ' ', ' ' || n || ' ') > 0 THEN
        d := 2;
      ELSE
        d := 'Infinity';
        IF length(nc) >= 3 AND length(mc) >= 3 THEN d := arabic._near(nc, mc, names, searching); END IF;
        IF length(m) >= 3 THEN
          FOREACH token IN ARRAY tokens LOOP
            CONTINUE WHEN length(token) < 3 OR token = n;
            near := arabic._near(token, m, names, false);
            IF near < d THEN d := near; r := part; END IF;
          END LOOP;
        END IF;
        -- بداية الكلمة تكفي في البحث
        IF searching AND d = 'Infinity' AND left(m, length(n)) = n THEN d := 2; END IF;
      END IF;
      d := d + penalties[i];
      r := r + d;
      IF r < 'Infinity' AND (rank IS NULL OR r < rank) THEN score := d; rank := r; END IF;
    END LOOP;
  END LOOP;

  -- اسم لاتيني مقابل اسم عربي (أو العكس)
  IF names AND script <> '' THEN
    other := arabic._script(item);
    IF other <> '' AND other <> script THEN
      d := CASE script WHEN 'en' THEN arabic._translit(q, item, 0.65) ELSE arabic._translit(item, q, 0.65) END;
      IF d <= 0.6 AND (rank IS NULL OR 3 + d < rank) THEN score := 3 + d; rank := 3 + d; END IF;
    END IF;
  END IF;
END $$;

-- Whether two texts are the same, allowing for spelling mistakes: arabic.is_match('مكه', 'مكة')
-- names: a strict mode for people's names. It accepts Latin spellings, but rejects similar names such as محمد and محمود.
CREATE OR REPLACE FUNCTION arabic.is_match(query text, value text, names boolean DEFAULT false) RETURNS boolean
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT (arabic._score(query COLLATE "C", value COLLATE "C", names, false)).rank IS NOT NULL
$$;

-- For search: how close a value is to what the user typed. 0 is an exact match, lower is better, and NULL is not a match.
--   SELECT name FROM cities WHERE arabic.rank('الرايض', name) IS NOT NULL ORDER BY arabic.rank('الرايض', name);
CREATE OR REPLACE FUNCTION arabic.rank(query text, value text, names boolean DEFAULT false) RETURNS float8
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT (arabic._score(query COLLATE "C", value COLLATE "C", names, true)).rank
$$;

-- Filters a list and sorts it from the closest to the furthest. index starts at 1.
CREATE OR REPLACE FUNCTION arabic.search(query text, items text[], names boolean DEFAULT false)
RETURNS TABLE (value text, index int, score float8)
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  SELECT i.value, i.index::int, s.score
  FROM unnest(items) WITH ORDINALITY AS i (value, index), arabic._score(query COLLATE "C", i.value COLLATE "C", names, true) AS s
  WHERE s.rank IS NOT NULL
  ORDER BY s.rank, s.gap, i.index
$$;

-- Returns the closest text in a list, or NULL when nothing is close enough or two items match equally well.
CREATE OR REPLACE FUNCTION arabic.find_best(query text, items text[], names boolean DEFAULT false) RETURNS text
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
  WITH hits AS (
    SELECT i.value, i.index, s.score, s.rank
    FROM unnest(items) WITH ORDINALITY AS i (value, index), arabic._score(query COLLATE "C", i.value COLLATE "C", names, false) AS s
    WHERE s.rank IS NOT NULL
  ), best AS (
    SELECT * FROM hits ORDER BY rank, index LIMIT 1
  )
  SELECT value FROM best
  WHERE score = 0 OR (SELECT count(*) FROM hits WHERE hits.score = best.score) = 1
$$;

COMMIT;
