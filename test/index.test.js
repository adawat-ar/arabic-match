import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalize, removeDiacritics, removeTatweel, normalizeDigits, isArabic, distance, similarity, findBest, isMatch, search } from '../src/index.js';

test('normalize: الهمزات والتاء المربوطة والألف المقصورة', () => {
  assert.equal(normalize('أحمد'), normalize('احمد'));
  assert.equal(normalize('إسلام'), 'اسلام');
  assert.equal(normalize('آمنة'), 'امنه');
  assert.equal(normalize('مدرسة'), normalize('مدرسه'));
  assert.equal(normalize('مصطفى'), normalize('مصطفي'));
  assert.equal(normalize('مسؤول'), 'مسوول');
  assert.equal(normalize('رئيس'), 'رييس');
});

test('normalize: التشكيل والتطويل', () => {
  assert.equal(normalize('مُحَمَّدٌ'), 'محمد');
  assert.equal(normalize('مـــرحـبا'), 'مرحبا');
  assert.equal(removeDiacritics('سَلامٌ'), 'سلام');
  assert.equal(removeTatweel('جـميـل'), 'جميل');
});

test('normalize: الأرقام والحروف الفارسية والرموز', () => {
  assert.equal(normalize('عام ٢٠٢٦'), 'عام 2026');
  assert.equal(normalizeDigits('۱۲۳'), '123');
  assert.equal(normalize('کتاب'), 'كتاب');
  assert.equal(normalize('  مرحبا،   يا   صديقي!! '), 'مرحبا يا صديقي');
  assert.equal(normalize('Hello'), 'hello');
});

test('normalize: الخيارات', () => {
  assert.equal(normalize('مدرسة', { taMarbuta: false }), 'مدرسة');
  assert.equal(normalize('الرياض'), 'الرياض');
  assert.equal(normalize('الرياض', { article: true }), 'رياض');
  assert.equal(normalize('ال'), 'ال');
  assert.equal(normalize(null), '');
});

test('isArabic', () => {
  assert.equal(isArabic('مرحبا'), true);
  assert.equal(isArabic('hello'), false);
});

test('distance و similarity', () => {
  assert.equal(distance('كتاب', 'كتاب'), 0);
  assert.equal(distance('كتاب', 'كتب'), 1);
  assert.equal(distance('', 'abc'), 3);
  assert.equal(similarity('أحمد', 'احمد'), 1);
  assert.ok(similarity('السعودية', 'السعوديه') === 1);
  assert.ok(similarity('جدة', 'الرياض') < 0.5);
});

test('isMatch: يتسامح مع الإملاء', () => {
  assert.ok(isMatch('مدرسه', 'مدرسة'));
  assert.ok(isMatch('الرياض', 'رياض'));
  assert.ok(isMatch('السعوديه', 'المملكة العربية السعودية'));
  assert.ok(isMatch('برشلونه', 'برشلونة'));
  assert.ok(isMatch('برشلونا', 'برشلونة'));     // خطأ حرف واحد
  assert.ok(!isMatch('جدة', 'الرياض'));
  assert.ok(!isMatch('قطر', 'قطن'));            // الكلمات القصيرة لازم تطابق بالضبط
});

const countries = [
  { value: 'الهند' },
  { value: 'الصين' },
  { value: 'الولايات المتحدة', aliases: ['أمريكا', 'امريكا'] },
  { value: 'إندونيسيا', aliases: ['اندونيسيا'] },
  { value: 'باكستان' },
];

test('findBest: يلقى العنصر الصحيح', () => {
  assert.equal(findBest('امريكا', countries).value, 'الولايات المتحدة');
  assert.equal(findBest('أندونيسيا', countries).value, 'إندونيسيا');
  assert.equal(findBest('الصّين', countries).value, 'الصين');
  assert.equal(findBest('باكستاان', countries).value, 'باكستان');
  assert.equal(findBest('البرازيل', countries), null);
  assert.equal(findBest('أ', countries), null);
});

test('findBest: الإجابة الغامضة ما تنحسب', () => {
  const items = ['ريال مدريد', 'ريال بيتيس'];
  assert.equal(findBest('ريال', items), null);
  assert.equal(findBest('ريال مدريد', items).value, 'ريال مدريد');
});

test('findBest: الكلمات العامة', () => {
  const items = ['مدينة الملك عبدالله', 'المدينة المنورة'];
  assert.equal(findBest('المدينة', items, { ignoreAlone: ['مدينة'] }), null);
});

test('findBest: درجة التطابق', () => {
  const r = findBest('الهند', countries);
  assert.equal(r.exact, true);
  assert.equal(r.score, 0);
  assert.equal(r.index, 0);
});

test('search: يرتب النتائج', () => {
  const r = search('رياض', ['جدة', 'الرياض', 'الدمام', 'رياضة']);
  assert.equal(r[0].value, 'الرياض');
  assert.ok(!r.some(x => x.value === 'جدة'));
  assert.equal(search('', ['جدة']).length, 0);
  assert.equal(search('دم', ['الدمام', 'جدة'])[0].value, 'الدمام');
});
