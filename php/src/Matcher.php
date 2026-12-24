<?php

declare(strict_types=1);

namespace AdawatAr\ArabicMatch;

/** @internal يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة */
final class Matcher
{
    public readonly string $base;

    /** ترتيب النتائج: اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي */
    private const PART = 4.5;

    private readonly int $length;

    /** @var list<array{text: string, penalty: int, via: ?string, tokens: list<string>}> */
    private array $variants = [];
    private readonly \Closure $tolerance;
    private readonly bool $latin;
    private readonly bool $arabic;

    /** @param array<string, mixed> $normalizeOptions */
    public function __construct(
        private readonly string $query,
        int|float|callable|null $tolerance,
        bool $keyboard,
        ?bool $prefixes,
        private readonly bool $names,
        bool $conjunctions,
        private readonly array $normalizeOptions,
    ) {
        $this->tolerance = match (true) {
            $tolerance === null => ArabicMatch::defaultTolerance(...),
            is_int($tolerance), is_float($tolerance) => static fn (int $length): int|float => $tolerance,
            default => $tolerance(...),
        };
        $this->base = $this->norm($query);
        $this->variants[] = ['text' => $this->base, 'penalty' => 0, 'via' => null, 'tokens' => self::tokens($this->base)];
        $this->add($this->norm($query, false), 0, null);   // نقارن كمان مع "ال" (المانيا = ألمانيا)
        $this->length = mb_strlen($this->variants[1]['text'] ?? $this->base, 'UTF-8');
        if ($prefixes ?? !$names) {
            // حروف قبل "ال": بالرياض، والرياض، للمدرسة
            $this->add((string) preg_replace('/(^|\s)(?:[وفبك]ال|لل)(?=\S{3,})/u', '$1', $this->base), 1, 'prefix');
            // و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
            if ($conjunctions) {
                $this->add((string) preg_replace('/(^|\s)[وبلف](?=\S{3,})/u', '$1', $this->base), 1, 'prefix');
            }
        }
        $this->latin = self::hasLatin($query) && !self::hasArabic($query);
        $this->arabic = self::hasArabic($query) && !self::hasLatin($query);
        if ($keyboard && ($this->latin || $this->arabic)) {
            $this->add($this->norm(ArabicMatch::fixKeyboard($query, $this->latin ? 'ar' : 'en')), 1, 'keyboard');
        }
    }

    public static function hasArabic(string $s): bool
    {
        return preg_match('/[\x{0600}-\x{06FF}]/u', $s) === 1;
    }

    public static function hasLatin(string $s): bool
    {
        return preg_match('/[A-Za-z]/', $s) === 1;
    }

    public function norm(string $text, bool $article = true): string
    {
        return ArabicMatch::normalize($text, ...($article ? $this->normalizeOptions + ['article' => true] : ['article' => false] + $this->normalizeOptions));
    }

    /**
     * @param list<string> $names القيمة والأسماء البديلة
     *
     * @return array{float, float, ?string, int} الدرجة، والرقم اللي نرتّب عليه، وكيف تطابق، وفرق الطول
     */
    public function score(array $names, bool $searching = false): array
    {
        $keys = [];
        foreach ([true, false] as $article) {
            foreach ($names as $name) {
                $key = $this->norm($name, $article);
                if (!in_array($key, $keys, true)) {
                    $keys[] = $key;
                }
            }
        }
        $best = $bestRank = INF;
        $via = null;
        foreach ($keys as $key) {
            foreach ($this->variants as $v) {
                [$d, $part] = $this->scorePair($v['text'], $v['tokens'], $key, $searching);
                if ($searching && $d === INF && $v['text'] !== '' && str_starts_with($key, $v['text'])) {
                    $d = 2.0;   // بداية الكلمة تكفي في البحث
                }
                $d += $v['penalty'];
                $rank = $d + ($part ? self::PART : 0);
                if ($rank < $bestRank) {
                    [$best, $bestRank, $via] = [$d, $rank, $v['via']];
                }
            }
        }
        if ($this->names) {
            $d = $this->translitScore($names);
            if ($d < $bestRank) {
                [$best, $bestRank, $via] = [$d, $d, 'transliteration'];
            }
        }
        // عند التساوي: الأقرب في الطول
        $gap = $searching && $best < INF ? min(array_map(fn (string $k): int => abs(mb_strlen($k, 'UTF-8') - $this->length), $keys)) : 0;

        return [$best, $bestRank, $via, $gap];
    }

