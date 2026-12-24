// تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.
// MIT License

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

/// مسافة ليفنشتاين. confusable: الحرف الشبيه ونسيان الهمزة = نص خطأ. names: أي اختلاف ثاني = 10
double distance(String a0, String b0,
    {bool confusable = false, bool names = false}) {
  final weighted = names || confusable;
  final hard = names ? 10.0 : 1.0;
  final a = a0.runes.map(String.fromCharCode).toList(),
      b = b0.runes.map(String.fromCharCode).toList();
  double w(String c) => weighted && c == 'ء' ? 0.5 : hard;
  double sub(String x, String y) =>
      x == y ? 0 : (weighted && _conf.contains(x + y) ? 0.5 : hard);
  if (a.isEmpty || b.isEmpty) return [...a, ...b].fold(0.0, (t, c) => t + w(c));
  var prev = List<double>.filled(b.length + 1, 0);
  for (var j = 1; j <= b.length; j++) {
    prev[j] = prev[j - 1] + w(b[j - 1]);
  }
  for (var i = 1; i <= a.length; i++) {
    final cur = List<double>.filled(b.length + 1, 0);
    cur[0] = prev[0] + w(a[i - 1]);
    for (var j = 1; j <= b.length; j++) {
      final x = prev[j] + w(a[i - 1]),
          y = cur[j - 1] + w(b[j - 1]),
          z = prev[j - 1] + sub(a[i - 1], b[j - 1]);
      cur[j] = x < y ? (x < z ? x : z) : (y < z ? y : z);
    }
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
double _limitFor(Tolerance tol, String a, String b) {
  final la = _coreLen(a), lb = _coreLen(b);
  final lim = tol(la) < tol(lb) ? tol(la) : tol(lb);
  return lim == 0 && (la < lb ? la : lb) >= 3 ? 0.5 : lim;
}

String _compact(String x) => x
    .replaceAll(' ', '')
    .replaceAllMapped(RegExp('(عبد|ابو|ابي|ام)ال'), (m) => m[1]!);

double _scorePair(
    String n, List<String> toks, String m, Tolerance tol, bool names) {
  if (n == m) return 0;
  final nc = _compact(n), mc = _compact(m);
  if (nc == mc) return 0;
  if (!names && m.length >= 4 && n.contains(m)) return 1;
  if (names && m.length >= 3 && ' $n '.contains(' $m ')) return 1;
  if (m.length >= 3 && toks.contains(m)) return 1;
  if (n.length >= 4 && ' $m '.contains(' $n ')) return 2;
  double dist(String x, String y) =>
      names ? distance(x, y, names: true) : distance(x, y, confusable: true);
  double lim(String x, String y) => names
      ? ((_coreLen(x) < _coreLen(y) ? _coreLen(x) : _coreLen(y)) <= 6 ? 0.5 : 1)
      : _limitFor(tol, x, y);
  var best = double.infinity;
  if (nc.length >= 3 && mc.length >= 3) {
    final d = dist(nc, mc);
    if (d <= lim(nc, mc)) best = 3 + d;
  }
  for (final t in toks) {
    if (t.length >= 3 && m.length >= 3 && t != n) {
      final d = dist(t, m);
      if (d <= lim(t, m) && 3 + d < best) best = 3 + d;
    }
  }
  return best;
}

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

(double, String?) _score(List<_Var> vs, Candidate c, String query,
    Tolerance tol, bool names, bool isSearch) {
  var best = double.infinity;
  String? via;
  for (final k in _keys(c)) {
    for (final v in vs) {
      var d = _scorePair(v.n, v.toks, k, tol, names);
      if (isSearch &&
          d == double.infinity &&
          v.n.isNotEmpty &&
          k.startsWith(v.n)) {
        d = 2; // بداية الكلمة تكفي في البحث
      }
      d += v.penalty;
      if (d < best) {
        best = d;
        via = v.via;
      }
    }
  }
  if (names) {
    final t = _translitScore(query, c.names);
    if (t < best) {
      best = t;
      via = 'transliteration';
    }
  }
  return (best, via);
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
  int? best;
  var bd = double.infinity, tie = false;
  String? via;
  for (var i = 0; i < candidates.length; i++) {
    final (cd, cv) = _score(vs, candidates[i], query, tolerance, names, false);
    if (cd < bd) {
      bd = cd;
      best = i;
      via = cv;
      tie = false;
    } else if (cd == bd && best != null && cd < double.infinity) {
      tie = true;
    }
  }
  if (bd == double.infinity || best == null) return null;
  if (generic && bd > 0) return null;
  if (bd > 0 && tie && !allowTies) return null;
  return Match(candidates[best].value, best, bd, via);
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
  final out = <Match>[];
  for (var i = 0; i < candidates.length; i++) {
    final (best, via) =
        _score(vs, candidates[i], query, tolerance, names, true);
    if (best < double.infinity) {
      out.add(Match(candidates[i].value, i, best, via));
    }
  }
  out.sort((a, b) => a.score != b.score
      ? a.score.compareTo(b.score)
      : a.index.compareTo(b.index));
  return limit == null ? out : out.take(limit).toList();
}

/// نفس search بس على قائمة نصوص
List<Match> searchIn(String query, List<String> candidates,
        {int? limit, bool names = false}) =>
    search(query, candidates.map((e) => Candidate(e)).toList(),
        limit: limit, names: names);
