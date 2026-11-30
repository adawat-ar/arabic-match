/**
 * arabic-match
 * تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.
 * Arabic text normalization and fuzzy matching.
 *
 * MIT License
 */

// التشكيل والعلامات القرآنية والألف الخنجرية
const DIACRITICS = /[ؐ-ًؚ-ٰٟۖ-ۜ۟-۪ۨ-ۭ]/g;
const TATWEEL = /ـ/g;
const ARABIC_DIGITS = '٠١٢٣٤٥٦٧٨٩';
const PERSIAN_DIGITS = '۰۱۲۳۴۵۶۷۸۹';

const DEFAULTS = {
  diacritics: true,   // إزالة التشكيل
  tatweel: true,      // إزالة التطويل: مـــرحبا -> مرحبا
  alef: true,         // أ إ آ ٱ -> ا
  taMarbuta: true,    // ة -> ه
  alefMaqsura: true,  // ى -> ي
  hamza: true,        // ؤ -> و ، ئ -> ي
  persian: true,      // ک -> ك ، ی -> ي ، گ -> ك
  digits: true,       // ٠١٢ -> 012
  punctuation: true,  // إزالة علامات الترقيم والرموز
  lowercase: true,    // تصغير الحروف اللاتينية
  spaces: true,       // دمج المسافات وقص الأطراف
  article: false,     // حذف "ال" التعريف من بداية الكلمات
};

function toWesternDigits(s) {
  let out = '';
  for (const ch of s) {
    let i = ARABIC_DIGITS.indexOf(ch);
    if (i < 0) i = PERSIAN_DIGITS.indexOf(ch);
    out += i < 0 ? ch : String(i);
  }
  return out;
}

/**
 * يطبّع النص العربي عشان تصير الكتابات المختلفة لنفس الكلمة متساوية.
 * normalize('أحمَد') === normalize('احمد')
 */
export function normalize(text, options = {}) {
  const o = { ...DEFAULTS, ...options };
  let s = text == null ? '' : String(text);
  if (o.diacritics) s = s.replace(DIACRITICS, '');
  if (o.tatweel) s = s.replace(TATWEEL, '');
  if (o.alef) s = s.replace(/[أإآٱ]/g, 'ا');
  if (o.taMarbuta) s = s.replace(/ة/g, 'ه');
  if (o.alefMaqsura) s = s.replace(/ى/g, 'ي');
  if (o.hamza) s = s.replace(/ؤ/g, 'و').replace(/ئ/g, 'ي');
  if (o.persian) s = s.replace(/ک/g, 'ك').replace(/[یۍې]/g, 'ي').replace(/گ/g, 'ك');
  if (o.digits) s = toWesternDigits(s);
  if (o.lowercase) s = s.toLowerCase();
  if (o.punctuation) s = s.replace(/[^\p{L}\p{N}\s]/gu, ' ');
  if (o.spaces) s = s.replace(/\s+/g, ' ').trim();
  if (o.article) s = s.replace(/(^|\s)ال(?=\S{2,})/g, '$1');
  return s;
}

/** يشيل التشكيل فقط: مُحَمَّد -> محمد */
export function removeDiacritics(text) {
  return String(text ?? '').replace(DIACRITICS, '');
}

/** يشيل التطويل فقط: مـــرحبا -> مرحبا */
export function removeTatweel(text) {
  return String(text ?? '').replace(TATWEEL, '');
}

/** يحوّل الأرقام العربية والفارسية للأرقام الغربية: ٢٠٢٦ -> 2026 */
export function normalizeDigits(text) {
  return toWesternDigits(String(text ?? ''));
}

/** هل النص يحتوي حروف عربية؟ */
export function isArabic(text) {
  return /[؀-ۿݐ-ݿࢠ-ࣿ]/.test(String(text ?? ''));
}

/** مسافة ليفنشتاين: عدد التعديلات (إضافة/حذف/تبديل حرف) بين نصين */
export function distance(a, b) {
  a = [...String(a)]; b = [...String(b)];
  if (a.join('') === b.join('')) return 0;
  const m = a.length, n = b.length;
  if (!m || !n) return Math.max(m, n);
  let prev = Array.from({ length: n + 1 }, (_, j) => j);
  for (let i = 1; i <= m; i++) {
    const cur = [i];
    for (let j = 1; j <= n; j++) {
      cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    }
    prev = cur;
  }
  return prev[n];
}

