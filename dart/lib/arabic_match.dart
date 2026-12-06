/// تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.
///
/// Arabic text normalization and fuzzy matching — the Dart version of the
/// `arabic-match` npm package, with identical results.
library;

export 'src/core.dart'
    show
        normalize,
        removeDiacritics,
        removeTatweel,
        normalizeDigits,
        toArabicDigits,
        toWesternDigits,
        isArabic,
        fixKeyboard,
        areConfusable,
        distance,
        similarity,
        defaultTolerance,
        Tolerance,
        Candidate,
        Match,
        findBest,
        findBestIn,
        isMatch,
        search,
        searchIn;
export 'src/highlight.dart' show Part, highlight, highlightHTML;
export 'src/translit.dart' show translitDistance, isSameName;
