<?php

declare(strict_types=1);

namespace AdawatAr\ArabicMatch;

/**
 * مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed
 *
 * الفكرة: نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
 * الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
 * أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
 *
 * @internal استخدم ArabicMatch::translitDistance
 */
final class Transliteration
{
    /** الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها */
    private const CONS = [
        'b' => 'ب', 'p' => 'ب', 't' => 'تطة', 'th' => 'ثذظت', 'j' => 'ج', 'dj' => 'ج', 'g' => 'جقغك', 'h' => 'حهة', 'kh' => 'خ',
        'd' => 'دض', 'dh' => 'ذضظ', 'r' => 'ر', 'z' => 'زذظ', 's' => 'سصث', 'sh' => 'ش', 'ch' => 'ش', 'gh' => 'غ', 'f' => 'ف',
        'v' => 'ف', 'ph' => 'ف', 'q' => 'قك', 'k' => 'كق', 'c' => 'كقس', 'l' => 'ل', 'm' => 'م', 'n' => 'ن', 'w' => 'و', 'y' => 'ي',
        '2' => 'ء', '3' => 'ع', '5' => 'خ', '6' => 'ط', '7' => 'ح', '8' => 'ق', '9' => 'ص',
    ];
    private const SHORT = ['a' => 'a', 'e' => 'i', 'i' => 'i', 'o' => 'u', 'u' => 'u'];
    private const LONG = ['aa' => 'a', 'ee' => 'i', 'ii' => 'i', 'oo' => 'u', 'ou' => 'u', 'uu' => 'u', 'ei' => 'i', 'ai' => 'i',
        'ay' => 'i', 'ie' => 'i', 'ey' => 'i', 'oe' => 'u'];
    private const DIPHTHONG = ['ai' => 1, 'ei' => 1, 'ay' => 1, 'ey' => 1, 'ie' => 1, 'oe' => 1];
    private const GLOTTAL = ['ع' => 1, 'ء' => 1, 'أ' => 1, 'إ' => 1, 'آ' => 1, 'ئ' => 1, 'ؤ' => 1];
    private const LONG_AR = ['ا' => 'a', 'ى' => 'a', 'و' => 'u', 'ي' => 'i'];

    public static function distance(string $latin, string $arabic): float
    {
        $a = self::arabicUnits($arabic);

        return min(self::align(self::latinUnits($latin, false), $a), self::align(self::latinUnits($latin, true), $a));
    }

    /**
     * كل وحدة: u الحرف، kind نوعه، del تكلفة حذفه (ما يقابله شي بالعربي)
     *
     * @return list<array{u: string, kind: string, del: float}>
     */
    private static function latinUnits(string $s, bool $split): array
    {
        $s = str_replace('’', "'", mb_strtolower($s, 'UTF-8'));
        $s = (string) preg_replace("/[^a-z0-9']/", '', $s);
        $out = [];
        for ($i = 0, $n = strlen($s); $i < $n;) {
            $two = substr($s, $i, 2);
            $u = strlen($two) === 2 && (isset(self::LONG[$two]) || isset(self::CONS[$two])) ? $two : $s[$i];
            $i += strlen($u);
            if ($split && isset(self::DIPHTHONG[$u])) {   // Ismail: "ai" ممكن تكون حرفين (ا ، ي)
                // حرف من "ai" ما يقابله شي: Hussein ≠ حسن
                $out[] = ['u' => $u[0], 'kind' => 'vowel', 'del' => 0.5];
                $out[] = ['u' => $u[1] === 'y' ? 'i' : $u[1], 'kind' => 'vowel', 'del' => 0.5];
                continue;
            }
            if ($out && isset(self::CONS[$u]) && $out[count($out) - 1]['u'] === $u) {
                continue;   // mm ← m
            }
            $out[] = match (true) {
                $u === "'" => ['u' => $u, 'kind' => 'glottal', 'del' => 0.0],
                isset(self::CONS[$u]) => ['u' => $u, 'kind' => 'cons', 'del' => $u === 'h' ? 0.5 : 1.0],   // Fatimah ، Allah
                isset(self::LONG[$u]) => ['u' => $u, 'kind' => 'vowel', 'del' => 1.0],
                isset(self::SHORT[$u]) => ['u' => $u, 'kind' => 'vowel', 'del' => 0.0],
                default => ['u' => $u, 'kind' => 'other', 'del' => 1.0],
            };
        }

        return $out;
    }

