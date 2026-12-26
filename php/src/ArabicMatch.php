<?php

declare(strict_types=1);

namespace AdawatAr\ArabicMatch;

/**
 * تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.
 * نسخة PHP من arabic-match، وتطلع نفس نتائج نسخة جافاسكربت (src/index.js).
 *
 * @see https://github.com/adawat-ar/arabic-match
 */
final class ArabicMatch
{
    public const VERSION = '0.7.1';

    /**
     * يطبّع النص العربي عشان تصير الكتابات المختلفة لنفس الكلمة متساوية.
     *
     * @param list<string> $keepAl كلمات إضافية تبدأ بـ "ال" وهي مو أداة تعريف
     */
    public static function normalize(
        ?string $text,
        bool $diacritics = true,
        bool $tatweel = true,
        bool $alef = true,
        bool $taMarbuta = true,
        bool $alefMaqsura = true,
        bool $hamza = true,
        bool $persian = true,
        bool $digits = true,
        bool $punctuation = true,
        bool $lowercase = true,
        bool $spaces = true,
        bool $article = false,
        array $keepAl = [],
    ): string {
        $s = self::clean($text);
        if ($diacritics) {
            $s = (string) preg_replace(Tables::DIACRITICS, '', $s);
        }
        if ($tatweel) {
            $s = str_replace('ـ', '', $s);
        }
        if ($article) {
            $s = self::stripArticle($s, $keepAl);
        }
        if ($alef) {
            $s = strtr($s, Tables::ALEF);
        }
        if ($taMarbuta) {
            $s = str_replace('ة', 'ه', $s);
        }
        if ($alefMaqsura) {
            $s = str_replace('ى', 'ي', $s);
        }
        if ($hamza) {
            $s = str_replace(['ؤ', 'ئ'], ['و', 'ي'], $s);
        }
        if ($persian) {
            $s = strtr($s, Tables::PERSIAN);
        }
        if ($digits) {
            $s = self::westernDigits($s);
        }
        if ($lowercase) {
            $s = mb_strtolower($s, 'UTF-8');
        }
        if ($punctuation) {
            $s = (string) preg_replace('/[^\p{L}\p{M}\p{N}\s\x{FEFF}]/u', ' ', $s);
        }
        if ($spaces) {
            $s = trim((string) preg_replace('/[\s\x{FEFF}]+/u', ' ', $s), ' ');
        }

        return $s;
    }

    /** يشيل التشكيل فقط: مُحَمَّد ← محمد */
    public static function removeDiacritics(?string $text): string
    {
        return (string) preg_replace(Tables::DIACRITICS, '', self::clean($text));
    }

    /** يشيل التطويل فقط: مـــرحبا ← مرحبا */
    public static function removeTatweel(?string $text): string
    {
        return str_replace('ـ', '', self::clean($text));
    }

    /** يحوّل الأرقام العربية والفارسية للأرقام الغربية: ٢٠٢٦ ← 2026 */
    public static function normalizeDigits(string|int|float|null $text): string
    {
        return (string) preg_replace(
            ['/([0-9])٫(?=[0-9])/u', '/([0-9])٬(?=[0-9])/u'],
            ['$1.', '$1,'],
            self::westernDigits(self::clean((string) $text)),
        );
    }

    /**
     * يحوّل الأرقام الغربية للأرقام العربية: 2026 ← ٢٠٢٦
     *
     * @param bool $persian    الأرقام الفارسية (۲۰۲۶)
     * @param bool $separators يحوّل الفاصلة العشرية ٣٫٥ وفاصل الآلاف ١٬٠٠٠ بين الأرقام
     */
    public static function toArabicDigits(string|int|float|null $text, bool $persian = false, bool $separators = false): string
    {
        $digits = $persian ? Tables::PERSIAN_DIGITS : Tables::ARABIC_DIGITS;
        $s = str_replace(range('0', '9'), $digits, self::clean((string) $text));
        if ($separators) {
            $d = '[' . implode('', $digits) . ']';
            $s = (string) preg_replace(["/($d)\\.(?=$d)/u", "/($d),(?=$d)/u"], ['$1٫', '$1٬'], $s);
        }

        return $s;
    }

