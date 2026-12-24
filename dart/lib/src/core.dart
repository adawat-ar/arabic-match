// تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.
// MIT License

import 'dart:math' show max, min;

import 'translit.dart';

final _diac = RegExp('[ؐ-ًؚ-ٰٟۖ-ۜ۟-۪ۨ-ۭ]');
const _arD = '٠١٢٣٤٥٦٧٨٩', _faD = '۰۱۲۳۴۵۶۷۸۹';

const _keepAl = {
  'المانيا',
  'البانيا',
  'الف',
  'الفين',
  'الاف',
  'الم',
  'الام',
  'البوم',
  'الماس',
  'الاسكا',
  'الو',
  'الان',
  'الكتروني',
  'الكترونيه',
  'الكترونيات',
  'الغاء',
  'الزامي',
  'الزاميه',
  'الله'
};
String _light(String w) => w
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');
final _mark = RegExp(r'\p{M}', unicode: true);

String _stripArticle(String s, List<String> extra) {
  final keep = extra.isEmpty ? _keepAl : {..._keepAl, ...extra.map(_light)};
  return s.replaceAllMapped(
      RegExp(r'(?<![\p{L}\p{M}])ال([\p{L}\p{M}]+)', unicode: true), (m) {
    final w = m[0]!, rest = m[1]!;
    if (rest.replaceAll(_mark, '').runes.length < 2) return w;
    if (keep.contains(_light(w).replaceAll(_mark, ''))) return w;
    return rest;
  });
}

String toWesternDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    var i = _arD.indexOf(ch);
    if (i < 0) i = _faD.indexOf(ch);
    b.write(i < 0 ? ch : '$i');
  }
  return b.toString();
}

/// يشيل التشكيل فقط: مُحَمَّد ← محمد
String removeDiacritics(String? text) => (text ?? '').replaceAll(_diac, '');

/// يشيل التطويل فقط: مـــرحبا ← مرحبا
String removeTatweel(String? text) => (text ?? '').replaceAll('ـ', '');

/// يحوّل الأرقام العربية والفارسية للأرقام الغربية: ٢٠٢٦ ← 2026، ومعها الفاصلة العشرية ٫ وفاصل الآلاف ٬
String normalizeDigits(String? text) => toWesternDigits(text ?? '')
    .replaceAllMapped(RegExp(r'(\d)٫(?=\d)'), (m) => '${m[1]}.')
    .replaceAllMapped(RegExp(r'(\d)٬(?=\d)'), (m) => '${m[1]},');

/// يحوّل الأرقام الغربية للعربية: 2026 ← ٢٠٢٦. persian: ۲۰۲۶. separators: ٣٫٥ و ١٬٠٠٠
String toArabicDigits(String? text,
    {bool persian = false, bool separators = false}) {
  final set = persian ? _faD : _arD;
  var s = (text ?? '')
      .replaceAllMapped(RegExp('[0-9]'), (m) => set[m[0]!.codeUnitAt(0) - 48]);
  if (separators) {
    final d = '[$set]';
    s = s
        .replaceAllMapped(RegExp('($d)\\.(?=$d)'), (m) => '${m[1]}٫')
        .replaceAllMapped(RegExp('($d),(?=$d)'), (m) => '${m[1]}٬');
  }
  return s;
}

/// يطبّع النص العربي عشان تصير الكتابات المختلفة لنفس الكلمة متساوية: normalize('أحمَد') == normalize('احمد')
String normalize(String? text,
    {bool diacritics = true,
    bool tatweel = true,
    bool alef = true,
    bool taMarbuta = true,
    bool alefMaqsura = true,
    bool hamza = true,
    bool persian = true,
    bool digits = true,
    bool punctuation = true,
    bool lowercase = true,
    bool spaces = true,
    bool article = false,
    List<String> keepAl = const []}) {
  var s = text ?? '';
  if (diacritics) s = s.replaceAll(_diac, '');
  if (tatweel) s = s.replaceAll('ـ', '');
  if (article) s = _stripArticle(s, keepAl);
  if (alef) s = s.replaceAll(RegExp('[أإآٱ]'), 'ا');
  if (taMarbuta) s = s.replaceAll('ة', 'ه');
  if (alefMaqsura) s = s.replaceAll('ى', 'ي');
  if (hamza) s = s.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  if (persian) {
    s = s
        .replaceAll('ک', 'ك')
        .replaceAll(RegExp('[یۍې]'), 'ي')
        .replaceAll('گ', 'ك');
  }
  if (digits) s = toWesternDigits(s);
  if (lowercase) s = s.toLowerCase();
  if (punctuation) {
    s = s.replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true), ' ');
  }
  if (spaces) s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

