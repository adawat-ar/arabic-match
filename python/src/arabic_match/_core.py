"""تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.

نسخة بايثون من arabic-match، وتطلع نفس نتائج نسخة جافاسكربت (src/index.js).
"""

from __future__ import annotations

import html
import math
import re
import unicodedata
from dataclasses import dataclass
from functools import lru_cache
from typing import Any, Callable, FrozenSet, Iterable, List, Mapping, NamedTuple, Optional, Sequence, Tuple, Union

from ._translit import translit_distance

# التشكيل والعلامات القرآنية والألف الخنجرية
_DIACRITICS = re.compile("[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06dc\u06df-\u06e8\u06ea-\u06ed]")
_TATWEEL = "\u0640"
_ARABIC_DIGITS = "٠١٢٣٤٥٦٧٨٩"
_PERSIAN_DIGITS = "۰۱۲۳۴۵۶۷۸۹"
_TO_WESTERN = {ord(d): str(i) for digits in (_ARABIC_DIGITS, _PERSIAN_DIGITS) for i, d in enumerate(digits)}
_SPACES = re.compile("[\\s\ufeff]+")
_ALEF = str.maketrans(dict.fromkeys("\u0623\u0625\u0622\u0671", "\u0627"))
_HAMZA = str.maketrans({"ؤ": "و", "ئ": "ي"})
_PERSIAN = str.maketrans({"\u06a9": "ك", "\u06cc": "ي", "\u06cd": "ي", "\u06d0": "ي", "\u06af": "ك"})
_LIGHT = {**_ALEF, ord("ة"): "ه", ord("ى"): "ي"}

# كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة)
_KEEP_AL = frozenset(
    "المانيا البانيا الف الفين الاف الم الام البوم الماس الاسكا الو "
    "الان الكتروني الكترونيه الكترونيات الغاء الزامي الزاميه الله".split()
)


def _text(value: Any) -> str:
    return "" if value is None else str(value)


@lru_cache(maxsize=4096)
def _category(ch: str) -> str:
    return unicodedata.category(ch)[0]


def _strip_article(s: str, extra: Iterable[str]) -> str:
    """يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم."""
    if "ال" not in s:
        return s
    keep = _KEEP_AL | {w.translate(_LIGHT) for w in extra}
    out, i, n = [], 0, len(s)
    while i < n:
        if _category(s[i]) not in "LM":
            out.append(s[i])
            i += 1
            continue
        j = i
        while j < n and _category(s[j]) in "LM":
            j += 1
        word, i = s[i:j], j
        if word.startswith("ال"):
            bare = "".join(c for c in word if _category(c) != "M")
            if len(bare) >= 4 and bare.translate(_LIGHT) not in keep:
                word = word[2:]
        out.append(word)
    return "".join(out)


def normalize(
    text: Any,
    *,
    diacritics: bool = True,
    tatweel: bool = True,
    alef: bool = True,
    ta_marbuta: bool = True,
    alef_maqsura: bool = True,
    hamza: bool = True,
    persian: bool = True,
    digits: bool = True,
    punctuation: bool = True,
    lowercase: bool = True,
    spaces: bool = True,
    article: bool = False,
    keep_al: Iterable[str] = (),
) -> str:
    """يطبّع النص العربي عشان تصير الكتابات المختلفة لنفس الكلمة متساوية.

    >>> normalize("أحمَد") == normalize("احمد")
    True
    """
    s = _text(text)
    if diacritics:
        s = _DIACRITICS.sub("", s)
    if tatweel:
        s = s.replace(_TATWEEL, "")
    if article:
        s = _strip_article(s, keep_al)
    if alef:
        s = s.translate(_ALEF)
    if ta_marbuta:
        s = s.replace("ة", "ه")
    if alef_maqsura:
        s = s.replace("ى", "ي")
    if hamza:
        s = s.translate(_HAMZA)
    if persian:
        s = s.translate(_PERSIAN)
    if digits:
        s = s.translate(_TO_WESTERN)
    if lowercase:
        s = s.lower()
    if punctuation:
        s = "".join(c if _category(c) in "LMN" or c == "\ufeff" or c.isspace() else " " for c in s)
    if spaces:
        s = _SPACES.sub(" ", s).strip(" ")
    return s