/** نسبة التشابه بين نصين بعد التطبيع، من 0 إلى 1 */
export function similarity(a, b, options = {}) {
  const x = normalize(a, { article: true, ...options });
  const y = normalize(b, { article: true, ...options });
  const len = Math.max([...x].length, [...y].length);
  if (!len) return 1;
  return 1 - distance(x, y) / len;
}

// كم خطأ إملائي نسمح فيه حسب طول الكلمة
const defaultTolerance = len => (len <= 3 ? 0 : len <= 6 ? 1 : 2);

/*
 * درجة المطابقة (الأقل أفضل):
 * 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
 * 3+ تطابق مع أخطاء إملائية، Infinity ما فيه تطابق
 */
function scorePair(n, toks, m, tol) {
  if (n === m) return 0;
  if (m.length >= 4 && n.includes(m)) return 1;
  if (m.length >= 3 && toks.includes(m)) return 1;
  if (n.length >= 4 && (' ' + m + ' ').includes(' ' + n + ' ')) return 2;
  let best = Infinity;
  if (n.length >= 4 && m.length >= 4) {
    const d = distance(n, m);
    if (d <= Math.min(tol(m.length), tol(n.length))) best = 3 + d;
  }
  for (const t of toks) {
    if (t.length >= 4 && m.length >= 4) {
      const d = distance(t, m);
      if (d <= Math.min(tol(m.length), tol(t.length)) && 3 + d < best) best = 3 + d;
    }
  }
  return best;
}

function prepCandidates(candidates, norm) {
  return candidates.map((c, index) => {
    const names = typeof c === 'string' ? [c] : [c.value, ...(c.aliases || [])];
    return { index, item: c, value: typeof c === 'string' ? c : c.value, keys: names.filter(Boolean).map(norm) };
  });
}

/**
 * يدوّر على أقرب عنصر للإجابة من قائمة.
 * candidates: نصوص، أو كائنات { value, aliases: [] }
 * يرجّع { value, item, index, score, exact } أو null
 */
export function findBest(query, candidates, options = {}) {
  const { tolerance = defaultTolerance, ignoreAlone = [], allowTies = false, normalizeOptions = {} } = options;
  const norm = s => normalize(s, { article: true, ...normalizeOptions });
  const tol = typeof tolerance === 'number' ? () => tolerance : tolerance;
  const n = norm(query);
  if ([...n].length < 2) return null;
  const generic = new Set(ignoreAlone.map(norm)).has(n);
  const toks = n.split(' ').filter(t => t.length >= 3);
  let best = null, bd = Infinity, tie = false;
  for (const c of prepCandidates(candidates, norm)) {
    for (const k of c.keys) {
      const d = scorePair(n, toks, k, tol);
      if (d < bd) { bd = d; best = c; tie = false; }
      else if (d === bd && best && c.index !== best.index && d < Infinity) tie = true;
    }
  }
  if (bd === Infinity) return null;
  if (generic && bd > 0) return null;
  if (bd > 0 && tie && !allowTies) return null;
  return { value: best.value, item: best.item, index: best.index, score: bd, exact: bd === 0 };
}

/** هل النصين نفس الشي مع التسامح في الإملاء؟ isMatch('مدرسة', 'مدرسه') === true */
export function isMatch(a, b, options = {}) {
  return findBest(a, [b], options) !== null;
}

/**
 * يصفّي قائمة حسب نص البحث ويرتّبها من الأقرب للأبعد.
 * search('الرياض', ['جدة', 'رياض', 'الرياضة'])
 */
export function search(query, candidates, options = {}) {
  const { tolerance = defaultTolerance, normalizeOptions = {}, limit = Infinity } = options;
  const norm = s => normalize(s, { article: true, ...normalizeOptions });
  const tol = typeof tolerance === 'number' ? () => tolerance : tolerance;
  const n = norm(query);
  if (!n) return [];
  const toks = n.split(' ').filter(t => t.length >= 3);
  const out = [];
  for (const c of prepCandidates(candidates, norm)) {
    let best = Infinity;
    for (const k of c.keys) {
      let d = scorePair(n, toks, k, tol);
      if (d === Infinity && k.startsWith(n)) d = 2;   // بداية الكلمة تكفي في البحث
      if (d < best) best = d;
    }
    if (best < Infinity) out.push({ value: c.value, item: c.item, index: c.index, score: best });
  }
  out.sort((a, b) => a.score - b.score || a.index - b.index);
  return out.slice(0, limit);
}

export default { normalize, removeDiacritics, removeTatweel, normalizeDigits, isArabic, distance, similarity, findBest, isMatch, search };
