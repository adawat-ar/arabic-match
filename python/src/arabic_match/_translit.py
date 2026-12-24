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
_DIGRAPH = frozenset(("kh", "gh", "sh", "th", "dh"))
_SUN = "تثدذرزسشصضطظلن"
_COMPOUND = re.compile("(عبد|ابو|أبو|ابي|أبي|ام|أم)?ال.{2,}")


class _Latin(NamedTuple):
    u: str
    kind: str
    from_long: bool = False
    written: bool = False  # حرف علة قصير لازم ينكتب بالعربي
    strong_u: bool = False
    weak_e: bool = False
    weak_w: bool = False
    last_h: bool = False


class _Arabic(NamedTuple):
    ch: str
    kind: str
    vowel: Optional[str] = None
    first: bool = False
    soft: bool = False
    covered: bool = False
    servant: bool = False


def _latin_units(s: str, split: bool, apart: bool) -> List[_Latin]:
    """split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)"""
    out: List[_Latin] = []
    for word in re.split("[^a-z0-9'’]+", s.lower()):
        for x in _latin_word(re.sub("yy+", "y", word), split, apart):  # Sayyid ← Sayid
            if not (out and out[-1].u == x.u and x.u in _CONS):  # Abdur Rahman ← Abdurahman
                out.append(x)
    return out


def _latin_word(s: str, split: bool, apart: bool) -> List[_Latin]:
    out: List[_Latin] = []
    i = 0
    while i < len(s):
        two = s[i : i + 2]
        u = two if two in _UNITS and not (apart and two in _DIGRAPH) else s[i]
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
    return _mark_written(out)


def _mark_written(units: List[_Latin]) -> List[_Latin]:
    """حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:

    - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
    - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
    - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
    - "i" قبل "a" في آخرها: Nadia ≠ ندى
    """
    end = len(units) - 1
    vowels = [i for i, x in enumerate(units) if x.kind in ("short", "long")]
    out = []
    for i, x in enumerate(units):
        v = _VOWEL_OF.get(x.u)
        before = units[i - 1].u if i else ""
        # حرف العلة الأخير في الكلمة، وبعده حرف واحد، وقبله حرف علة
        closing = bool(vowels) and i == vowels[-1] and i == end - 1
        earlier = units[vowels[-2]].u if len(vowels) > 1 else ""
        written = False
        if x.kind == "short" and not x.from_long:
            written = (
                i == 0
                or (i == end and x.u != "e" and not (before == "h" and x.u == "a"))  # Taha = طه
                or (v == "u" and closing and earlier != "" and _VOWEL_OF[earlier] != "u")
                or (x.u == "a" and 1 < i < end and before == "y" and vowels[0] in (i, i - 2))  # Zyad ، Ziyad
                or (x.u == "a" and 1 < i < end and before == "i" and vowels[0] == i - 1)  # Ziad
                or (x.u == "i" and i == end - 1 and units[end].u == "a")
            )
        out.append(
            x._replace(
                written=written,
                strong_u=v == "u" and closing and i > 1,  # Masoud ≠ مسعد
                # كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت في "a": Ismael = إسماعيل
                weak_e=x.u == "e" and closing and earlier == "a" and before != "a",
                weak_w=x.u == "w" and i < end and _VOWEL_OF.get(units[i + 1].u) == "u",  # Dawood = داود
                last_h=x.u == "h" and i == end,  # Fatimah
            )
        )
    return out