def remove_diacritics(text: Any) -> str:
    """يشيل التشكيل فقط: مُحَمَّد ← محمد"""
    return _DIACRITICS.sub("", _text(text))


def remove_tatweel(text: Any) -> str:
    """يشيل التطويل فقط: مـــرحبا ← مرحبا"""
    return _text(text).replace(_TATWEEL, "")


def normalize_digits(text: Any) -> str:
    """يحوّل الأرقام العربية والفارسية للأرقام الغربية: ٢٠٢٦ ← 2026"""
    s = _text(text).translate(_TO_WESTERN)
    s = re.sub("([0-9])٫(?=[0-9])", r"\1.", s)
    return re.sub("([0-9])٬(?=[0-9])", r"\1,", s)


def to_arabic_digits(text: Any, *, persian: bool = False, separators: bool = False) -> str:
    """يحوّل الأرقام الغربية للأرقام العربية: 2026 ← ٢٠٢٦

    persian: الأرقام الفارسية (۲۰۲۶)
    separators: يحوّل الفاصلة العشرية ٣٫٥ وفاصل الآلاف ١٬٠٠٠ بين الأرقام
    """
    digits = _PERSIAN_DIGITS if persian else _ARABIC_DIGITS
    s = _text(text).translate({ord(str(i)): d for i, d in enumerate(digits)})
    if separators:
        s = re.sub(rf"([{digits}])\.(?=[{digits}])", r"\1٫", s)
        s = re.sub(rf"([{digits}]),(?=[{digits}])", r"\1٬", s)
    return s


def is_arabic(text: Any) -> bool:
    """هل النص يحتوي حروف عربية؟"""
    return re.search("[\u0600-\u06ff\u0750-\u077f\u08a0-\u08ff]", _text(text)) is not None


# ---------- الكيبورد الغلط ----------
# لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ← الحرف العربي في نفس المكان
_KB_EN_AR = {
    "q": "ض", "w": "ص", "e": "ث", "r": "ق", "t": "ف", "y": "غ", "u": "ع", "i": "ه", "o": "خ", "p": "ح", "[": "ج", "]": "د",
    "a": "ش", "s": "س", "d": "ي", "f": "ب", "g": "ل", "h": "ا", "j": "ت", "k": "ن", "l": "م", ";": "ك", "'": "ط",
    "z": "ئ", "x": "ء", "c": "ؤ", "v": "ر", "b": "لا", "n": "ى", "m": "ة", ",": "و", ".": "ز", "/": "ظ", "`": "ذ",
    "H": "أ", "Y": "إ", "N": "آ", "G": "لأ", "T": "لإ", "B": "لآ", "?": "؟", "K": "،", "P": "؛", "J": "ـ",
}  # fmt: skip
_KB_AR_EN: dict = {}
for _en, _ar in _KB_EN_AR.items():
    _KB_AR_EN.setdefault(_ar, _en.lower())


def _has_arabic(s: str) -> bool:
    return re.search("[\u0600-\u06ff]", s) is not None


def _has_latin(s: str) -> bool:
    return re.search("[A-Za-z]", s) is not None


def fix_keyboard(text: Any, *, to: str = "auto") -> str:
    """يصلّح النص اللي انكتب واللغة غلط في الكيبورد.

    to: "ar" أو "en" أو "auto" (يحدد لحاله)

    >>> fix_keyboard("hgvdhq")
    'الرياض'
    """
    if to not in ("auto", "ar", "en"):
        raise ValueError('to must be "auto", "ar" or "en"')
    s = _text(text)
    if to == "auto":
        to = "en" if _has_arabic(s) and not _has_latin(s) else "ar"
    if to == "ar":
        return "".join(_KB_EN_AR.get(ch) or _KB_EN_AR.get(ch.lower(), ch) for ch in s)
    out, i = [], 0
    while i < len(s):
        two = s[i : i + 2]
        if two in _KB_AR_EN:  # لا ، لأ ...
            out.append(_KB_AR_EN[two])
            i += 2
            continue
        out.append(_KB_AR_EN.get(s[i], s[i]))
        i += 1
    return "".join(out)


# ---------- الحروف اللي تتلخبط في الكتابة واللهجة ----------
# تبديل حرف بشبيهه يُحسب نص خطأ بدل خطأ كامل
_CONFUSABLE = frozenset(p for a, b in ("ضظ", "ذز", "ذد", "ثس", "ثت", "صس", "طت", "قغ", "حه") for p in ((a, b), (b, a)))


