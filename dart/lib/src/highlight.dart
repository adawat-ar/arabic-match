// التظليل: يلقى الكلمة داخل نص (حتى لو النص مشكّل أو فيه أخطاء) ويقسّمه لأجزاء، والنص الأصلي يبقى بتشكيله
import 'core.dart';

final _diacOne = RegExp('^[ؐ-ًؚ-ٰٟۖ-ۜ۟-۪ۨ-ۭ]\$');
final _wordChar = RegExp(r'[\p{L}\p{M}\p{N}]', unicode: true);
bool _isWord(String ch) => _wordChar.hasMatch(ch);

String _charKey(String ch) {
  if (_diacOne.hasMatch(ch) || ch == 'ـ') return '';
  return normalize(ch, punctuation: false, spaces: false);
}

class Part {
  final String text;
  final bool match;
  const Part(this.text, this.match);
  @override
  String toString() => match ? '[$text]' : text;
}

/// highlight('خُلِقْتَ طَلِيقًا كَطَيْفِ النَّسِيمِ', 'النسيم') ← [خُلِقْتَ طَلِيقًا كَطَيْفِ ][النَّسِيمِ]
List<Part> highlight(String? text, String? query, {bool fuzzy = true}) {
  final src = (text ?? '').runes.map(String.fromCharCode).toList();
  final q = (query ?? '')
      .runes
      .map((r) => _charKey(String.fromCharCode(r)))
      .join()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (src.isEmpty) return [];
  if (q.isEmpty) return [Part(src.join(), false)];

  // النص بعد التطبيع، ومع كل حرف مكانه في الأصل (بوحدات UTF-16 مثل جافاسكربت)
  final norm = StringBuffer();
  final map = <int>[];
  for (var i = 0; i < src.length; i++) {
    final k = _charKey(src[i]);
    for (var c = 0; c < k.length; c++) {
      map.add(i);
    }
    norm.write(k);
  }
  final ns = norm.toString();
  final spans = <List<int>>[];
  for (var at = ns.indexOf(q); at != -1; at = ns.indexOf(q, at + 1)) {
    spans.add([map[at], map[at + q.length - 1] + 1]);
  }
  final exact = [
    for (final s in spans) [...s]
  ];
  if (fuzzy) {
    final words = <List<int>>[];
    for (var i = 0; i < src.length;) {
      if (!_isWord(src[i])) {
        i++;
        continue;
      }
      var j = i;
      while (j < src.length && _isWord(src[j])) {
        j++;
      }
      words.add([i, j]);
      i = j;
    }
    final k = q.split(' ').length;
    for (var w = 0; w + k <= words.length; w++) {
      final a = words[w][0], b = words[w + k - 1][1];
      if (exact.any((e) => e[0] < b && e[1] > a)) continue;
      final piece = src.sublist(a, b).join();
      if (findBest(piece, [Candidate(query!)], keyboard: false) != null) {
        spans.add([a, b]);
      }
    }
  }
  if (spans.isEmpty) return [Part(src.join(), false)];

  for (final sp in spans) {
    while (sp[1] < src.length &&
        _charKey(src[sp[1]]) == '' &&
        src[sp[1]] != ' ' &&
        _isWord(src[sp[1]])) {
      sp[1]++;
    }
  }
  spans.sort((x, y) => x[0].compareTo(y[0]));
  final merged = <List<int>>[];
  for (final sp in spans) {
    if (merged.isNotEmpty && sp[0] <= merged.last[1]) {
      if (sp[1] > merged.last[1]) merged.last[1] = sp[1];
    } else {
      merged.add([...sp]);
    }
  }
  final out = <Part>[];
  var pos = 0;
  for (final m in merged) {
    if (m[0] > pos) out.add(Part(src.sublist(pos, m[0]).join(), false));
    out.add(Part(src.sublist(m[0], m[1]).join(), true));
    pos = m[1];
  }
  if (pos < src.length) out.add(Part(src.sublist(pos).join(), false));
  return out;
}

/// نفس highlight بس يرجّع HTML جاهز، والكلمة داخل <mark>، والنص محمي من الأكواد
String highlightHTML(String? text, String? query,
    {String tag = 'mark', bool fuzzy = true}) {
  String esc(String s) => s.replaceAllMapped(
      RegExp('[&<>"\']'),
      (m) => const {
            '&': '&amp;',
            '<': '&lt;',
            '>': '&gt;',
            '"': '&quot;',
            "'": '&#39;'
          }[m[0]]!);
  return highlight(text, query, fuzzy: fuzzy)
      .map((p) => p.match ? '<$tag>${esc(p.text)}</$tag>' : esc(p.text))
      .join();
}
