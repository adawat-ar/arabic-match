// يسجّل كل استدعاء في اختبارات جافاسكربت ونتيجته، عشان نسخة Dart تتأكد إنها تطلع نفس النتائج بالضبط
// التشغيل: node scripts/dart-vectors.mjs  ← يكتب dart/test/vectors.json
import * as M from '../src/index.js';
import fs from 'fs';
import path from 'path';
import { fileURLToPath, pathToFileURL } from 'url';

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const calls = [];
const clean = v => JSON.parse(JSON.stringify(v, (k, x) => (x === Infinity ? 'Infinity' : x)));
const rec = {};
for (const [k, f] of Object.entries(M)) {
  if (typeof f !== 'function') { rec[k] = f; continue; }
  rec[k] = (...args) => {
    const r = f(...args);
    if (!args.some(a => typeof a === 'function' || (a && typeof a === 'object' && Object.values(a).some(x => typeof x === 'function'))))
      calls.push([k, clean(args.map(a => (a === undefined ? null : a))), clean(r ?? null)]);
    return r;
  };
}
globalThis.__AM = rec;

// نشغّل ملف الاختبارات نفسه بس على النسخة المسجِّلة
let src = fs.readFileSync(path.join(root, 'test/index.test.js'), 'utf8')
  .replace(/import \{([^}]*)\} from '\.\.\/src\/index\.js';/g, 'const {$1} = globalThis.__AM;')
  .replace(/import \{ test \} from 'node:test';/, 'const test = (n, f) => f();')
  .replace(/import assert from 'node:assert\/strict';/, "const assert = { equal(){}, ok(){}, deepEqual(){}, notEqual(){}, throws(){} };");
const tmp = path.join(root, 'scripts/.vectors-test.tmp.mjs');
fs.writeFileSync(tmp, src);
await import(pathToFileURL(tmp).href);
fs.unlinkSync(tmp);

// حالات واقعية إضافية: أخطاء إملائية، همزات، كيبورد غلط، حروف قبل الكلمة
const W = ['الرياض', 'جدة', 'مكة المكرمة', 'المدينة المنورة', 'الدمام', 'أبها', 'تبوك', 'ألمانيا', 'محمد', 'أحمد', 'عبدالله', 'عبد الرحمن', 'أبو محمد', 'فاطمة', 'عائشة', 'مسؤول', 'سماء', 'مدرسة', 'الليل', 'الخيل', 'وردة', 'بحر', 'القهوة', 'ظرف', 'ضابط', 'مستشفى', 'كرة القدم', 'الهلال', 'سيارة', 'إلى', 'ذهب', 'زهرة', 'منير', 'منيرة', 'حسن', 'حسين', 'محمود'];
let seed = 7; const rnd = n => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n; };
const kb = M.fixKeyboard;
const mut = w => { const c = [...w]; switch (rnd(6)) {
  case 0: if (c.length > 3) c.splice(rnd(c.length), 1); return c.join('');
  case 1: c.splice(rnd(c.length + 1), 0, 'ابتهوي'[rnd(6)]); return c.join('');
  case 2: c[rnd(c.length)] = 'ضظذزدثسصطتقغحه'[rnd(14)]; return c.join('');
  case 3: return ['و', 'ب', 'بال', 'وال', 'لل'][rnd(5)] + w;
  case 4: return kb(w, { to: 'en' });
  default: return w.replace(/ة/g, 'ه').replace(/[أإ]/g, 'ا').replace(/ى/g, 'ي'); } };
const L = ['Mohammed', 'Muhammad', 'Mo7amed', 'Ahmad', 'Abdurrahman', 'Abdullah', 'Fatima', 'Aisha', 'Hassan', 'Hussein', 'Munir', 'Munira', 'Riyadh', 'Jeddah'];
for (let i = 0; i < 400; i++) {
  const w = W[rnd(W.length)], q = rnd(7) ? mut(w) : W[rnd(W.length)];
  const c = [...new Set([w, ...Array.from({ length: 6 }, () => W[rnd(W.length)])])];
  rec.findBest(q, c); rec.search(q, c); rec.isMatch(q, w); rec.similarity(q, w);
  if (i % 4 === 0) { rec.findBest(q, c, { names: true }); rec.isMatch(q, w, { conjunctions: true }); }
  if (i % 3 === 0) { const l = L[rnd(L.length)]; rec.translitDistance(l, w); rec.isSameName(l, w); rec.findBest(l, c, { names: true }); }
  if (i % 5 === 0) rec.highlight('ذهبت إلى ' + w + ' مع ' + W[rnd(W.length)] + '، والْحَمْدُ لِلَّهِ', q);
}
for (const t of ['مُحَمَّد', 'الـــرياض', 'گل', '٢٠٢٦ م', 'Hello, World!', '  عبد   الله ', 'المانيا', 'الف', 'سعر ٣٫٥ و ١٬٠٠٠']) {
  rec.normalize(t); rec.normalize(t, { article: true }); rec.fixKeyboard(t); rec.normalizeDigits(t); rec.removeDiacritics(t); rec.isArabic(t);
}
for (const t of ['2026', '3.5 و 1,000', 'رقم 12']) { rec.toArabicDigits(t); rec.toArabicDigits(t, { separators: true }); rec.toArabicDigits(t, { persian: true }); }

fs.mkdirSync(path.join(root, 'dart/test'), { recursive: true });
fs.writeFileSync(path.join(root, 'dart/test/vectors.json'), JSON.stringify(calls));
console.log('vectors:', calls.length, [...new Set(calls.map(c => c[0]))].join(', '));
