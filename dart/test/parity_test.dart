// نفس اختبارات نسخة جافاسكربت: كل استدعاء في test/index.test.js (ومعها حالات واقعية عشوائية)
// انسجل مع نتيجته في vectors.json، وهنا نتأكد إن نسخة Dart تطلع نفس النتيجة بالضبط.
// لتحديث الملف: node scripts/dart-vectors.mjs
import 'dart:convert';
import 'dart:io';
import 'package:arabic_match/arabic_match.dart';
import 'package:test/test.dart';

Map<String, dynamic> _o(List a, int i) =>
    i < a.length && a[i] is Map ? (a[i] as Map).cast<String, dynamic>() : {};
List<Candidate> _cands(dynamic l) => [
      for (final c in l as List)
        if (c is String)
          Candidate(c)
        else ...[
          Candidate(c['value'] as String,
              ((c['aliases'] ?? []) as List).cast<String>())
        ]
    ];
dynamic _num(double x) =>
    x.isInfinite ? 'Infinity' : (x == x.roundToDouble() ? x.toInt() : x);
dynamic _match(Match? m) => m == null
    ? null
    : {
        'value': m.value,
        'index': m.index,
        'score': _num(m.score),
        'via': m.via
      };

final Set<String> _known = {
  'names',
  'conjunctions',
  'keyboard',
  'prefixes',
  'ignoreAlone',
  'allowTies',
  'tolerance',
  'limit'
};
void _check(Map<String, dynamic> o) {
  for (final k in o.keys) {
    if (!_known.contains(k)) {
      throw UnsupportedError('option $k');
    }
  }
}

Tolerance _tol(Map<String, dynamic> o) => o['tolerance'] is num
    ? (_) => (o['tolerance'] as num).toDouble()
    : defaultTolerance;

dynamic call(String f, List a) {
  final o = _o(
      a,
      f == 'search' ||
              f == 'findBest' ||
              f == 'isMatch' ||
              f == 'highlight' ||
              f == 'highlightHTML' ||
              f == 'isSameName' ||
              f == 'distance' ||
              f == 'similarity'
          ? 2
          : 1);
  switch (f) {
    case 'normalize':
      return normalize(a[0],
          diacritics: o['diacritics'] ?? true,
          taMarbuta: o['taMarbuta'] ?? true,
          article: o['article'] ?? false,
          keepAl: ((o['keepAl'] ?? []) as List).cast<String>());
    case 'removeDiacritics':
      return removeDiacritics(a[0]);
    case 'removeTatweel':
      return removeTatweel(a[0]);
    case 'normalizeDigits':
      return normalizeDigits(a[0]?.toString());
    case 'toArabicDigits':
      return toArabicDigits(a[0]?.toString(),
          persian: o['persian'] ?? false, separators: o['separators'] ?? false);
    case 'isArabic':
      return isArabic(a[0]?.toString());
    case 'fixKeyboard':
      return fixKeyboard(a[0], to: o['to'] ?? 'auto');
    case 'areConfusable':
      return areConfusable(a[0], a[1]);
    case 'distance':
      return _num(distance(a[0], a[1],
          confusable: o['confusable'] ?? false, names: o['names'] ?? false));
    case 'similarity':
      return _num(similarity(a[0], a[1]));
    case 'findBest':
      _check(o);
      return _match(findBest(a[0], _cands(a[1]),
          names: o['names'] ?? false,
          conjunctions: o['conjunctions'] ?? false,
          keyboard: o['keyboard'] ?? true,
          prefixes: o['prefixes'],
          ignoreAlone: ((o['ignoreAlone'] ?? []) as List).cast<String>(),
          allowTies: o['allowTies'] ?? false,
          tolerance: _tol(o)));
    case 'isMatch':
      _check(o);
      return isMatch(a[0], a[1],
          names: o['names'] ?? false,
          conjunctions: o['conjunctions'] ?? false,
          keyboard: o['keyboard'] ?? true,
          prefixes: o['prefixes']);
    case 'search':
      _check(o);
      return [
        for (final m in search(a[0], _cands(a[1]),
            names: o['names'] ?? false,
            conjunctions: o['conjunctions'] ?? false,
            keyboard: o['keyboard'] ?? true,
            prefixes: o['prefixes'],
            limit: o['limit'],
            tolerance: _tol(o)))
          _match(m)
      ];
    case 'highlight':
      return [
        for (final p in highlight(a[0], a[1], fuzzy: o['fuzzy'] ?? true))
          {'text': p.text, 'match': p.match}
      ];
    case 'highlightHTML':
      return highlightHTML(a[0], a[1],
          tag: o['tag'] ?? 'mark', fuzzy: o['fuzzy'] ?? true);
    case 'translitDistance':
      return _num(translitDistance(a[0], a[1]));
    case 'isSameName':
      return isSameName(a[0], a[1],
          threshold: (o['threshold'] ?? 0.6).toDouble());
  }
  throw UnsupportedError(f);
}

// الكائن اللي ترجعه جافاسكربت فيه حقول زيادة (item)، نقارن الحقول المشتركة بس
dynamic _strip(dynamic v) {
  if (v is Map) {
    return {
      for (final k in ['value', 'index', 'score', 'via', 'text', 'match'])
        if (v.containsKey(k)) k: _strip(v[k]),
    };
  }
  if (v is List) return v.map(_strip).toList();
  if (v is double && v == v.roundToDouble()) return v.toInt();
  return v;
}

void main() {
  final vectors =
      jsonDecode(File('test/vectors.json').readAsStringSync()) as List;
  test('${vectors.length} حالة من اختبارات جافاسكربت تطلع نفس النتيجة', () {
    final bad = <String>[];
    for (final v in vectors) {
      final f = v[0] as String, args = v[1] as List;
      final got = jsonEncode(_strip(call(f, args))),
          want = jsonEncode(_strip(v[2]));
      if (got != want) bad.add('$f$args\n  JS:   $want\n  Dart: $got');
    }
    expect(bad, isEmpty, reason: bad.take(5).join('\n'));
  });
}