def are_confusable(a: str, b: str) -> bool:
    """هل الحرفين من الحروف اللي تتلخبط؟ مثل ض و ظ"""
    return (a, b) in _CONFUSABLE


def distance(a: str, b: str, *, confusable: bool = False, names: bool = False) -> float:
    """مسافة ليفنشتاين: عدد التعديلات (إضافة/حذف/تبديل حرف) بين نصين.

    confusable: الحرف الشبيه، ونسيان الهمزة "ء"، وتكرار الحرف (جددة) = نص خطأ، وتبديل مكان حرفين جنب بعض (الرايض) = خطأ واحد
    names: أي حرف زايد أو ناقص أو مختلف (غير الشبيه والهمزة) = 10، يعني اسم ثاني
    """
    return _edit_distance(str(a), str(b), names, names or confusable, math.inf)


def _edit_distance(a: str, b: str, names: bool, weighted: bool, limit: float) -> float:
    """limit: إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع inf"""
    hard = 10 if names else 1
    typing = weighted and not names  # أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها

    # تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
    def costs(s: str) -> List[float]:
        return [
            0.5 if (weighted and ch == "ء") or (typing and i > 0 and ch == s[i - 1]) else hard for i, ch in enumerate(s)
        ]

    wa, wb = costs(a), costs(b)
    before: List[float] = []
    prev: List[float] = [0]
    for w in wb:
        prev.append(prev[-1] + w)
    low: float = 0
    for i, x in enumerate(a):
        wx = wa[i]
        left = prev[0] + wx
        cur = [left]
        row_min = left
        for j, y in enumerate(b):
            if x == y:
                best = prev[j]
            else:
                best = prev[j] + (0.5 if weighted and (x, y) in _CONFUSABLE else hard)
                if typing and i and j and x == b[j - 1] and y == a[i - 1] and before[j - 1] + 1 < best:
                    best = before[j - 1] + 1
            up = prev[j + 1] + wx
            if up < best:
                best = up
            left += wb[j]
            if left < best:
                best = left
            left = best
            cur.append(best)
            if best < row_min:
                row_min = best
        if row_min > limit and low > limit:
            return math.inf
        low, before, prev = row_min, prev, cur
    return prev[-1]


def similarity(a: Any, b: Any, **normalize_options: Any) -> float:
    """نسبة التشابه بين نصين بعد التطبيع، من 0 إلى 1"""
    options = {"article": True, **normalize_options}
    x = normalize(a, **options).replace(" ", "")
    y = normalize(b, **options).replace(" ", "")
    length = max(len(x), len(y))
    return 1 - distance(x, y, confusable=True) / length if length else 1


def default_tolerance(length: int) -> int:
    """كم خطأ إملائي نسمح فيه حسب طول الكلمة"""
    return 0 if length <= 3 else 1 if length <= 6 else 2


Tolerance = Union[int, float, Callable[[int], float]]

_CORE = re.compile(r"(^| )ال(?=\S{2})")
_COMPOUND = re.compile("(عبد|ابو|ابي|ام)ال")


# الطول يُحسب بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
@lru_cache(maxsize=65536)
def _core_len(x: str) -> int:
    return len(_CORE.sub(r"\1", x))


# الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
@lru_cache(maxsize=65536)
def _compact(x: str) -> str:
    return _COMPOUND.sub(r"\1", x.replace(" ", ""))


def _limit(tol: Callable[[int], float], a: str, b: str, names: bool, loose: bool) -> float:
    la, lb = _core_len(a), _core_len(b)
    if names:  # حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
        return 0.5 if min(la, lb) <= 6 else 1
    # loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
    lim = max(tol(la), tol(lb)) if loose else min(tol(la), tol(lb))
    return 0.5 if lim == 0 and min(la, lb) >= 3 else lim  # الكلمات القصيرة تقبل حرف شبيه واحد بس


# حروف الكلمة، ومعها كل حرف يشبهها
@lru_cache(maxsize=65536)
def _letters(x: str) -> Tuple[FrozenSet[str], FrozenSet[str]]:
    own = frozenset(x)
    return own - {"ء"}, own | {b for a, b in _CONFUSABLE if a in own}