bool isArabic(String? t) => RegExp('[؀-ۿݐ-ݿࢠ-ࣿ]').hasMatch(t ?? '');

// ---------- الكيبورد الغلط ----------
const _kbEnAr = {
  'q': 'ض',
  'w': 'ص',
  'e': 'ث',
  'r': 'ق',
  't': 'ف',
  'y': 'غ',
  'u': 'ع',
  'i': 'ه',
  'o': 'خ',
  'p': 'ح',
  '[': 'ج',
  ']': 'د',
  'a': 'ش',
  's': 'س',
  'd': 'ي',
  'f': 'ب',
  'g': 'ل',
  'h': 'ا',
  'j': 'ت',
  'k': 'ن',
  'l': 'م',
  ';': 'ك',
  "'": 'ط',
  'z': 'ئ',
  'x': 'ء',
  'c': 'ؤ',
  'v': 'ر',
  'b': 'لا',
  'n': 'ى',
  'm': 'ة',
  ',': 'و',
  '.': 'ز',
  '/': 'ظ',
  '`': 'ذ',
  'H': 'أ',
  'Y': 'إ',
  'N': 'آ',
  'G': 'لأ',
  'T': 'لإ',
  'B': 'لآ',
  '?': '؟',
  'K': '،',
  'P': '؛',
  'J': 'ـ',
};
final Map<String, String> _kbArEn = () {
  final m = <String, String>{};
  for (final e in _kbEnAr.entries) {
    m.putIfAbsent(e.value, () => e.key.toLowerCase());
  }
  return m;
}();
bool hasArabicChars(String s) => _hasAr(s);
bool hasLatinChars(String s) => _hasLat(s);
bool _hasAr(String s) => RegExp('[؀-ۿ]').hasMatch(s);
bool _hasLat(String s) => RegExp('[A-Za-z]').hasMatch(s);

/// يصلّح النص اللي انكتب واللغة غلط في الكيبورد: fixKeyboard('hgvdhq') == 'الرياض'
String fixKeyboard(String text, {String to = 'auto'}) {
  if (to == 'auto') to = _hasAr(text) && !_hasLat(text) ? 'en' : 'ar';
  final ch = text.runes.map(String.fromCharCode).toList();
  final b = StringBuffer();
  if (to == 'ar') {
    for (final c in ch) {
      b.write(_kbEnAr[c] ?? _kbEnAr[c.toLowerCase()] ?? c);
    }
    return b.toString();
  }
  for (var i = 0; i < ch.length; i++) {
    final two = ch[i] + (i + 1 < ch.length ? ch[i + 1] : '');
    if (_kbArEn.containsKey(two)) {
      b.write(_kbArEn[two]);
      i++;
      continue;
    }
    b.write(_kbArEn[ch[i]] ?? ch[i]);
  }
  return b.toString();
}

// ---------- الحروف اللي تتلخبط ----------
const _confPairs = [
  ['ض', 'ظ'],
  ['ذ', 'ز'],
  ['ذ', 'د'],
  ['ث', 'س'],
  ['ث', 'ت'],
  ['ص', 'س'],
  ['ط', 'ت'],
  ['ق', 'غ'],
  ['ح', 'ه']
];
final Set<String> _conf = {
  for (final p in _confPairs) ...[p[0] + p[1], p[1] + p[0]]
};
bool areConfusable(String a, String b) => _conf.contains(a + b);

