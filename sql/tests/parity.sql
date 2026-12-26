-- كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
-- وهنا نتأكد إن نسخة PostgreSQL تطلع نفس النتيجة بالضبط (للدوال والخيارات الموجودة فيها).
--
--   psql -v ON_ERROR_STOP=1 -v vectors=dart/test/vectors.json -f sql/arabic_match.sql -f sql/tests/parity.sql

\set QUIET on
\pset pager off
CREATE TEMP TABLE raw (line text);
\set load '\\copy raw FROM PROGRAM ''node sql/tests/lines.mjs ' :vectors ''' WITH (FORMAT csv, DELIMITER E''\\x01'', QUOTE E''\\x02'')'
:load
CREATE TEMP TABLE vectors AS
  SELECT row_number() OVER () AS id, line::jsonb ->> 0 AS fn, line::jsonb -> 1 AS args, line::jsonb -> 2 AS want FROM raw;

-- الخيارات الموجودة في نسخة PostgreSQL
CREATE FUNCTION pg_temp.supported(fn text, args jsonb) RETURNS boolean LANGUAGE sql AS $$
  SELECT CASE
    WHEN fn IN ('removeDiacritics', 'normalizeDigits', 'isArabic', 'translitDistance') THEN true
    WHEN fn IN ('normalize', 'toArabicDigits') THEN COALESCE(args -> 1, '{}') - 'article' = '{}'
    WHEN fn = 'fixKeyboard' THEN true
    WHEN fn IN ('distance', 'isSameName') THEN true
    WHEN fn = 'similarity' THEN COALESCE(args -> 2, '{}') = '{}'
    WHEN fn IN ('isMatch', 'findBest', 'search') THEN
      COALESCE(args -> 2, '{}') - 'names' - 'limit' = '{}'
      AND (fn = 'isMatch' OR NOT jsonb_path_exists(args -> 1, '$[*] ? (@.type() != "string")'))
    ELSE false
  END
$$;

CREATE FUNCTION pg_temp.list(items jsonb) RETURNS text[] LANGUAGE sql AS $$
  SELECT COALESCE(array_agg(x ORDER BY i), '{}') FROM jsonb_array_elements_text(items) WITH ORDINALITY AS t (x, i)
$$;

CREATE FUNCTION pg_temp.num(x float8) RETURNS text LANGUAGE sql AS $$
  SELECT CASE WHEN x = 'Infinity' THEN 'Infinity' ELSE trim_scale(round(x::numeric, 10))::text END
$$;

CREATE FUNCTION pg_temp.run(fn text, args jsonb) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  a text := COALESCE(args ->> 0, '');
  b text := COALESCE(args ->> 1, '');
  o jsonb := COALESCE(args -> 2, '{}');
  names boolean := COALESCE((o ->> 'names')::boolean, false);
BEGIN
  RETURN CASE fn
    WHEN 'normalize' THEN arabic.normalize(a, COALESCE((args -> 1 ->> 'article')::boolean, false))
    WHEN 'removeDiacritics' THEN arabic.remove_diacritics(a)
    WHEN 'normalizeDigits' THEN arabic.normalize_digits(a)
    WHEN 'toArabicDigits' THEN arabic.to_arabic_digits(a)
    WHEN 'isArabic' THEN arabic.is_arabic(a)::text
    WHEN 'fixKeyboard' THEN arabic.fix_keyboard(a, NULLIF(args -> 1 ->> 'to', 'auto'))
    WHEN 'distance' THEN pg_temp.num(arabic.distance(a, b, COALESCE((o ->> 'confusable')::boolean, false), names))
    WHEN 'similarity' THEN pg_temp.num(arabic.similarity(a, b))
    WHEN 'translitDistance' THEN pg_temp.num(arabic.translit_distance(a, b))
    WHEN 'isSameName' THEN arabic.is_same_name(a, b, COALESCE((o ->> 'threshold')::float8, 0.6))::text
    WHEN 'isMatch' THEN arabic.is_match(a, b, names)::text
    WHEN 'findBest' THEN COALESCE(arabic.find_best(a, pg_temp.list(args -> 1), names), '-')
    WHEN 'search' THEN (SELECT COALESCE(string_agg(value || '|' || index - 1 || '|' || pg_temp.num(score), ',' ORDER BY n), '')
      FROM (SELECT *, row_number() OVER () AS n FROM arabic.search(a, pg_temp.list(args -> 1), names)) AS s
      WHERE n <= COALESCE((o ->> 'limit')::int, 1000000))
  END;
END $$;

CREATE FUNCTION pg_temp.expected(fn text, want jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT CASE
    WHEN fn = 'findBest' THEN COALESCE(want ->> 'value', '-')
    WHEN fn = 'search' THEN (SELECT COALESCE(string_agg(x ->> 'value' || '|' || (x ->> 'index') || '|' || pg_temp.num((x ->> 'score')::float8), ',' ORDER BY i), '')
      FROM jsonb_array_elements(want) WITH ORDINALITY AS t (x, i))
    WHEN fn IN ('distance', 'similarity', 'translitDistance') THEN pg_temp.num((want #>> '{}')::float8)
    ELSE want #>> '{}'
  END
$$;

CREATE TEMP TABLE results AS
  SELECT *, pg_temp.run(fn, args) AS got, pg_temp.expected(fn, want) AS expected FROM vectors WHERE pg_temp.supported(fn, args);

SELECT fn, args, expected, got FROM results WHERE got IS DISTINCT FROM expected LIMIT 10;
SELECT count(*) || ' of ' || (SELECT count(*) FROM vectors) || ' cases, ' || count(*) FILTER (WHERE got IS DISTINCT FROM expected) || ' different' AS result FROM results;

DO $$
BEGIN
  ASSERT (SELECT count(*) FROM results) > 1500, 'too few cases';
  ASSERT NOT EXISTS (SELECT 1 FROM results WHERE got IS DISTINCT FROM expected), 'different results';
  -- تشتغل في الفهارس، ومع أي ترتيب لغوي
  CREATE TEMP TABLE cities (name text COLLATE "ar-x-icu", key text GENERATED ALWAYS AS (arabic.normalize(name, true)) STORED);
  CREATE INDEX ON cities (arabic.normalize(name));
  INSERT INTO cities VALUES ('الرِّياض'), ('جدة'), ('مكة المكرمة');
  ASSERT (SELECT key FROM cities WHERE name = 'جدة') = 'جده';
  ASSERT (SELECT array_agg(name) FROM cities WHERE arabic.is_match('الرايض', name)) = ARRAY['الرِّياض'];
  ASSERT (SELECT name FROM cities ORDER BY arabic.rank('بمكه', name) LIMIT 1) IS NOT NULL;
  ASSERT arabic.is_match(NULL, 'جدة') IS NULL;
END $$;
