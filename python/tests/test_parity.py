"""كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
وهنا نتأكد إن نسخة بايثون تطلع نفس النتيجة بالضبط."""

import json
import math
import os
import re
import unittest
from pathlib import Path

import arabic_match as am

VECTORS = Path(os.environ.get("VECTORS") or Path(__file__).parents[2] / "dart/test/vectors.json")
FIELDS = ("value", "index", "score", "via", "text", "match")


def snake(name):
    return re.sub("([A-Z]+)", lambda m: "_" + m.group(1).lower(), name)


def plain(v):
    if isinstance(v, (am.Match, am.Part)):
        return {k: plain(getattr(v, k)) for k in FIELDS if hasattr(v, k)}
    if isinstance(v, dict):
        return {k: plain(v[k]) for k in FIELDS if k in v}
    if isinstance(v, list):
        return [plain(x) for x in v]
    return "Infinity" if v == math.inf else v


def options(o):
    o = {snake(k): v for k, v in o.items()}
    if "normalize_options" in o:
        o["normalize_options"] = options(o["normalize_options"])
    return o


def call(fn, args):
    args = list(args)
    opts = options(args.pop()) if len(args) > 1 and isinstance(args[-1], dict) else {}
    return getattr(am, snake(fn))(*args, **opts)


class Parity(unittest.TestCase):
    def test_same_results_as_javascript(self):
        vectors = json.loads(VECTORS.read_text(encoding="utf-8"))
        self.assertGreater(len(vectors), 2000)
        bad = [(fn, args, want, got) for fn, args, want in vectors if (got := plain(call(fn, args))) != plain(want)]
        self.assertEqual(bad[:5], [], f"{len(bad)} / {len(vectors)}")


if __name__ == "__main__":
    unittest.main()