def _unit(ch: str, first: bool, last: bool = False, after_al: bool = False) -> _Arabic:
    if ch in "عءأإآئؤ" or (ch == "ا" and first and not after_al):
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
    previous = ""
    for word in _NOT_ARABIC.sub(" ", _DIAC.sub("", s)).split():
        # "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
        m = _COMPOUND.fullmatch(word)
        start = 0
        # أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
        servant = False
        if m:
            head = m.group(1) or ""
            servant = (head or previous) == "عبد"
            for ch in head:
                out.append(_unit(ch, not out))
            out += [_Arabic("ا", "artAlif"), _Arabic("ل", "artLam", servant=servant)]
            start = len(head) + 2
        for i in range(start, len(word)):
            out.append(_unit(word[i], i == start, i == len(word) - 1, start > 0)._replace(servant=servant))
        # حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
        second = word[start + 1 : start + 2]
        if word[start] in "عءأإآ" and second and second in "اوي" and not (second == "ا" and word[-1] == "ي"):
            first = len(out) - (len(word) - start)
            out[first] = out[first]._replace(covered=True)
        previous = word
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
    if x.written:
        return 0.7
    if x.kind in ("short", "glottal"):
        return 0
    if x.last_h:
        return 0.5
    return 0.3 if x.weak_w else 1


# تكلفة حذف وحدة عربية (ما يقابلها شي باللاتيني)
def _del_arabic(x: _Arabic, following: str) -> float:
    if x.kind == "artAlif":
        return 0
    if x.kind == "artLam":
        # لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
        return 0 if x.servant or (following and following in _SUN) else 1
    if x.covered:
        return 0.3
    if x.kind == "glottal":
        return 0.7 if x.first else 0.3  # علي ≠ عالي ، بس Ismail = إسماعيل
    return 0.5 if x.soft else 1


def _sub(x: _Latin, a: _Arabic) -> float:
    if x.kind == "cons":
        return 0 if a.ch in _CONS[x.u] else 1
    if x.kind == "glottal":
        return 0 if a.kind == "glottal" else 1
    if x.kind in ("short", "long"):
        v = _VOWEL_OF[x.u]
        if a.kind == "glottal":
            return 0.7 if x.strong_u and a.ch != "ؤ" else 0
        if a.kind == "artAlif":
            return 0
        if a.kind == "long":
            if a.vowel == "i" and x.weak_e and not a.servant:
                return 0.7
            return 0 if a.vowel == v else 1
        if a.kind == "ta" or a.soft:  # Fatima = فاطمه ، Abdulla = عبدالله
            return 0 if v == "a" or x.u == "e" else 1
    return 1


def _align(latin: List[_Latin], arabic: List[_Arabic]) -> float:
    if not latin or not arabic:
        return math.inf
    del_a = [_del_arabic(a, arabic[j + 1].ch if j + 1 < len(arabic) else "") for j, a in enumerate(arabic)]
    article = [a.kind == "artLam" for a in arabic]
    prev: List[float] = [0]
    for j, w in enumerate(del_a):
        prev.append(prev[-1] + w)
        # "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
        if article[j] and prev[j - 1] < prev[-1]:
            prev[-1] = prev[j - 1]
    for x in latin:
        dx = _del_latin(x)
        cur = [prev[0] + dx]
        for j, a in enumerate(arabic):
            best = min(prev[j + 1] + dx, cur[j] + del_a[j], prev[j] + _sub(x, a))
            if article[j] and cur[j - 1] < best:
                best = cur[j - 1]
            cur.append(best)
        prev = cur
    return math.floor(prev[-1] * 10 + 0.5) / 10


@lru_cache(maxsize=8192)
def _latin_readings(s: str) -> Tuple[List[_Latin], ...]:
    return tuple(_latin_units(s, split, apart) for split in (False, True) for apart in (False, True))


def translit_distance(latin: Any, arabic: Any) -> float:
    """كم يبعد اسم مكتوب بحروف لاتينية عن اسم مكتوب بالعربي (0 = نفس الاسم)"""
    a = _arabic_units(str(arabic))
    return min(_align(units, a) for units in _latin_readings(str(latin)))


def is_same_name(latin: Any, arabic: Any, *, threshold: float = 0.6) -> bool:
    """هل الاسم اللاتيني هو نفس الاسم العربي؟

    >>> is_same_name("Mohammed", "محمد")
    True
    """
    return translit_distance(latin, arabic) <= threshold
