"""arabic-match: Arabic text normalization and fuzzy matching.

https://github.com/adawat-ar/arabic-match
"""

from ._core import (
    Match,
    Part,
    are_confusable,
    default_tolerance,
    distance,
    find_best,
    fix_keyboard,
    highlight,
    highlight_html,
    is_arabic,
    is_match,
    normalize,
    normalize_digits,
    remove_diacritics,
    remove_tatweel,
    search,
    similarity,
    to_arabic_digits,
)
from ._translit import is_same_name, translit_distance

__version__ = "0.7.0"

__all__ = [
    "Match",
    "Part",
    "are_confusable",
    "default_tolerance",
    "distance",
    "find_best",
    "fix_keyboard",
    "highlight",
    "highlight_html",
    "is_arabic",
    "is_match",
    "is_same_name",
    "normalize",
    "normalize_digits",
    "remove_diacritics",
    "remove_tatweel",
    "search",
    "similarity",
    "to_arabic_digits",
    "translit_distance",
]
