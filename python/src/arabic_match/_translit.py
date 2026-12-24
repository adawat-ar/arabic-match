"""مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed

الفكرة: نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
"""

from __future__ import annotations

import math
import re
from functools import lru_cache
from typing import Any, List, NamedTuple, Optional, Tuple

_DIAC = re.compile("[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")
_NOT_ARABIC = re.compile("[^\u0621-\u064a]+")

# الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
_CONS = {
    "b": "ب", "p": "ب", "t": "تطة", "th": "ثذظت", "j": "ج", "dj": "ج", "g": "جقغك", "h": "حهة", "kh": "خ", "d": "دض", "dh": "ذضظ",
    "r": "ر", "z": "زذظ", "s": "سصث", "sh": "ش", "ch": "ش", "gh": "غ", "f": "ف", "v": "ف", "ph": "ف", "q": "قك", "k": "كق", "c": "كقس",
    "l": "ل", "m": "م", "n": "ن", "w": "و", "y": "ي",
    "2": "ء", "3": "ع", "5": "خ", "6": "ط", "7": "ح", "8": "ق", "9": "ص",
}  # fmt: skip
_VOWEL_OF = {
    "a": "a", "aa": "a", "e": "i", "i": "i", "ee": "i", "ii": "i", "ei": "i", "ai": "i", "ay": "i", "ie": "i", "ey": "i",
    "o": "u", "u": "u", "oo": "u", "ou": "u", "uu": "u", "oe": "u",
}  # fmt: skip
_LONG = frozenset(v for v in _VOWEL_OF if len(v) == 2)
_UNITS = _LONG | {"kh", "gh", "sh", "ch", "th", "dh", "dj", "ph"}
_DIPHTHONG = frozenset(("ai", "ei", "ay", "ey", "ie", "oe"))
_COMPOUND = re.compile("(عبد|ابو|أبو|ابي|أبي|ام|أم)?ال.{2,}")


class _Latin(NamedTuple):
    u: str
    kind: str
    from_long: bool = False


class _Arabic(NamedTuple):
    ch: str
    kind: str
    vowel: Optional[str] = None
    first: bool = False
    soft: bool = False


def _latin_units(s: str, split: bool) -> List[_Latin]:
    s = re.sub("[^a-z0-9'’]", "", s.lower())
    out: List[_Latin] = []
    i = 0
    while i < len(s):
        two = s[i : i + 2]
        u = two if two in _UNITS else s[i]
        i += len(u)
        if split and u in _DIPHTHONG:  # Ismail: "ai" ممكن تكون حرفين (ا ، ي)
            out.append(_Latin(u[0], "short", True))
            out.append(_Latin("i" if u[1] == "y" else u[1], "short", True))
            continue
        if u == "’":
            u = "'"
        if out and out[-1].u == u and u in _CONS:
            continue  # mm ← m
        if u == "'":
            kind = "glottal"
        elif u in _CONS:
            kind = "cons"
        elif u in _LONG:
            kind = "long"
        elif u in _VOWEL_OF:
            kind = "short"
        else:
            kind = "other"
        out.append(_Latin(u, kind))
    return out


def _unit(ch: str, first: bool, last: bool = False) -> _Arabic:
    if ch in "عءأإآئؤ" or (ch == "ا" and first):
        return _Arabic(ch, "glottal", first=first)
    if ch in "اى":
        return _Arabic(ch, "long", "a")
    if ch == "و":
        return _Arabic(ch, "long", "u")
    if ch == "ي":
        return _Arabic(ch, "long", "i")
    if ch == "ة":
        return _Arabic(ch, "ta")
    return _Arabic(ch, "cons", soft=ch == "ه" and last)


def _arabic_units(s: str) -> List[_Arabic]:
    out: List[_Arabic] = []
    for word in _NOT_ARABIC.sub(" ", _DIAC.sub("", s)).split():
        # "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
        m = _COMPOUND.fullmatch(word)
        start = 0
        if m:
            head = m.group(1) or ""
            for ch in head:
                out.append(_unit(ch, not out))
            out += [_Arabic("ا", "artAlif"), _Arabic("ل", "artLam")]
            start = len(head) + 2
        for i in range(start, len(word)):
            out.append(_unit(word[i], i == 0, i == len(word) - 1))
    # الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
    return [
        u
        for i, u in enumerate(out)
        if not (i and out[i - 1].ch == u.ch and u.kind not in ("long", "artLam") and out[i - 1].kind != "artLam")
    ]


# تكلفة حذف وحدة لاتينية (ما يقابلها شي بالعربي)
def _del_latin(x: _Latin) -> float:
    if x.from_long:
        return 0.5  # حرف من "ai" ما يقابله شي: Hussein ≠ حسن
    if x.kind in ("short", "glottal"):
        return 0
    return 0.5 if x.u == "h" else 1  # Fatimah ، Allah


# تكلفة حذف وحدة عربية (ما يقابلها شي باللاتيني)
def _del_arabic(x: _Arabic) -> float:
    if x.kind in ("artAlif", "artLam"):
        return 0  # Abdurrahman ، Abd Rahman
    if x.kind == "glottal":
        return 0.7 if x.first else 0.3  # علي ≠ عالي ، بس Ismail = إسماعيل
    return 0.5 if x.soft else 1


def _sub(x: _Latin, a: _Arabic) -> int:
    if x.kind == "cons":
        return 0 if a.ch in _CONS[x.u] else 1
    if x.kind == "glottal":
        return 0 if a.kind == "glottal" else 1
    if x.kind in ("short", "long"):
        v = _VOWEL_OF[x.u]
        if a.kind in ("glottal", "artAlif"):
            return 0
        if a.kind == "long":
            return 0 if a.vowel == v else 1
        if a.kind == "ta":
            return 0 if v == "a" or x.u == "e" else 1
    return 1


def _align(latin: List[_Latin], arabic: List[_Arabic]) -> float:
    if not latin or not arabic:
        return math.inf
    del_a = [_del_arabic(a) for a in arabic]
    prev: List[float] = [0]
    for w in del_a:
        prev.append(prev[-1] + w)
    for x in latin:
        dx = _del_latin(x)
        cur = [prev[0] + dx]
        for j, a in enumerate(arabic):
            cur.append(min(prev[j + 1] + dx, cur[j] + del_a[j], prev[j] + _sub(x, a)))
        prev = cur
    return math.floor(prev[-1] * 10 + 0.5) / 10


@lru_cache(maxsize=8192)
def _latin_both(s: str) -> Tuple[List[_Latin], List[_Latin]]:
    return _latin_units(s, False), _latin_units(s, True)


def translit_distance(latin: Any, arabic: Any) -> float:
    """كم يبعد اسم مكتوب بحروف لاتينية عن اسم مكتوب بالعربي (0 = نفس الاسم)"""
    a = _arabic_units(str(arabic))
    whole, split = _latin_both(str(latin))
    return min(_align(whole, a), _align(split, a))


def is_same_name(latin: Any, arabic: Any, *, threshold: float = 0.6) -> bool:
    """هل الاسم اللاتيني هو نفس الاسم العربي؟

    >>> is_same_name("Mohammed", "محمد")
    True
    """
    return translit_distance(latin, arabic) <= threshold