def _near(a: str, b: str, tol: Callable[[int], float], names: bool, loose: bool) -> float:
    lim = _limit(tol, a, b, names, loose)
    if abs(len(a) - len(b)) * 0.5 > lim:  # فرق الطول لحاله يتعدّى المسموح
        return math.inf
    # كل حرف ما له مثيل ولا شبيه في الكلمة الثانية يكلّف خطأ كامل، فنستبعد أغلب القائمة بدون حساب المسافة
    own_a, like_a = _letters(a)
    own_b, like_b = _letters(b)
    if len(own_a - like_b) > lim or len(own_b - like_a) > lim:
        return math.inf
    d = _edit_distance(a, b, names, True, lim)
    return 3 + d if d <= lim else math.inf


def _score_pair(
    n: str, tokens: Sequence[str], m: str, tol: Callable[[int], float], names: bool, loose: bool
) -> Tuple[float, bool]:
    """درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة.

    0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
    3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، inf ما فيه تطابق
    """
    if n == m:
        return 0, False
    nc, mc = _compact(n), _compact(m)
    if nc == mc:
        return 0, False
    # "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
    part = len(mc) < len(nc) * 0.6
    if not names and len(m) >= 4 and m in n:
        return 1, part
    # وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
    if names and len(m) >= 3 and f" {m} " in f" {n} ":
        return 1, part
    if len(m) >= 3 and m in tokens:
        return 1, part
    if len(n) >= 4 and f" {n} " in f" {m} ":
        return 2, False
    best, best_part = math.inf, False
    if len(nc) >= 3 and len(mc) >= 3:
        best = _near(nc, mc, tol, names, loose)
    if len(m) >= 3:
        for t in tokens:
            if t != n:
                d = _near(t, m, tol, names, False)
                if d < best:
                    best, best_part = d, part
    return best, best_part


# ترتيب النتائج: اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
_PART = 4.5


# تطبيع عناصر القائمة محفوظ، عشان البحث المتكرر في نفس القائمة يصير أسرع
@lru_cache(maxsize=65536)
def _keys_of(names: Tuple[str, ...], options: Tuple[Tuple[str, Any], ...]) -> Tuple[str, ...]:
    kwargs = dict(options)
    with_al = {"article": True, **kwargs}
    without = {**kwargs, "article": False}
    return tuple(dict.fromkeys([*(normalize(x, **with_al) for x in names), *(normalize(x, **without) for x in names)]))


# حروف قبل "ال": بالرياض، والرياض، للمدرسة
_PREFIX = re.compile(r"(^|\s)(?:[وفبك]ال|لل)(?=\S{3,})")
_PREFIX1 = re.compile(r"(^|\s)[وبلف](?=\S{3,})")


class _Variant(NamedTuple):
    text: str
    penalty: int
    via: Optional[str]
    tokens: Tuple[str, ...]


Candidate = Union[str, Tuple[str, Iterable[str]], Mapping[str, Any]]


@dataclass(frozen=True)
class Match:
    """نتيجة مطابقة: القيمة، والعنصر الأصلي، ومكانه، والدرجة (0 = تطابق كامل)، وكيف تطابق."""

    value: str
    item: Any
    index: int
    score: float
    via: Optional[str] = None

    @property
    def exact(self) -> bool:
        return self.score == 0


@dataclass(frozen=True)
class Part:
    """جزء من النص بعد التظليل."""

    text: str
    match: bool


def _names_of(candidate: Candidate) -> Tuple[str, List[str]]:
    if isinstance(candidate, str):
        return candidate, [candidate] if candidate else []
    if isinstance(candidate, Mapping):
        value, aliases = candidate["value"], candidate.get("aliases") or ()
    else:
        value, aliases = candidate
    if isinstance(aliases, str):
        aliases = (aliases,)
    return value, [str(x) for x in (value, *aliases) if x]


