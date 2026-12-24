// الأسماء بين العربي واللاتيني: محمد = Mohammed = Muhammad = Mo7amed
// نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
// الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
// أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.

final _diac = RegExp('[ؐ-ًؚ-ٰٟۖ-ۭـ]');

const _cons = {
  'b': 'ب',
  'p': 'ب',
  't': 'تطة',
  'th': 'ثذظت',
  'j': 'ج',
  'dj': 'ج',
  'g': 'جقغك',
  'h': 'حهة',
  'kh': 'خ',
  'd': 'دض',
  'dh': 'ذضظ',
  'r': 'ر',
  'z': 'زذظ',
  's': 'سصث',
  'sh': 'ش',
  'ch': 'ش',
  'gh': 'غ',
  'f': 'ف',
  'v': 'ف',
  'ph': 'ف',
  'q': 'قك',
  'k': 'كق',
  'c': 'كقس',
  'l': 'ل',
  'm': 'م',
  'n': 'ن',
  'w': 'و',
  'y': 'ي',
  '2': 'ء',
  '3': 'ع',
  '5': 'خ',
  '6': 'ط',
  '7': 'ح',
  '8': 'ق',
  '9': 'ص',
};
const _longV = [
  'aa',
  'ee',
  'ii',
  'oo',
  'ou',
  'uu',
  'ei',
  'ai',
  'ay',
  'ie',
  'ey',
  'oe'
];
const _shortV = ['a', 'e', 'i', 'o', 'u'];
const _units = ['kh', 'gh', 'sh', 'ch', 'th', 'dh', 'dj', 'ph', ..._longV];
const _vowelOf = {
  'a': 'a',
  'aa': 'a',
  'e': 'i',
  'i': 'i',
  'ee': 'i',
  'ii': 'i',
  'ei': 'i',
  'ai': 'i',
  'ay': 'i',
  'ie': 'i',
  'ey': 'i',
  'o': 'u',
  'u': 'u',
  'oo': 'u',
  'ou': 'u',
  'uu': 'u',
  'oe': 'u'
};
const _diphthong = ['ai', 'ei', 'ay', 'ey', 'ie', 'oe'];

class _L {
  final String u, kind;
  final bool fromLong;
  const _L(this.u, this.kind, [this.fromLong = false]);
}

class _A {
  final String ar, kind;
  final String? v;
  final bool first, soft;
  const _A(this.ar, this.kind, {this.v, this.first = false, this.soft = false});
}

List<_L> _latinUnits(String s0, [bool split = false]) {
  final s = s0.toLowerCase().replaceAll(RegExp("[^a-z0-9'’]"), '');
  final out = <_L>[];
  for (var i = 0; i < s.length;) {
    final two = s.substring(i, i + 2 > s.length ? s.length : i + 2);
    var u = _units.contains(two) ? two : s[i];
    if (split && _diphthong.contains(u)) {
      out.add(_L(u[0], 'short', true));
      out.add(_L(u[1] == 'y' ? 'i' : u[1], 'short', true));
      i += 2;
      continue;
    }
    i += u.length;
    if (u == '’') u = "'";
    if (out.isNotEmpty && out.last.u == u && _cons.containsKey(u)) {
      continue; // mm ← m
    }
    out.add(_L(
        u,
        u == "'"
            ? 'glottal'
            : _cons.containsKey(u)
                ? 'cons'
                : _longV.contains(u)
                    ? 'long'
                    : _shortV.contains(u)
                        ? 'short'
                        : 'other'));
  }
  return out;
}

_A _unitOf(String ch, bool first, [bool last = false]) {
  if ('عءأإآئؤ'.contains(ch) || (ch == 'ا' && first)) {
    return _A(ch, 'glottal', first: first);
  }
  if (ch == 'ا') return const _A('ا', 'long', v: 'a');
  if (ch == 'و') return const _A('و', 'long', v: 'u');
  if (ch == 'ي') return const _A('ي', 'long', v: 'i');
  if (ch == 'ى') return const _A('ى', 'long', v: 'a');
  if (ch == 'ة') return const _A('ة', 'ta');
  if (ch == 'ه' && last) return const _A('ه', 'cons', soft: true);
  return _A(ch, 'cons');
}

