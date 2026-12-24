"""أمثلة الملف التعريفي (README) لازم تشتغل مثل ما هي مكتوبة."""

import ast
import re
import unittest
from pathlib import Path


class Readme(unittest.TestCase):
    def test_examples(self):
        text = (Path(__file__).parents[1] / "README.md").read_text(encoding="utf-8")
        scope, checked = {}, 0
        for block in re.findall("```python\n(.*?)```", text, re.S):
            if "df[" in block:
                continue
            for line in block.splitlines():
                code, _, note = line.partition("  #")
                if line.startswith("from "):
                    exec(line, scope)
                elif code.strip():
                    want = ast.literal_eval(re.sub(r"\s+\(.*\)$", "", note.strip()))
                    self.assertEqual(eval(code, scope), want, line)
                    checked += 1
        self.assertGreaterEqual(checked, 13)


if __name__ == "__main__":
    unittest.main()
