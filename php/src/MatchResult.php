<?php

declare(strict_types=1);

namespace AdawatAr\ArabicMatch;

/** نتيجة مطابقة */
final class MatchResult
{
    /** تطابق كامل بعد التطبيع؟ */
    public readonly bool $exact;

    /**
     * @param string          $value القيمة
     * @param mixed           $item  العنصر الأصلي مثل ما انعطى
     * @param int             $index ترتيبه في القائمة (من 0)
     * @param int|string|null $key   مفتاحه في المصفوفة، مثل رقم المنتج
     * @param float           $score الدرجة: 0 تطابق كامل، والأقل أفضل
     * @param string|null     $via   كيف تطابق: keyboard أو prefix أو transliteration أو null
     */
    public function __construct(
        public readonly string $value,
        public readonly mixed $item,
        public readonly int $index,
        public readonly int|string|null $key,
        public readonly float $score,
        public readonly ?string $via = null,
    ) {
        $this->exact = $score === 0.0;
    }
}