    /** هل النص يحتوي حروف عربية؟ */
    public static function isArabic(?string $text): bool
    {
        return preg_match('/[\x{0600}-\x{06FF}\x{0750}-\x{077F}\x{08A0}-\x{08FF}]/u', self::clean($text)) === 1;
    }

    /**
     * يصلّح النص اللي انكتب واللغة غلط في الكيبورد: hgvdhq ← الرياض
     *
     * @param string $to 'ar' أو 'en' أو 'auto' (يحدد لحاله)
     */
    public static function fixKeyboard(?string $text, string $to = 'auto'): string
    {
        if (!in_array($to, ['auto', 'ar', 'en'], true)) {
            throw new \InvalidArgumentException('$to must be "auto", "ar" or "en"');
        }
        $s = self::clean($text);
        if ($to === 'auto') {
            $to = Matcher::hasArabic($s) && !Matcher::hasLatin($s) ? 'en' : 'ar';
        }
        if ($to === 'ar') {
            $out = '';
            foreach (mb_str_split($s, 1, 'UTF-8') as $ch) {
                $out .= Tables::KB_EN_AR[$ch] ?? Tables::KB_EN_AR[mb_strtolower($ch, 'UTF-8')] ?? $ch;
            }

            return $out;
        }
        static $arEn = null;
        if ($arEn === null) {
            $arEn = [];
            foreach (Tables::KB_EN_AR as $en => $ar) {
                $arEn[$ar] ??= strtolower($en);
            }
        }

        return $s === '' ? '' : strtr($s, $arEn);   // strtr تبدأ بالأطول: لا ، لأ ...
    }

    /** هل الحرفين من الحروف اللي تتلخبط؟ مثل ض و ظ */
    public static function areConfusable(string $a, string $b): bool
    {
        return isset(Tables::CONFUSABLE[$a . $b]);
    }

    /**
     * مسافة ليفنشتاين: عدد التعديلات (إضافة/حذف/تبديل حرف) بين نصين.
     *
     * @param bool $confusable الحرف الشبيه، ونسيان الهمزة "ء"، وتكرار الحرف (جددة) = نص خطأ، وتبديل مكان حرفين جنب بعض (الرايض) = خطأ واحد
     * @param bool $names      أي حرف زايد أو ناقص أو مختلف (غير الشبيه والهمزة) = 10، يعني اسم ثاني
     */
    public static function distance(string $a, string $b, bool $confusable = false, bool $names = false): float
    {
        return self::editDistance(self::clean($a), self::clean($b), $names, $names || $confusable, INF);
    }

    /**
     * @internal
     *
     * @param float $limit إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع INF
     */
    public static function editDistance(string $a, string $b, bool $names, bool $weighted, float $limit): float
    {
        $x = mb_str_split($a, 1, 'UTF-8');
        $y = mb_str_split($b, 1, 'UTF-8');
        $hard = $names ? 10.0 : 1.0;
        $typing = $weighted && !$names;   // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
        // تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
        $cost = static fn (array $s, int $i): float => ($weighted && $s[$i] === 'ء') || ($typing && $i > 0 && $s[$i] === $s[$i - 1]) ? 0.5 : $hard;
        $before = $wy = [];
        $prev = [0.0];
        foreach ($y as $j => $_) {
            $wy[$j] = $cost($y, $j);
            $prev[] = $prev[$j] + $wy[$j];
        }
        $low = 0.0;
        foreach ($x as $i => $c) {
            $wx = $cost($x, $i);
            $left = $rowMin = $prev[0] + $wx;
            $cur = [$left];
            foreach ($y as $j => $ch) {
                $best = $prev[$j];
                if ($c !== $ch) {
                    $best += $weighted && isset(Tables::CONFUSABLE[$c . $ch]) ? 0.5 : $hard;
                    if ($typing && $i > 0 && $j > 0 && $c === $y[$j - 1] && $ch === $x[$i - 1]) {
                        $best = min($best, $before[$j - 1] + 1);
                    }
                }
                $left = min($best, $prev[$j + 1] + $wx, $left + $wy[$j]);
                $cur[] = $left;
                $rowMin = min($rowMin, $left);
            }
            if ($rowMin > $limit && $low > $limit) {
                return INF;
            }
            $low = $rowMin;
            $before = $prev;
            $prev = $cur;
        }

        return $prev[count($y)];
    }

