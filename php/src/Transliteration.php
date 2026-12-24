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
    private const DIGRAPH = ['kh' => 1, 'gh' => 1, 'sh' => 1, 'th' => 1, 'dh' => 1];
    private const SUN = 'تثدذرزسشصضطظلن';
    private const GLOTTAL = ['ع' => 1, 'ء' => 1, 'أ' => 1, 'إ' => 1, 'آ' => 1, 'ئ' => 1, 'ؤ' => 1];
    private const LONG_AR = ['ا' => 'a', 'ى' => 'a', 'و' => 'u', 'ي' => 'i'];

    public static function distance(string $latin, string $arabic): float
    {
        $a = self::arabicUnits($arabic);

        $best = INF;
        foreach ([false, true] as $split) {
            foreach ([false, true] as $apart) {
                $best = min($best, self::align(self::latinUnits($latin, $split, $apart), $a));
            }
        }

        return $best;
    }

    /**
     * كل وحدة: u الحرف، kind نوعه، del تكلفة حذفه (ما يقابله شي بالعربي)
     * $split: نقرأ "ai" حرفين (Ismail) ، $apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
     *
     * @return list<array{u: string, kind: string, del: float, strongU: bool, weakE: bool}>
     */
    private static function latinUnits(string $s, bool $split, bool $apart): array
    {
        $s = str_replace('’', "'", mb_strtolower($s, 'UTF-8'));
        $out = [];
        foreach (preg_split("/[^a-z0-9']+/", $s, -1, PREG_SPLIT_NO_EMPTY) ?: [] as $word) {
            foreach (self::latinWord((string) preg_replace('/yy+/', 'y', $word), $split, $apart) as $x) {   // Sayyid ← Sayid
                if (!($out && $out[count($out) - 1]['u'] === $x['u'] && isset(self::CONS[$x['u']]))) {   // Abdur Rahman ← Abdurahman
                    $out[] = $x;
                }
            }
        }

        return $out;
    }

    /** @return list<array{u: string, kind: string, del: float, strongU: bool, weakE: bool}> */
    private static function latinWord(string $s, bool $split, bool $apart): array
    {
        $out = [];
        for ($i = 0, $n = strlen($s); $i < $n;) {
            $two = substr($s, $i, 2);
            $known = strlen($two) === 2 && (isset(self::LONG[$two]) || isset(self::CONS[$two]));
            $u = $known && !($apart && isset(self::DIGRAPH[$two])) ? $two : $s[$i];
            $i += strlen($u);
            if ($split && isset(self::DIPHTHONG[$u])) {   // Ismail: "ai" ممكن تكون حرفين (ا ، ي)
                // حرف من "ai" ما يقابله شي: Hussein ≠ حسن
                $out[] = ['u' => $u[0], 'kind' => 'vowel', 'del' => 0.5, 'strongU' => false, 'weakE' => false];
                $out[] = ['u' => $u[1] === 'y' ? 'i' : $u[1], 'kind' => 'vowel', 'del' => 0.5, 'strongU' => false, 'weakE' => false];
                continue;
            }
            if ($out && isset(self::CONS[$u]) && $out[count($out) - 1]['u'] === $u) {
                continue;   // mm ← m
            }
            [$kind, $del] = match (true) {
                $u === "'" => ['glottal', 0.0],
                isset(self::CONS[$u]) => ['cons', 1.0],
                isset(self::LONG[$u]) => ['vowel', 1.0],
                isset(self::SHORT[$u]) => ['vowel', 0.0],
                default => ['other', 1.0],
            };
            $out[] = ['u' => $u, 'kind' => $kind, 'del' => $del, 'strongU' => false, 'weakE' => false];
        }

        return self::markWritten($out);
    }

    /**
     * حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
     * - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
     * - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
     * - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
     * - "i" قبل "a" في آخرها: Nadia ≠ ندى
     *
     * @param list<array{u: string, kind: string, del: float, strongU: bool, weakE: bool}> $units
     *
     * @return list<array{u: string, kind: string, del: float, strongU: bool, weakE: bool}>
     */
    private static function markWritten(array $units): array
    {
        $end = count($units) - 1;
        $vowels = array_keys(array_filter($units, static fn (array $x): bool => $x['kind'] === 'vowel'));
        $count = count($vowels);
        $earlier = $count > 1 ? $units[$vowels[$count - 2]]['u'] : '';
        $sound = static fn (string $u): string => self::SHORT[$u] ?? self::LONG[$u] ?? '';
        foreach ($units as $i => $x) {
            $u = $x['u'];
            $before = $i > 0 ? $units[$i - 1]['u'] : '';
            // حرف العلة الأخير في الكلمة وبعده حرف واحد
            $closing = $count > 0 && $i === $vowels[$count - 1] && $i === $end - 1;
            if ($x['kind'] === 'vowel' && $x['del'] === 0.0) {
                $written = $i === 0
                    || ($i === $end && $u !== 'e' && !($before === 'h' && $u === 'a'))   // Taha = طه
                    || ($sound($u) === 'u' && $closing && $earlier !== '' && $sound($earlier) !== 'u')
                    || ($u === 'a' && $i > 1 && $i < $end && $before === 'y' && ($vowels[0] === $i || $vowels[0] === $i - 2))   // Zyad ، Ziyad
                    || ($u === 'a' && $i > 1 && $i < $end && $before === 'i' && $vowels[0] === $i - 1)   // Ziad
                    || ($u === 'i' && $i === $end - 1 && $units[$end]['u'] === 'a');
                if ($written) {
                    $units[$i]['del'] = 0.7;
                }
            }
            if ($u === 'h' && $i === $end) {
                $units[$i]['del'] = 0.5;   // Fatimah
            }
            if ($u === 'w' && $i < $end && $sound($units[$i + 1]['u']) === 'u') {
                $units[$i]['del'] = 0.3;   // Dawood = داود
            }
            $units[$i]['strongU'] = $sound($u) === 'u' && $closing && $i > 1;   // Masoud ≠ مسعد
            $units[$i]['weakE'] = $u === 'e' && $closing && $earlier === 'a' && $before !== 'a';   // كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
        }

        return $units;
    }

    /** @return list<array{ch: string, kind: string, del: float, servant: bool}> */
    private static function arabicUnits(string $s): array
    {
        $s = (string) preg_replace('/[\x{0610}-\x{061A}\x{064B}-\x{065F}\x{0670}\x{06D6}-\x{06ED}\x{0640}]/u', '', $s);
        $words = preg_split('/[^\x{0621}-\x{064A}]+/u', $s, -1, PREG_SPLIT_NO_EMPTY) ?: [];
        $out = [];
        $previous = '';
        foreach ($words as $word) {
            $chars = mb_str_split($word, 1, 'UTF-8');
            $start = 0;
            $servant = false;   // أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
            // "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
            if (preg_match('/^(عبد|ابو|أبو|ابي|أبي|ام|أم)?ال.{2,}$/u', $word, $m)) {
                $start = mb_strlen($m[1] ?? '', 'UTF-8');
                $servant = (($m[1] ?? '') ?: $previous) === 'عبد';
                for ($i = 0; $i < $start; $i++) {
                    $out[] = self::unit($chars[$i], $out === [], false);
                }
                $out[] = ['ch' => 'ا', 'kind' => 'artAlif', 'del' => 0.0, 'servant' => $servant];   // Abdurrahman ، Abd Rahman
                $out[] = ['ch' => 'ل', 'kind' => 'artLam', 'del' => 0.0, 'servant' => $servant];
                $start += 2;
            }
            for ($i = $start, $n = count($chars); $i < $n; $i++) {
                $out[] = ['servant' => $servant] + self::unit($chars[$i], $i === $start, $i === $n - 1, $start > 0);
            }
            // حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
            $second = $chars[$start + 1] ?? '';
            if (in_array($chars[$start], ['ع', 'ء', 'أ', 'إ', 'آ'], true) && in_array($second, ['ا', 'و', 'ي'], true) && !($second === 'ا' && $chars[$n - 1] === 'ي')) {
                $out[count($out) - ($n - $start)]['del'] = 0.3;
            }
            $previous = $word;
        }
        // الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
        $units = [];
        foreach ($out as $i => $u) {
            if ($i > 0 && $out[$i - 1]['ch'] === $u['ch'] && $out[$i - 1]['kind'] !== 'artLam' && !in_array($u['kind'], ['long', 'artLam'], true)) {
                continue;
            }
            $units[] = $u;
        }
        // لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
        foreach ($units as $i => $u) {
            if ($u['kind'] === 'artLam') {
                $units[$i]['del'] = $u['servant'] || (isset($units[$i + 1]) && str_contains(self::SUN, $units[$i + 1]['ch'])) ? 0.0 : 1.0;
            }
        }

        return $units;
    }

    /** @return array{ch: string, kind: string, del: float, servant: bool} */
    private static function unit(string $ch, bool $first, bool $last, bool $afterAl = false): array
    {
        if (isset(self::GLOTTAL[$ch]) || ($ch === 'ا' && $first && !$afterAl)) {
            return ['ch' => $ch, 'kind' => 'glottal', 'del' => $first ? 0.7 : 0.3, 'servant' => false];   // علي ≠ عالي ، بس Ismail = إسماعيل
        }
        if (isset(self::LONG_AR[$ch])) {
            return ['ch' => $ch, 'kind' => 'long', 'del' => 1.0, 'servant' => false];
        }
        if ($ch === 'ة') {
            return ['ch' => $ch, 'kind' => 'ta', 'del' => 1.0, 'servant' => false];
        }

        return ['ch' => $ch, 'kind' => 'cons', 'del' => $ch === 'ه' && $last ? 0.5 : 1.0, 'servant' => false];
    }

    /**
     * @param array{u: string, kind: string, del: float, strongU: bool, weakE: bool} $l
     * @param array{ch: string, kind: string, del: float, servant: bool}                            $a
     */
    private static function sub(array $l, array $a): float
    {
        if ($l['kind'] === 'cons') {
            return str_contains(self::CONS[$l['u']], $a['ch']) ? 0.0 : 1.0;
        }
        if ($l['kind'] === 'glottal') {
            return $a['kind'] === 'glottal' ? 0.0 : 1.0;
        }
        if ($l['kind'] !== 'vowel') {
            return 1.0;
        }
        $v = self::SHORT[$l['u']] ?? self::LONG[$l['u']];

        return match ($a['kind']) {
            'glottal' => $l['strongU'] && $a['ch'] !== 'ؤ' ? 0.7 : 0.0,
            'artAlif' => 0.0,
            'long' => $a['ch'] === 'ي' && $l['weakE'] && !$a['servant'] ? 0.7 : (self::LONG_AR[$a['ch']] === $v ? 0.0 : 1.0),
            'ta' => $v === 'a' || $l['u'] === 'e' ? 0.0 : 1.0,
            // الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
            default => $a['ch'] === 'ه' && $a['del'] === 0.5 && ($v === 'a' || $l['u'] === 'e') ? 0.0 : 1.0,
        };
    }

    /**
     * @param list<array{u: string, kind: string, del: float, strongU: bool, weakE: bool}> $latin
     * @param list<array{ch: string, kind: string, del: float, servant: bool}>                            $arabic
     */
    private static function align(array $latin, array $arabic): float
    {
        if (!$latin || !$arabic) {
            return INF;
        }
        $prev = [0.0];
        foreach ($arabic as $j => $a) {
            // "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
            $prev[] = min($prev[$j] + $a['del'], $a['kind'] === 'artLam' ? $prev[$j - 1] : INF);
        }
        foreach ($latin as $l) {
            $cur = [$prev[0] + $l['del']];
            foreach ($arabic as $j => $a) {
                $cur[] = min(
                    $prev[$j + 1] + $l['del'],
                    $cur[$j] + $a['del'],
                    $prev[$j] + self::sub($l, $a),
                    $a['kind'] === 'artLam' ? $cur[$j - 1] : INF,
                );
            }
            $prev = $cur;
        }

        return floor($prev[count($arabic)] * 10 + 0.5) / 10;
    }
}
