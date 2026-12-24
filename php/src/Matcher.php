<?php

declare(strict_types=1);

namespace AdawatAr\ArabicMatch;

/** @internal يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة */
final class Matcher
{
    public readonly string $base;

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
     * @return array{float, ?string}
     */
    public function score(array $names, bool $startsWith = false): array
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
        $best = INF;
        $via = null;
        foreach ($keys as $key) {
            foreach ($this->variants as $v) {
                $d = $this->scorePair($v['text'], $v['tokens'], $key);
                if ($startsWith && $d === INF && $v['text'] !== '' && str_starts_with($key, $v['text'])) {
                    $d = 2.0;   // بداية الكلمة تكفي في البحث
                }
                $d += $v['penalty'];
                if ($d < $best) {
                    $best = $d;
                    $via = $v['via'];
                }
            }
        }
        if ($this->names) {
            $d = $this->translitScore($names);
            if ($d < $best) {
                $best = $d;
                $via = 'transliteration';
            }
        }

        return [$best, $via];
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
     * درجة المطابقة (الأقل أفضل):
     * 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
     * 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، INF ما فيه تطابق
     *
     * @param list<string> $tokens
     */
    private function scorePair(string $n, array $tokens, string $m): float
    {
        if ($n === $m) {
            return 0.0;
        }
        $nc = self::compact($n);
        $mc = self::compact($m);
        if ($nc === $mc) {
            return 0.0;
        }
        $length = mb_strlen($m, 'UTF-8');
        if (!$this->names && $length >= 4 && str_contains($n, $m)) {
            return 1.0;
        }
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        if ($this->names && $length >= 3 && str_contains(" $n ", " $m ")) {
            return 1.0;
        }
        if ($length >= 3 && in_array($m, $tokens, true)) {
            return 1.0;
        }
        if (mb_strlen($n, 'UTF-8') >= 4 && str_contains(" $m ", " $n ")) {
            return 2.0;
        }
        $best = INF;
        if (mb_strlen($nc, 'UTF-8') >= 3 && mb_strlen($mc, 'UTF-8') >= 3) {
            $best = $this->near($nc, $mc);
        }
        if ($length >= 3) {
            foreach ($tokens as $t) {
                if ($t !== $n) {
                    $best = min($best, $this->near($t, $m));
                }
            }
        }

        return $best;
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

    private function near(string $a, string $b): float
    {
        $la = self::coreLength($a);
        $lb = self::coreLength($b);
        if ($this->names) {   // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
            $limit = min($la, $lb) <= 6 ? 0.5 : 1.0;
        } else {
            $limit = (float) min(($this->tolerance)($la), ($this->tolerance)($lb));
            if ($limit === 0.0 && min($la, $lb) >= 3) {
                $limit = 0.5;   // الكلمات القصيرة تقبل حرف شبيه واحد بس
            }
        }
        if (abs(mb_strlen($a, 'UTF-8') - mb_strlen($b, 'UTF-8')) * 0.5 > $limit) {
            return INF;   // فرق الطول لحاله يتعدّى المسموح
        }
        $d = ArabicMatch::distance($a, $b, confusable: true, names: $this->names);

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