    /**
     * نسبة التشابه بين نصين بعد التطبيع، من 0 إلى 1
     *
     * @param array<string, mixed> $normalizeOptions خيارات normalize بأسمائها
     */
    public static function similarity(?string $a, ?string $b, array $normalizeOptions = []): float
    {
        $options = $normalizeOptions + ['article' => true];
        $x = str_replace(' ', '', self::normalize($a, ...$options));
        $y = str_replace(' ', '', self::normalize($b, ...$options));
        $length = max(mb_strlen($x, 'UTF-8'), mb_strlen($y, 'UTF-8'));

        return $length ? 1 - self::distance($x, $y, confusable: true) / $length : 1.0;
    }

    /** كم يبعد اسم مكتوب بحروف لاتينية عن اسم مكتوب بالعربي (0 = نفس الاسم) */
    public static function translitDistance(string $latin, string $arabic): float
    {
        return Transliteration::distance(self::clean($latin), self::clean($arabic));
    }

    /** هل الاسم اللاتيني هو نفس الاسم العربي؟ Mohammed = محمد */
    public static function isSameName(string $latin, string $arabic, float $threshold = 0.6): bool
    {
        return self::translitDistance($latin, $arabic) <= $threshold;
    }

    /** كم خطأ إملائي نسمح فيه حسب طول الكلمة */
    public static function defaultTolerance(int $length): int
    {
        return $length <= 3 ? 0 : ($length <= 6 ? 1 : 2);
    }

    /**
     * يدوّر على أقرب عنصر للإجابة من قائمة.
     *
     * @param iterable<string|array{value: string, aliases?: list<string>}> $candidates       نصوص، أو ['value' => ..., 'aliases' => [...]]
     * @param bool                                                          $names            وضع الأسماء: يقبل اختلافات الكتابة بس، ويرفض محمد/محمود
     * @param int|float|callable(int): (int|float)|null                     $tolerance        عدد الأخطاء المسموحة، أو دالة تاخذ طول الكلمة
     * @param list<string>                                                  $ignoreAlone      كلمات عامة ما تنقبل لوحدها إلا إذا كانت الاسم كامل
     * @param bool                                                          $allowTies        يرجّع نتيجة حتى لو تطابق عنصرين بنفس الدرجة
     * @param bool                                                          $keyboard         يجرب الإجابة كأنها انكتبت واللغة غلط في الكيبورد
     * @param bool|null                                                     $prefixes         بالرياض، والرياض، للمدرسة (شغّال إلا في وضع الأسماء)
     * @param bool                                                          $conjunctions     وجدة، بجدة
     * @param array<string, mixed>                                          $normalizeOptions خيارات normalize بأسمائها
     */
    public static function findBest(
        ?string $query,
        iterable $candidates,
        bool $names = false,
        int|float|callable|null $tolerance = null,
        array $ignoreAlone = [],
        bool $allowTies = false,
        bool $keyboard = true,
        ?bool $prefixes = null,
        bool $conjunctions = false,
        array $normalizeOptions = [],
    ): ?MatchResult {
        $m = new Matcher(self::clean($query), $tolerance, $keyboard, $prefixes, $names, $conjunctions, $normalizeOptions);
        if (mb_strlen($m->base, 'UTF-8') < 2) {
            return null;
        }
        $generic = in_array($m->base, array_map(static fn (string $s): string => $m->norm($s), $ignoreAlone), true);
        $found = [];
        $index = 0;
        foreach ($candidates as $key => $item) {
            [$value, $all] = self::namesOf($item);
            [$score, $rank, $via] = $m->score($all);
            if ($score < INF) {
                $found[] = [$rank, new MatchResult($value, $item, $index, $key, $score, $via)];
            }
            $index++;
        }
        if (!$found) {
            return null;
        }
        [$bestRank, $best] = $found[0];
        foreach ($found as [$rank, $match]) {
            if ($rank < $bestRank) {
                [$bestRank, $best] = [$rank, $match];
            }
        }
        if (!$best->exact) {
            $tie = array_filter($found, static fn (array $f): bool => $f[1] !== $best && $f[1]->score === $best->score);
            if ($generic || ($tie && !$allowTies)) {
                return null;
            }
        }

        return $best;
    }