/// مسافة ليفنشتاين: عدد التعديلات بين نصين.
///
/// confusable: الحرف الشبيه، ونسيان الهمزة، وتكرار الحرف (جددة) = نص خطأ، وتبديل مكان حرفين جنب بعض (الرايض) = خطأ واحد.
/// names: أي حرف زايد أو ناقص أو مختلف (غير الشبيه والهمزة) = 10.
double distance(String a0, String b0,
        {bool confusable = false, bool names = false}) =>
    _editDistance(a0, b0, names, names || confusable, double.infinity);

// limit: إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع infinity
double _editDistance(
    String a0, String b0, bool names, bool weighted, double limit) {
  final hard = names ? 10.0 : 1.0;
  // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
  final typing = weighted && !names;
  final a = a0.runes.map(String.fromCharCode).toList(),
      b = b0.runes.map(String.fromCharCode).toList();
  // تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
  List<double> costs(List<String> s) => [
        for (var i = 0; i < s.length; i++)
          (weighted && s[i] == 'ء') || (typing && i > 0 && s[i] == s[i - 1])
              ? 0.5
              : hard
      ];
  final wa = costs(a), wb = costs(b);
  var before = <double>[], prev = <double>[0], low = 0.0;
  for (final w in wb) {
    prev.add(prev.last + w);
  }
  for (var i = 1; i <= a.length; i++) {
    final x = a[i - 1], w = wa[i - 1];
    final cur = <double>[prev[0] + w];
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final y = b[j - 1];
      var d = prev[j - 1] +
          (x == y ? 0 : (weighted && _conf.contains(x + y) ? 0.5 : hard));
      d = min(d, min(prev[j] + w, cur[j - 1] + wb[j - 1]));
      if (typing &&
          i > 1 &&
          j > 1 &&
          x != y &&
          x == b[j - 2] &&
          y == a[i - 2]) {
        d = min(d, before[j - 2] + 1);
      }
      cur.add(d);
      rowMin = min(rowMin, d);
    }
    if (rowMin > limit && low > limit) return double.infinity;
    low = rowMin;
    before = prev;
    prev = cur;
  }
  return prev[b.length];
}

String _na(String s) => normalize(s, article: true);
String _nn(String s) => normalize(s);

/// نسبة التشابه بين نصين بعد التطبيع، من 0 إلى 1
double similarity(String a, String b) {
  final x = _na(a).replaceAll(' ', ''), y = _na(b).replaceAll(' ', '');
  final len = x.runes.length > y.runes.length ? x.runes.length : y.runes.length;
  if (len == 0) return 1;
  return 1 - distance(x, y, confusable: true) / len;
}

typedef Tolerance = double Function(int len);
double defaultTolerance(int len) => len <= 3
    ? 0
    : len <= 6
        ? 1
        : 2;
int _coreLen(String x) =>
    x.replaceAllMapped(RegExp(r'(^| )ال(?=\S{2})'), (m) => m[1]!).length;
// loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
double _limitFor(Tolerance tol, String a, String b, bool loose) {
  final la = _coreLen(a), lb = _coreLen(b);
  final lim = loose ? max(tol(la), tol(lb)) : min(tol(la), tol(lb));
  return lim == 0 && min(la, lb) >= 3 ? 0.5 : lim;
}

String _compact(String x) => x
    .replaceAll(' ', '')
    .replaceAllMapped(RegExp('(عبد|ابو|ابي|ام)ال'), (m) => m[1]!);

// الدرجة، وهل العنصر يغطي جزء صغير من الإجابة: "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
(double, bool) _scorePair(String n, List<String> toks, String m, Tolerance tol,
    bool names, bool isSearch) {
  if (n == m) return (0, false);
  final nc = _compact(n), mc = _compact(m);
  if (nc == mc) return (0, false);
  final part = mc.length < nc.length * 0.6;
  if (!names && m.length >= 4 && n.contains(m)) return (1, part);
  if (names && m.length >= 3 && ' $n '.contains(' $m ')) return (1, part);
  if (m.length >= 3 && toks.contains(m)) return (1, part);
  if (n.length >= 4 && ' $m '.contains(' $n ')) return (2, false);
  double near(String x, String y, bool loose) {
    final lim = names
        ? (min(_coreLen(x), _coreLen(y)) <= 6 ? 0.5 : 1.0)
        : _limitFor(tol, x, y, loose);
    if ((x.length - y.length).abs() * 0.5 > lim) return double.infinity;
    final d = _editDistance(x, y, names, true, lim);
    return d <= lim ? 3 + d : double.infinity;
  }

  var best = double.infinity, bestPart = false;
  if (nc.length >= 3 && mc.length >= 3) best = near(nc, mc, isSearch);
  for (final t in toks) {
    if (m.length >= 3 && t != n) {
      final d = near(t, m, false);
      if (d < best) {
        best = d;
        bestPart = part;
      }
    }
  }
  return (best, bestPart);
}

