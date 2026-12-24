import 'dart:math' show min;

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

const _digraph = ['kh', 'gh', 'sh', 'th', 'dh'];
const _sun = 'تثدذرزسشصضطظلن';

class _L {
  final String u, kind;
  final bool fromLong;

  /// تكلفة حذف الحرف (ما يقابله شي بالعربي)
  final double drop;

  /// "ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد
  final bool strongU;

  /// "e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
  final bool weakE;
  const _L(this.u, this.kind,
      {this.fromLong = false,
      this.drop = 0,
      this.strongU = false,
      this.weakE = false});
}

class _A {
  final String ar, kind;
  final String? v;

  /// أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
  final bool servant;
  final bool first, soft, covered;
  const _A(this.ar, this.kind,
      {this.v,
      this.first = false,
      this.soft = false,
      this.covered = false,
      this.servant = false});
  _A inServant(bool value) => _A(ar, kind,
      v: v, first: first, soft: soft, covered: covered, servant: value);
}

// split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
List<_L> _latinUnits(String s, bool split, bool apart) {
  final out = <_L>[];
  for (final word in s.toLowerCase().split(RegExp("[^a-z0-9'’]+"))) {
    // Sayyid ← Sayid
    for (final x
        in _latinWord(word.replaceAll(RegExp('yy+'), 'y'), split, apart)) {
      // Abdur Rahman ← Abdurahman
      if (out.isEmpty || out.last.u != x.u || !_cons.containsKey(x.u)) {
        out.add(x);
      }
    }
  }
  return out;
}

