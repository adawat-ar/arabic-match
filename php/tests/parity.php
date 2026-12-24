<?php

// كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
// وهنا نتأكد إن نسخة PHP تطلع نفس النتيجة بالضبط. التشغيل: php php/tests/parity.php

declare(strict_types=1);

use AdawatAr\ArabicMatch\ArabicMatch;
use AdawatAr\ArabicMatch\MatchResult;

spl_autoload_register(static function (string $class): void {
    require __DIR__ . '/../src/' . substr($class, strlen('AdawatAr\\ArabicMatch\\')) . '.php';
});

const FIELDS = ['value', 'index', 'score', 'via', 'text', 'match'];

function plain(mixed $v): mixed
{
    if ($v instanceof MatchResult) {
        $v = get_object_vars($v);
    }
    if (is_array($v) && !array_is_list($v)) {
        $v = array_intersect_key($v, array_flip(FIELDS));
        ksort($v);
    }
    if (is_array($v)) {
        return array_map(plain(...), $v);
    }
    if (is_int($v) || is_float($v)) {
        return $v === INF ? 'Infinity' : (string) round($v, 12);
    }

    return $v;
}

function call(string $fn, array $args): mixed
{
    $options = count($args) > 1 && is_array(end($args)) && !array_is_list(end($args)) || end($args) === [] && $fn !== 'findBest' && $fn !== 'search' || count($args) > 2
        ? array_pop($args) : [];
    if ($fn === 'similarity') {
        $options = ['normalizeOptions' => $options];
    }

    return ArabicMatch::$fn(...$args, ...$options);
}

$file = getenv('VECTORS') ?: __DIR__ . '/../../dart/test/vectors.json';
$vectors = json_decode((string) file_get_contents($file), true, 64, JSON_THROW_ON_ERROR);
$bad = 0;
foreach ($vectors as [$fn, $args, $want]) {
    try {
        $got = plain(call($fn, $args));
    } catch (Throwable $e) {
        $got = get_class($e) . ': ' . $e->getMessage() . ' @' . $e->getLine();
    }
    $want = plain($want);
    if ($got !== $want && $bad++ < 5) {
        echo $fn, json_encode([$args, 'want' => $want, 'got' => $got], JSON_UNESCAPED_UNICODE), "\n";
    }
}
echo count($vectors) - $bad, ' / ', count($vectors), "\n";
exit($bad || count($vectors) < 2000 ? 1 : 0);