final _art = RegExp(r'^(عبد|ابو|أبو|ابي|أبي|ام|أم)?(ال)(.{2,})$');

List<_A> _arabicUnits(String s) {
  final words = s
      .replaceAll(_diac, '')
      .replaceAll(RegExp(r'[^ء-ي\s]'), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  final out = <_A>[];
  for (final w in words) {
    final m = _art.firstMatch(w);
    var start = 0;
    if (m != null && w.length > 3) {
      for (final ch in (m[1] ?? '').split('')) {
        out.add(_unitOf(ch, out.isEmpty));
      }
      out.add(const _A('ا', 'artAlif'));
      out.add(const _A('ل', 'artLam'));
      start = (m[1] ?? '').length + 2;
    }
    final arr = w.split('').sublist(start);
    for (var i = 0; i < arr.length; i++) {
      out.add(_unitOf(arr[i], start == 0 && i == 0, i == arr.length - 1));
    }
  }
  // الحرف المكرر يصير واحد (الله، محمّد بعد حذف الشدة)
  return [
    for (var i = 0; i < out.length; i++)
      if (!(i > 0 &&
          out[i - 1].ar == out[i].ar &&
          out[i].kind != 'long' &&
          out[i].kind != 'artLam' &&
          out[i - 1].kind != 'artLam'))
        out[i]
  ];
}

double _delL(_L l) {
  if (l.fromLong) return 0.5;
  if (l.kind == 'short' || l.kind == 'glottal') return 0;
  if (l.u == 'h') return 0.5;
  return 1;
}

double _delA(_A a) {
  if (a.kind == 'artAlif' || a.kind == 'artLam') return 0;
  if (a.kind == 'glottal') return a.first ? 0.7 : 0.3;
  if (a.soft) return 0.5;
  return 1;
}

double _sub(_L l, _A a) {
  if (l.kind == 'cons') return (_cons[l.u] ?? '').contains(a.ar) ? 0 : 1;
  if (l.kind == 'glottal') return a.kind == 'glottal' ? 0 : 1;
  if (l.kind == 'short' || l.kind == 'long') {
    final v = _vowelOf[l.u];
    if (a.kind == 'glottal' || a.kind == 'artAlif') return 0;
    if (a.kind == 'long') return a.v == v || (a.v == 'u' && l.u == 'o') ? 0 : 1;
    if (a.kind == 'ta') return v == 'a' || l.u == 'e' ? 0 : 1;
    return 1;
  }
  return 1;
}

double _min3(double a, double b, double c) =>
    a < b ? (a < c ? a : c) : (b < c ? b : c);

double _align(List<_L> l, List<_A> a) {
  if (l.isEmpty || a.isEmpty) return double.infinity;
  var prev = List<double>.filled(a.length + 1, 0);
  for (var j = 1; j <= a.length; j++) {
    prev[j] = prev[j - 1] + _delA(a[j - 1]);
  }
  for (var i = 1; i <= l.length; i++) {
    final cur = List<double>.filled(a.length + 1, 0);
    cur[0] = prev[0] + _delL(l[i - 1]);
    for (var j = 1; j <= a.length; j++) {
      cur[j] = _min3(prev[j] + _delL(l[i - 1]), cur[j - 1] + _delA(a[j - 1]),
          prev[j - 1] + _sub(l[i - 1], a[j - 1]));
    }
    prev = cur;
  }
  return (prev[a.length] * 10).roundToDouble() / 10;
}

/// كم يبعد اسم مكتوب بحروف لاتينية عن اسم مكتوب بالعربي (0 = نفس الاسم)
double translitDistance(String latin, String arabic) {
  final a = _arabicUnits(arabic);
  final x = _align(_latinUnits(latin), a),
      y = _align(_latinUnits(latin, true), a);
  return x < y ? x : y;
}

/// هل الاسم اللاتيني هو نفس الاسم العربي؟ isSameName('Mohammed', 'محمد') == true
bool isSameName(String latin, String arabic, {double threshold = 0.6}) =>
    translitDistance(latin, arabic) <= threshold;