List<_L> _latinWord(String s, bool split, bool apart) {
  final out = <_L>[];
  for (var i = 0; i < s.length;) {
    final two = s.substring(i, i + 2 > s.length ? s.length : i + 2);
    var u =
        _units.contains(two) && !(apart && _digraph.contains(two)) ? two : s[i];
    i += u.length;
    if (split && _diphthong.contains(u)) {
      out.add(_L(u[0], 'short', fromLong: true));
      out.add(_L(u[1] == 'y' ? 'i' : u[1], 'short', fromLong: true));
      continue;
    }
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
  return _markWritten(out);
}

// حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
// - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
// - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
// - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
// - "i" قبل "a" في آخرها: Nadia ≠ ندى
List<_L> _markWritten(List<_L> units) {
  final end = units.length - 1;
  final vowels = [
    for (var i = 0; i <= end; i++)
      if (units[i].kind == 'short' || units[i].kind == 'long') i
  ];
  final earlier = vowels.length > 1 ? units[vowels[vowels.length - 2]].u : '';
  final out = <_L>[];
  for (var i = 0; i <= end; i++) {
    final x = units[i], u = x.u;
    final before = i > 0 ? units[i - 1].u : '';
    final isU = _vowelOf[u] == 'u';
    // حرف العلة الأخير في الكلمة وبعده حرف واحد
    final closing = vowels.isNotEmpty && i == vowels.last && i == end - 1;
    var drop = 1.0;
    if (x.fromLong) {
      drop = 0.5; // حرف من "ai" ما يقابله شي: Hussein ≠ حسن
    } else if (x.kind == 'short') {
      final written = i == 0 ||
          // Taha = طه
          (i == end && u != 'e' && !(before == 'h' && u == 'a')) ||
          (isU && closing && earlier != '' && _vowelOf[earlier] != 'u') ||
          // Zyad ، Ziyad
          (u == 'a' &&
              i > 1 &&
              i < end &&
              before == 'y' &&
              (vowels[0] == i || vowels[0] == i - 2)) ||
          // Ziad
          (u == 'a' &&
              i > 1 &&
              i < end &&
              before == 'i' &&
              vowels[0] == i - 1) ||
          (u == 'i' && i == end - 1 && units[end].u == 'a');
      drop = written ? 0.7 : 0;
    } else if (x.kind == 'glottal') {
      drop = 0;
    } else if (u == 'h' && i == end) {
      drop = 0.5; // Fatimah
    } else if (u == 'w' && i < end && _vowelOf[units[i + 1].u] == 'u') {
      drop = 0.3; // Dawood = داود
    }
    out.add(_L(u, x.kind,
        fromLong: x.fromLong,
        drop: drop,
        strongU: isU && closing && i > 1,
        weakE: u == 'e' && closing && earlier == 'a' && before != 'a'));
  }
  return out;
}

_A _unitOf(String ch, bool first,
    {bool last = false, bool afterAl = false, bool covered = false}) {
  if ('عءأإآئؤ'.contains(ch) || (ch == 'ا' && first && !afterAl)) {
    return _A(ch, 'glottal', first: first, covered: covered);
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
  var previous = '';
  for (final w in words) {
    final m = _art.firstMatch(w);
    var start = 0;
    final servant = m != null && (m[1] ?? previous) == 'عبد';
    previous = w;
    if (m != null && w.length > 3) {
      for (final ch in (m[1] ?? '').split('')) {
        out.add(_unitOf(ch, out.isEmpty));
      }
      out.add(const _A('ا', 'artAlif'));
      out.add(_A('ل', 'artLam', servant: servant));
      start = (m[1] ?? '').length + 2;
    }
    final arr = w.split('').sublist(start);
    // حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
    final covered = arr.length > 1 &&
        'عءأإآ'.contains(arr[0]) &&
        'اوي'.contains(arr[1]) &&
        !(arr[1] == 'ا' && arr.last == 'ي');
    for (var i = 0; i < arr.length; i++) {
      out.add(_unitOf(arr[i], i == 0,
              last: i == arr.length - 1,
              afterAl: start > 0,
              covered: covered && i == 0)
          .inServant(servant));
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

double _delA(_A a, _A? next) {
  if (a.kind == 'artAlif') return 0;
  // لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
  if (a.kind == 'artLam') {
    return a.servant || (next != null && _sun.contains(next.ar)) ? 0 : 1;
  }
  if (a.covered) return 0.3;
  if (a.kind == 'glottal') return a.first ? 0.7 : 0.3;
  if (a.soft) return 0.5;
  return 1;
}

double _sub(_L l, _A a) {
  if (l.kind == 'cons') return (_cons[l.u] ?? '').contains(a.ar) ? 0 : 1;
  if (l.kind == 'glottal') return a.kind == 'glottal' ? 0 : 1;
  if (l.kind == 'short' || l.kind == 'long') {
    final v = _vowelOf[l.u];
    if (a.kind == 'glottal') return l.strongU && a.ar != 'ؤ' ? 0.7 : 0;
    if (a.kind == 'artAlif') return 0;
    // Fatima = فاطمه ، Abdulla = عبدالله
    if (a.soft) return v == 'a' || l.u == 'e' ? 0 : 1;
    if (a.kind == 'long' && a.v == 'i' && l.weakE && !a.servant) return 0.7;
    if (a.kind == 'long') return a.v == v || (a.v == 'u' && l.u == 'o') ? 0 : 1;
    if (a.kind == 'ta') return v == 'a' || l.u == 'e' ? 0 : 1;
    return 1;
  }
  return 1;
}

double _align(List<_L> l, List<_A> a) {
  if (l.isEmpty || a.isEmpty) return double.infinity;
  final drop = [
    for (var j = 0; j < a.length; j++)
      _delA(a[j], j + 1 < a.length ? a[j + 1] : null)
  ];
  // "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
  double skipArticle(List<double> row, int j) =>
      a[j - 1].kind == 'artLam' ? row[j - 2] : double.infinity;
  var prev = List<double>.filled(a.length + 1, 0);
  for (var j = 1; j <= a.length; j++) {
    prev[j] = min(prev[j - 1] + drop[j - 1], skipArticle(prev, j));
  }
  for (final x in l) {
    final cur = List<double>.filled(a.length + 1, 0);
    cur[0] = prev[0] + x.drop;
    for (var j = 1; j <= a.length; j++) {
      cur[j] = min(min(prev[j] + x.drop, cur[j - 1] + drop[j - 1]),
          min(prev[j - 1] + _sub(x, a[j - 1]), skipArticle(cur, j)));
    }
    prev = cur;
  }
  return (prev[a.length] * 10).roundToDouble() / 10;
}

/// كم يبعد اسم مكتوب بحروف لاتينية عن اسم مكتوب بالعربي (0 = نفس الاسم)
double translitDistance(String latin, String arabic) {
  final a = _arabicUnits(arabic);
  var best = double.infinity;
  for (final split in [false, true]) {
    for (final apart in [false, true]) {
      best = min(best, _align(_latinUnits(latin, split, apart), a));
    }
  }
  return best;
}

/// هل الاسم اللاتيني هو نفس الاسم العربي؟ isSameName('Mohammed', 'محمد') == true
bool isSameName(String latin, String arabic, {double threshold = 0.6}) =>
    translitDistance(latin, arabic) <= threshold;