// ترتيب النتائج: اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
const _partPenalty = 4.5;

final _prefix = RegExp(r'(^|\s)(?:[وفبك]ال|لل)(?=\S{3,})');
final _prefix1 = RegExp(r'(^|\s)[وبلف](?=\S{3,})');

class _Var {
  final String n;
  final double penalty;
  final String? via;
  final List<String> toks;
  _Var(this.n, this.penalty, this.via)
      : toks = n.split(' ').where((t) => t.length >= 3).toList();
}

List<_Var> _variants(String raw,
    {bool? prefixes,
    bool conjunctions = false,
    bool keyboard = true,
    bool names = false}) {
  final base = _na(raw);
  final out = [_Var(base, 0, null)];
  void add(String n, double p, String? via) {
    if (n.isNotEmpty && n.runes.length >= 2 && !out.any((v) => v.n == n)) {
      out.add(_Var(n, p, via));
    }
  }

  add(_nn(raw), 0, null);
  if (prefixes == true || (prefixes != false && !names)) {
    add(base.replaceAllMapped(_prefix, (m) => m[1]!), 1, 'prefix');
    if (conjunctions) {
      add(base.replaceAllMapped(_prefix1, (m) => m[1]!), 1, 'prefix');
    }
  }
  if (keyboard) {
    if (_hasLat(raw) && !_hasAr(raw)) {
      add(_na(fixKeyboard(raw, to: 'ar')), 1, 'keyboard');
    } else if (_hasAr(raw) && !_hasLat(raw)) {
      add(_na(fixKeyboard(raw, to: 'en')), 1, 'keyboard');
    }
  }
  return out;
}

class Candidate {
  final String value;
  final List<String> aliases;
  const Candidate(this.value, [this.aliases = const []]);
  List<String> get names =>
      [value, ...aliases].where((x) => x.isNotEmpty).toList();
}

class Match {
  final String value;
  final int index;
  final double score;
  final String? via;
  const Match(this.value, this.index, this.score, this.via);
  bool get exact => score == 0;
  @override
  String toString() =>
      'Match($value, score: ${score == score.roundToDouble() ? score.toInt() : score}${via == null ? '' : ', via: $via'})';
}

List<String> _keys(Candidate c) =>
    {...c.names.map(_na), ...c.names.map(_nn)}.toList();

// اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
double _translitScore(String q, List<String> names) {
  final qLatin = _hasLat(q) && !_hasAr(q), qArabic = _hasAr(q) && !_hasLat(q);
  if (!qLatin && !qArabic) return double.infinity;
  var best = double.infinity;
  for (final s in names) {
    var d = double.infinity;
    if (qLatin && _hasAr(s) && !_hasLat(s)) {
      d = translitDistance(q, s);
    } else if (qArabic && _hasLat(s) && !_hasAr(s)) {
      d = translitDistance(s, q);
    }
    if (d <= 0.6 && 3 + d < best) best = 3 + d;
  }
  return best;
}

// نتيجة العنصر: الدرجة، و rank اللي نرتّب عليه، و gap فرق الطول
class _Hit {
  final int index, gap;
  final double score, rank;
  final String? via;
  _Hit(this.index, this.score, this.rank, this.via, this.gap);
}