class _Matcher:
    """يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة."""

    def __init__(self, query, tolerance, keyboard, prefixes, names, conjunctions, normalize_options):
        options = {k: tuple(v) if k == "keep_al" else v for k, v in (normalize_options or {}).items()}
        self._cache_key = tuple(sorted(options.items()))
        self._with = {"article": True, **options}
        self._without = {**options, "article": False}
        self.query = _text(query)
        self.names = names
        self.tol = tolerance if callable(tolerance) else (lambda _len: tolerance)

        base = self.norm(self.query)
        variants = [(base, 0, None)]

        def add(text: str, penalty: int, via: Optional[str]) -> None:
            if len(text) >= 2 and all(v[0] != text for v in variants):
                variants.append((text, penalty, via))

        add(normalize(self.query, **self._without), 0, None)  # نقارن كمان مع "ال" (المانيا = ألمانيا)
        if prefixes or (prefixes is None and not names):
            add(_PREFIX.sub(r"\1", base), 1, "prefix")
            # و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
            if conjunctions:
                add(_PREFIX1.sub(r"\1", base), 1, "prefix")
        self.latin = _has_latin(self.query) and not _has_arabic(self.query)
        self.arabic = _has_arabic(self.query) and not _has_latin(self.query)
        if keyboard and (self.latin or self.arabic):
            add(self.norm(fix_keyboard(self.query, to="ar" if self.latin else "en")), 1, "keyboard")
        self.variants = [_Variant(*v, tuple(t for t in v[0].split(" ") if len(t) >= 3)) for v in variants]
        self.base = base
        self.length = len(variants[1][0] if len(variants) > 1 and not variants[1][2] else base)

    def norm(self, text: Any) -> str:
        return normalize(text, **self._with)

    def score(
        self, names: Sequence[str], searching: bool = False
    ) -> Tuple[float, float, Optional[str], Tuple[str, ...]]:
        """الدرجة، و rank اللي نرتّب عليه، وكيف تطابق، ونصوص العنصر بعد التطبيع"""
        keys = _keys_of(tuple(names), self._cache_key)
        best, best_rank, via = math.inf, math.inf, None
        for key in keys:
            for v in self.variants:
                d, part = _score_pair(v.text, v.tokens, key, self.tol, self.names, searching)
                if searching and d == math.inf and v.text and key.startswith(v.text):
                    d = 2  # بداية الكلمة تكفي في البحث
                d += v.penalty
                rank = d + (_PART if part else 0)
                if rank < best_rank:
                    best, best_rank, via = d, rank, v.via
        if self.names:
            d = self._translit(names)
            if d < best_rank:
                best, best_rank, via = d, d, "transliteration"
        return best, best_rank, via, keys

    def _translit(self, names: Sequence[str]) -> float:
        """اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد"""
        best = math.inf
        for name in names:
            if self.latin and _has_arabic(name) and not _has_latin(name):
                d = translit_distance(self.query, name)
            elif self.arabic and _has_latin(name) and not _has_arabic(name):
                d = translit_distance(name, self.query)
            else:
                continue
            if d <= 0.6:
                best = min(best, 3 + d)
        return best


def find_best(
    query: Any,
    candidates: Iterable[Candidate],
    *,
    names: bool = False,
    tolerance: Tolerance = default_tolerance,
    ignore_alone: Iterable[str] = (),
    allow_ties: bool = False,
    keyboard: bool = True,
    prefixes: Optional[bool] = None,
    conjunctions: bool = False,
    normalize_options: Optional[Mapping[str, Any]] = None,
) -> Optional[Match]:
    """يدوّر على أقرب عنصر للإجابة من قائمة، ويرجّع Match أو None.

    candidates: نصوص، أو (القيمة، [أسماء بديلة])، أو {"value": ..., "aliases": [...]}
    """
    m = _Matcher(query, tolerance, keyboard, prefixes, names, conjunctions, normalize_options)
    if len(m.base) < 2:
        return None
    generic = m.base in {m.norm(x) for x in ignore_alone}
    found: List[Tuple[float, Match]] = []
    for index, item in enumerate(candidates):
        value, all_names = _names_of(item)
        score, rank, via, _ = m.score(all_names)
        if score < math.inf:
            found.append((rank, Match(value, item, index, score, via)))
    if not found:
        return None
    best = min(found, key=lambda f: f[0])[1]
    if best.score > 0:
        if generic or (not allow_ties and any(f is not best and f.score == best.score for _, f in found)):
            return None
    return best


def is_match(a: Any, b: str, **options: Any) -> bool:
    """هل النصين نفس الشي مع التسامح في الإملاء؟ نفس خيارات find_best.

    >>> is_match("مدرسه", "مدرسة")
    True
    """
    return find_best(a, [b], **options) is not None