    /** @return list<array{ch: string, kind: string, del: float}> */
    private static function arabicUnits(string $s): array
    {
        $s = (string) preg_replace('/[\x{0610}-\x{061A}\x{064B}-\x{065F}\x{0670}\x{06D6}-\x{06ED}\x{0640}]/u', '', $s);
        $words = preg_split('/[^\x{0621}-\x{064A}]+/u', $s, -1, PREG_SPLIT_NO_EMPTY) ?: [];
        $out = [];
        foreach ($words as $word) {
            $chars = mb_str_split($word, 1, 'UTF-8');
            $start = 0;
            // "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
            if (preg_match('/^(عبد|ابو|أبو|ابي|أبي|ام|أم)?ال.{2,}$/u', $word, $m)) {
                $start = mb_strlen($m[1] ?? '', 'UTF-8');
                for ($i = 0; $i < $start; $i++) {
                    $out[] = self::unit($chars[$i], $out === [], false);
                }
                $out[] = ['ch' => 'ا', 'kind' => 'artAlif', 'del' => 0.0];   // Abdurrahman ، Abd Rahman
                $out[] = ['ch' => 'ل', 'kind' => 'artLam', 'del' => 0.0];
                $start += 2;
            }
            for ($i = $start, $n = count($chars); $i < $n; $i++) {
                $out[] = self::unit($chars[$i], $i === 0, $i === $n - 1);
            }
        }
        // الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
        $units = [];
        foreach ($out as $i => $u) {
            if ($i > 0 && $out[$i - 1]['ch'] === $u['ch'] && $out[$i - 1]['kind'] !== 'artLam' && !in_array($u['kind'], ['long', 'artLam'], true)) {
                continue;
            }
            $units[] = $u;
        }

        return $units;
    }

    /** @return array{ch: string, kind: string, del: float} */
    private static function unit(string $ch, bool $first, bool $last): array
    {
        if (isset(self::GLOTTAL[$ch]) || ($ch === 'ا' && $first)) {
            return ['ch' => $ch, 'kind' => 'glottal', 'del' => $first ? 0.7 : 0.3];   // علي ≠ عالي ، بس Ismail = إسماعيل
        }
        if (isset(self::LONG_AR[$ch])) {
            return ['ch' => $ch, 'kind' => 'long', 'del' => 1.0];
        }
        if ($ch === 'ة') {
            return ['ch' => $ch, 'kind' => 'ta', 'del' => 1.0];
        }

        return ['ch' => $ch, 'kind' => 'cons', 'del' => $ch === 'ه' && $last ? 0.5 : 1.0];
    }

    /**
     * @param array{u: string, kind: string, del: float}  $l
     * @param array{ch: string, kind: string, del: float} $a
     */
    private static function same(array $l, array $a): bool
    {
        if ($l['kind'] === 'cons') {
            return str_contains(self::CONS[$l['u']], $a['ch']);
        }
        if ($l['kind'] === 'glottal') {
            return $a['kind'] === 'glottal';
        }
        if ($l['kind'] !== 'vowel') {
            return false;
        }
        $v = self::SHORT[$l['u']] ?? self::LONG[$l['u']];

        return match ($a['kind']) {
            'glottal', 'artAlif' => true,
            'long' => self::LONG_AR[$a['ch']] === $v,
            'ta' => $v === 'a' || $l['u'] === 'e',
            default => false,
        };
    }

    /**
     * @param list<array{u: string, kind: string, del: float}>  $latin
     * @param list<array{ch: string, kind: string, del: float}> $arabic
     */
    private static function align(array $latin, array $arabic): float
    {
        if (!$latin || !$arabic) {
            return INF;
        }
        $prev = [0.0];
        foreach ($arabic as $j => $a) {
            $prev[] = $prev[$j] + $a['del'];
        }
        foreach ($latin as $l) {
            $cur = [$prev[0] + $l['del']];
            foreach ($arabic as $j => $a) {
                $cur[] = min($prev[$j + 1] + $l['del'], $cur[$j] + $a['del'], $prev[$j] + (self::same($l, $a) ? 0.0 : 1.0));
            }
            $prev = $cur;
        }

        return floor($prev[count($arabic)] * 10 + 0.5) / 10;
    }
}