    /**
     * هل النصين نفس الشي مع التسامح في الإملاء؟
     *
     * @param mixed ...$options نفس خيارات findBest بأسمائها، مثل names: true
     */
    public static function isMatch(?string $a, string $b, mixed ...$options): bool
    {
        return self::findBest($a, [$b], ...$options) !== null;
    }

    /**
     * يصفّي قائمة حسب نص البحث ويرتّبها من الأقرب للأبعد. الخيارات نفس findBest.
     *
     * @param iterable<string|array{value: string, aliases?: list<string>}> $candidates
     * @param array<string, mixed>                                          $normalizeOptions
     *
     * @return list<MatchResult>
     */
    public static function search(
        ?string $query,
        iterable $candidates,
        ?int $limit = null,
        bool $names = false,
        int|float|callable|null $tolerance = null,
        bool $keyboard = true,
        ?bool $prefixes = null,
        bool $conjunctions = false,
        array $normalizeOptions = [],
    ): array {
        $m = new Matcher(self::clean($query), $tolerance, $keyboard, $prefixes, $names, $conjunctions, $normalizeOptions);
        if ($m->base === '') {
            return [];
        }
        $out = [];
        $index = 0;
        foreach ($candidates as $key => $item) {
            [$value, $all] = self::namesOf($item);
            [$score, $rank, $via, $gap] = $m->score($all, true);
            if ($score < INF) {
                $out[] = [$rank, $gap, $index, new MatchResult($value, $item, $index, $key, $score, $via)];
            }
            $index++;
        }
        usort($out, static fn (array $a, array $b): int => [$a[0], $a[1], $a[2]] <=> [$b[0], $b[1], $b[2]]);
        $out = array_column($out, 3);

        return $limit === null ? $out : array_slice($out, 0, max($limit, 0));
    }

    /**
     * يلقى الكلمة داخل نص (حتى لو مشكّل أو فيه أخطاء) ويرجّع النص مقسّم لأجزاء.
     * النص الأصلي يبقى كما هو بتشكيله، بس ينقسم.
     *
     * @param mixed ...$options نفس خيارات findBest بأسمائها
     *
     * @return list<array{text: string, match: bool}>
     */
    public static function highlight(?string $text, ?string $query, bool $fuzzy = true, mixed ...$options): array
    {
        $query = self::clean($query);
        $whole = self::clean($text);
        $src = mb_str_split($whole, 1, 'UTF-8');
        $n = count($src);
        if ($n === 0) {
            return [];
        }
        $q = implode('', array_map(self::charKey(...), mb_str_split($query, 1, 'UTF-8')));
        $q = trim((string) preg_replace('/[\s\x{FEFF}]+/u', ' ', $q), ' ');
        if ($q === '') {
            return [['text' => $whole, 'match' => false]];
        }

        // النص بعد التطبيع، ومع كل حرف مكانه في الأصل
        $norm = $where = $keys = [];
        foreach ($src as $i => $ch) {
            $keys[$i] = self::charKey($ch);
            foreach (mb_str_split($keys[$i], 1, 'UTF-8') as $c) {
                $norm[] = $c;
                $where[] = $i;
            }
        }
        $isWord = array_map(static fn (string $ch): bool => preg_match('/^[\p{L}\p{M}\p{N}]$/u', $ch) === 1, $src);
        $flat = implode('', $norm);
        $length = mb_strlen($q, 'UTF-8');

        $spans = [];
        // 1) تطابق مباشر بعد التطبيع
        for ($at = mb_strpos($flat, $q, 0, 'UTF-8'); $at !== false; $at = mb_strpos($flat, $q, $at + 1, 'UTF-8')) {
            $spans[] = [$where[$at], $where[$at + $length - 1] + 1];
        }
        $exact = $spans;
        // 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
        if ($fuzzy) {
            $words = [];
            for ($i = 0; $i < $n; $i = max($j, $i + 1)) {
                for ($j = $i; $j < $n && $isWord[$j]; $j++);
                if ($j > $i) {
                    $words[] = [$i, $j];
                }
            }
            $k = substr_count($q, ' ') + 1;
            $options['keyboard'] = false;
            for ($w = 0; $w + $k <= count($words); $w++) {
                $a = $words[$w][0];
                $b = $words[$w + $k - 1][1];
                foreach ($exact as [$x, $y]) {
                    if ($x < $b && $y > $a) {
                        continue 2;   // فيها تطابق مباشر: نكتفي فيه
                    }
                }
                if (self::isMatch(implode('', array_slice($src, $a, $b - $a)), $query, ...$options)) {
                    $spans[] = [$a, $b];
                }
            }
        }
        if (!$spans) {
            return [['text' => $whole, 'match' => false]];
        }

        // نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
        foreach ($spans as &$span) {
            while ($span[1] < $n && $keys[$span[1]] === '' && $isWord[$span[1]]) {
                $span[1]++;
            }
        }
        unset($span);
        usort($spans, static fn (array $a, array $b): int => $a[0] <=> $b[0]);
        $merged = [];
        foreach ($spans as $span) {
            $last = count($merged) - 1;
            if ($last >= 0 && $span[0] <= $merged[$last][1]) {
                $merged[$last][1] = max($merged[$last][1], $span[1]);
            } else {
                $merged[] = $span;
            }
        }
        $out = [];
        $pos = 0;
        $part = static function (int $from, int $to, bool $match) use (&$out, $src): void {
            if ($to > $from) {
                $out[] = ['text' => implode('', array_slice($src, $from, $to - $from)), 'match' => $match];
            }
        };
        foreach ($merged as [$a, $b]) {
            $part($pos, $a, false);
            $part($a, $b, true);
            $pos = $b;
        }
        $part($pos, $n, false);

        return $out;
    }