def search(
    query: Any,
    candidates: Iterable[Candidate],
    *,
    limit: Optional[int] = None,
    names: bool = False,
    tolerance: Tolerance = default_tolerance,
    keyboard: bool = True,
    prefixes: Optional[bool] = None,
    conjunctions: bool = False,
    normalize_options: Optional[Mapping[str, Any]] = None,
) -> List[Match]:
    """يصفّي قائمة حسب نص البحث ويرتّبها من الأقرب للأبعد."""
    m = _Matcher(query, tolerance, keyboard, prefixes, names, conjunctions, normalize_options)
    if not m.base:
        return []
    found = []
    for index, item in enumerate(candidates):
        value, all_names = _names_of(item)
        score, rank, via, keys = m.score(all_names, searching=True)
        if score < math.inf:
            gap = min(abs(len(k) - m.length) for k in keys)  # عند التساوي: الأقرب في الطول
            found.append((rank, gap, index, Match(value, item, index, score, via)))
    found.sort(key=lambda f: f[:3])
    out = [f[3] for f in found]
    return out if limit is None else out[: max(limit, 0)]


# ---------- التظليل ----------
# تطبيع حرف واحد (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
@lru_cache(maxsize=4096)
def _char_key(ch: str) -> str:
    return normalize(ch, punctuation=False, spaces=False)


def _is_word_char(ch: str) -> bool:
    return _category(ch) in "LMN"


def highlight(text: Any, query: Any, *, fuzzy: bool = True, **options: Any) -> List[Part]:
    """يلقى الكلمة داخل نص (حتى لو مشكّل أو فيه أخطاء) ويرجّع النص مقسّم لأجزاء.

    النص الأصلي يبقى كما هو بتشكيله، بس ينقسم. الخيارات الباقية نفس find_best.
    """
    src = _text(text)
    if not src:
        return []
    q = _SPACES.sub(" ", "".join(map(_char_key, _text(query)))).strip(" ")
    if not q:
        return [Part(src, False)]

    # النص بعد التطبيع، ومع كل حرف مكانه في الأصل
    norm, where = [], []
    for i, ch in enumerate(src):
        for c in _char_key(ch):
            norm.append(c)
            where.append(i)
    flat = "".join(norm)

    spans: List[List[int]] = []
    # 1) تطابق مباشر بعد التطبيع
    at = flat.find(q)
    while at != -1:
        spans.append([where[at], where[at + len(q) - 1] + 1])
        at = flat.find(q, at + 1)
    exact = [tuple(sp) for sp in spans]
    # 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
    if fuzzy:
        words, i = [], 0
        while i < len(src):
            j = i
            while j < len(src) and _is_word_char(src[j]):
                j += 1
            if j > i:
                words.append((i, j))
            i = max(j, i + 1)
        k = len(q.split(" "))
        options = {**options, "keyboard": False}
        for w in range(len(words) - k + 1):
            a, b = words[w][0], words[w + k - 1][1]
            if any(x < b and y > a for x, y in exact):
                continue  # فيها تطابق مباشر: نكتفي فيه
            if find_best(src[a:b], [_text(query)], **options):
                spans.append([a, b])
    if not spans:
        return [Part(src, False)]

    # نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
    for sp in spans:
        while sp[1] < len(src) and _char_key(src[sp[1]]) == "" and _is_word_char(src[sp[1]]):
            sp[1] += 1
    spans.sort(key=lambda sp: sp[0])
    merged: List[List[int]] = []
    for sp in spans:
        if merged and sp[0] <= merged[-1][1]:
            merged[-1][1] = max(merged[-1][1], sp[1])
        else:
            merged.append(list(sp))
    out, pos = [], 0
    for a, b in merged:
        if a > pos:
            out.append(Part(src[pos:a], False))
        out.append(Part(src[a:b], True))
        pos = b
    if pos < len(src):
        out.append(Part(src[pos:], False))
    return out


def highlight_html(text: Any, query: Any, *, tag: str = "mark", **options: Any) -> str:
    """نفس highlight بس يرجّع HTML جاهز، والكلمة داخل <mark>. النص ينحمى من الأكواد (escape)."""

    def esc(s: str) -> str:
        return html.escape(s, quote=True).replace("&#x27;", "&#39;")

    return "".join(
        f"<{tag}>{esc(p.text)}</{tag}>" if p.match else esc(p.text) for p in highlight(text, query, **options)
    )