    private function add(string $text, int $penalty, ?string $via): void
    {
        if (mb_strlen($text, 'UTF-8') >= 2 && !in_array($text, array_column($this->variants, 'text'), true)) {
            $this->variants[] = ['text' => $text, 'penalty' => $penalty, 'via' => $via, 'tokens' => self::tokens($text)];
        }
    }

    /** @return list<string> */
    private static function tokens(string $text): array
    {
        return array_values(array_filter(explode(' ', $text), static fn (string $t): bool => mb_strlen($t, 'UTF-8') >= 3));
    }

    /**
     * درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة:
     * 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
     * 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، INF ما فيه تطابق
     *
     * @param list<string> $tokens
     *
     * @return array{float, bool}
     */
    private function scorePair(string $n, array $tokens, string $m, bool $searching): array
    {
        if ($n === $m) {
            return [0.0, false];
        }
        $nc = self::compact($n);
        $mc = self::compact($m);
        if ($nc === $mc) {
            return [0.0, false];
        }
        $length = mb_strlen($m, 'UTF-8');
        $ncLength = mb_strlen($nc, 'UTF-8');
        $mcLength = mb_strlen($mc, 'UTF-8');
        $part = $mcLength < $ncLength * 0.6;   // "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
        if (!$this->names && $length >= 4 && str_contains($n, $m)) {
            return [1.0, $part];
        }
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        if ($this->names && $length >= 3 && str_contains(" $n ", " $m ")) {
            return [1.0, $part];
        }
        if ($length >= 3 && in_array($m, $tokens, true)) {
            return [1.0, $part];
        }
        if (mb_strlen($n, 'UTF-8') >= 4 && str_contains(" $m ", " $n ")) {
            return [2.0, false];
        }
        $best = INF;
        $bestPart = false;
        if ($ncLength >= 3 && $mcLength >= 3) {
            $best = $this->near($nc, $mc, $searching);
        }
        if ($length >= 3) {
            foreach ($tokens as $t) {
                if ($t !== $n && ($d = $this->near($t, $m, false)) < $best) {
                    $best = $d;
                    $bestPart = $part;
                }
            }
        }

        return [$best, $bestPart];
    }

    /** الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد */
    private static function compact(string $x): string
    {
        return (string) preg_replace('/(عبد|ابو|ابي|ام)ال/u', '$1', str_replace(' ', '', $x));
    }

    /** الطول يُحسب بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها */
    private static function coreLength(string $x): int
    {
        return mb_strlen((string) preg_replace('/(^| )ال(?=\S{2})/u', '$1', $x), 'UTF-8');
    }

    /** loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال" */
    private function near(string $a, string $b, bool $loose): float
    {
        $la = self::coreLength($a);
        $lb = self::coreLength($b);
        if ($this->names) {   // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
            $limit = min($la, $lb) <= 6 ? 0.5 : 1.0;
        } else {
            $ta = ($this->tolerance)($la);
            $tb = ($this->tolerance)($lb);
            $limit = (float) ($loose ? max($ta, $tb) : min($ta, $tb));
            if ($limit === 0.0 && min($la, $lb) >= 3) {
                $limit = 0.5;   // الكلمات القصيرة تقبل حرف شبيه واحد بس
            }
        }
        if (abs(mb_strlen($a, 'UTF-8') - mb_strlen($b, 'UTF-8')) * 0.5 > $limit) {
            return INF;   // فرق الطول لحاله يتعدّى المسموح
        }
        $d = ArabicMatch::editDistance($a, $b, $this->names, true, $limit);

        return $d <= $limit ? 3 + $d : INF;
    }

    /**
     * اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
     *
     * @param list<string> $names
     */
    private function translitScore(array $names): float
    {
        $best = INF;
        foreach ($names as $name) {
            if ($this->latin && self::hasArabic($name) && !self::hasLatin($name)) {
                $d = Transliteration::distance($this->query, $name);
            } elseif ($this->arabic && self::hasLatin($name) && !self::hasArabic($name)) {
                $d = Transliteration::distance($name, $this->query);
            } else {
                continue;
            }
            if ($d <= 0.6) {
                $best = min($best, 3 + $d);
            }
        }

        return $best;
    }
}