    /**
     * نفس highlight بس يرجّع HTML جاهز، والكلمة داخل <mark>. النص ينحمى من الأكواد (escape).
     *
     * @param mixed ...$options نفس خيارات highlight بأسمائها
     */
    public static function highlightHtml(?string $text, ?string $query, string $tag = 'mark', mixed ...$options): string
    {
        $out = '';
        foreach (self::highlight($text, $query, ...$options) as $p) {
            $safe = strtr($p['text'], ['&' => '&amp;', '<' => '&lt;', '>' => '&gt;', '"' => '&quot;', "'" => '&#39;']);
            $out .= $p['match'] ? "<$tag>$safe</$tag>" : $safe;
        }

        return $out;
    }

    /** نص فاضي بدل null، والحروف التالفة (مو UTF-8) تنبدل بـ "?" عشان ما تخرّب البحث */
    private static function clean(?string $text): string
    {
        return $text === null ? '' : (mb_check_encoding($text, 'UTF-8') ? $text : mb_scrub($text, 'UTF-8'));
    }

    private static function westernDigits(string $s): string
    {
        return str_replace([...Tables::ARABIC_DIGITS, ...Tables::PERSIAN_DIGITS], [...range('0', '9'), ...range('0', '9')], $s);
    }

    /** تطبيع حرف واحد (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي */
    private static function charKey(string $ch): string
    {
        return self::normalize($ch, punctuation: false, spaces: false);
    }

    /**
     * يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم.
     *
     * @param list<string> $extra
     */
    private static function stripArticle(string $s, array $extra): string
    {
        $keep = [...Tables::KEEP_AL, ...array_map(static fn (string $w): string => strtr($w, Tables::LIGHT), $extra)];

        return (string) preg_replace_callback('/(?<![\p{L}\p{M}])ال([\p{L}\p{M}]+)/u', static function (array $m) use ($keep): string {
            $bare = (string) preg_replace('/\p{M}/u', '', $m[0]);
            if (mb_strlen($bare, 'UTF-8') < 4 || in_array(strtr($bare, Tables::LIGHT), $keep, true)) {
                return $m[0];
            }

            return $m[1];
        }, $s);
    }

    /** @return array{string, list<string>} */
    private static function namesOf(mixed $item): array
    {
        if (is_array($item)) {
            $value = (string) $item['value'];
            $all = [$value, ...array_map(strval(...), array_values($item['aliases'] ?? []))];
        } else {
            $value = (string) $item;
            $all = [$value];
        }

        return [$value, array_values(array_filter(array_map(self::clean(...), $all), static fn (string $s): bool => $s !== ''))];
    }
}