List<_Hit> _hits(List<_Var> vs, List<Candidate> candidates, String query,
    Tolerance tol, bool names, bool isSearch) {
  final length = vs[vs.length > 1 && vs[1].via == null ? 1 : 0].n.length;
  final hits = <_Hit>[];
  for (var i = 0; i < candidates.length; i++) {
    final keys = _keys(candidates[i]);
    var best = double.infinity, bestRank = double.infinity;
    String? via;
    for (final k in keys) {
      for (final v in vs) {
        var (d, part) = _scorePair(v.n, v.toks, k, tol, names, isSearch);
        if (isSearch &&
            d == double.infinity &&
            v.n.isNotEmpty &&
            k.startsWith(v.n)) {
          d = 2; // بداية الكلمة تكفي في البحث
        }
        d += v.penalty;
        final rank = d + (part ? _partPenalty : 0);
        if (rank < bestRank) {
          best = d;
          bestRank = rank;
          via = v.via;
        }
      }
    }
    if (names) {
      final t = _translitScore(query, candidates[i].names);
      if (t < bestRank) {
        best = bestRank = t;
        via = 'transliteration';
      }
    }
    if (best == double.infinity) continue;
    final gap = keys.map((k) => (k.length - length).abs()).reduce(min);
    hits.add(_Hit(i, best, bestRank, via, gap));
  }
  return hits;
}

/// يدوّر على أقرب عنصر للإجابة من قائمة. يرجّع null إذا ما فيه شي قريب أو فيه تعادل.
///
/// names: وضع الأسماء — يقبل اختلافات الكتابة بس (محمد ≠ محمود) ويطابق Mohammed مع محمد.
Match? findBest(String query, List<Candidate> candidates,
    {Tolerance tolerance = defaultTolerance,
    List<String> ignoreAlone = const [],
    bool allowTies = false,
    bool names = false,
    bool? prefixes,
    bool conjunctions = false,
    bool keyboard = true}) {
  final vs = _variants(query,
      prefixes: prefixes,
      conjunctions: conjunctions,
      keyboard: keyboard,
      names: names);
  final n = vs[0].n;
  if (n.runes.length < 2) return null;
  final generic = ignoreAlone.map(_na).contains(n);
  final hits = _hits(vs, candidates, query, tolerance, names, false);
  if (hits.isEmpty) return null;
  final best = hits.reduce((a, b) => b.rank < a.rank ? b : a);
  if (best.score > 0) {
    if (generic) return null;
    if (!allowTies && hits.any((h) => h != best && h.score == best.score)) {
      return null;
    }
  }
  return Match(candidates[best.index].value, best.index, best.score, best.via);
}

/// يدوّر على أقرب نص من قائمة نصوص
Match? findBestIn(String query, List<String> candidates,
        {bool names = false}) =>
    findBest(query, candidates.map((e) => Candidate(e)).toList(), names: names);

/// هل النصين نفس الشي مع التسامح في الإملاء؟ isMatch('مدرسة', 'مدرسه') == true
bool isMatch(String a, String b,
        {bool names = false,
        bool? prefixes,
        bool conjunctions = false,
        bool keyboard = true}) =>
    findBest(a, [Candidate(b)],
        names: names,
        prefixes: prefixes,
        conjunctions: conjunctions,
        keyboard: keyboard) !=
    null;

/// يصفّي قائمة حسب نص البحث ويرتّبها من الأقرب للأبعد
List<Match> search(String query, List<Candidate> candidates,
    {Tolerance tolerance = defaultTolerance,
    int? limit,
    bool names = false,
    bool? prefixes,
    bool conjunctions = false,
    bool keyboard = true}) {
  final vs = _variants(query,
      prefixes: prefixes,
      conjunctions: conjunctions,
      keyboard: keyboard,
      names: names);
  if (vs[0].n.isEmpty) return [];
  final hits = _hits(vs, candidates, query, tolerance, names, true);
  // عند التساوي: الأقرب في الطول
  hits.sort((a, b) => a.rank != b.rank
      ? a.rank.compareTo(b.rank)
      : a.gap != b.gap
          ? a.gap.compareTo(b.gap)
          : a.index.compareTo(b.index));
  return [
    for (final h in limit == null ? hits : hits.take(limit))
      Match(candidates[h.index].value, h.index, h.score, h.via)
  ];
}

/// نفس search بس على قائمة نصوص
List<Match> searchIn(String query, List<String> candidates,
        {int? limit, bool names = false}) =>
    search(query, candidates.map((e) => Candidate(e)).toList(),
        limit: limit, names: names);
