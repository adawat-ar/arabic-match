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

// ---------- الإصدار 0.2.0 ----------
import { fixKeyboard, areConfusable } from '../src/index.js';

test('fixKeyboard: إنجليزي ← عربي وعربي ← إنجليزي', () => {
  assert.equal(fixKeyboard('hgvdhq'), 'الرياض');
  assert.equal(fixKeyboard('lpl]'), 'محمد');
  assert.equal(fixKeyboard('ثةشهم'), 'email');
  assert.equal(fixKeyboard('لاشدنس'), 'ba]ks');
  assert.equal(fixKeyboard('hgvdhq', { to: 'en' }), 'hgvdhq');
  assert.equal(fixKeyboard(''), '');
});

test('المطابقة تفهم الكيبورد الغلط', () => {
  const r = findBest('hgvdhq', ['جدة', 'الرياض', 'الدمام']);
  assert.equal(r.value, 'الرياض');
  assert.equal(r.via, 'keyboard');
  assert.equal(r.exact, false);
  assert.equal(findBest('ثةشهم', ['email', 'phone']).value, 'email');
  assert.equal(search('[]m', ['جدة', 'الرياض'])[0].value, 'جدة');
  assert.equal(findBest('hgvdhq', ['الرياض'], { keyboard: false }), null);
});

test('الحروف اللي تتلخبط تنحسب نص خطأ', () => {
  assert.ok(areConfusable('ض', 'ظ'));
  assert.ok(!areConfusable('ر', 'ن'));
  assert.equal(distance('ضابط', 'ظابط', { confusable: true }), 0.5);
  assert.equal(distance('ضابط', 'ظابط'), 1);
  assert.ok(isMatch('ظابط', 'ضابط'));
  assert.ok(isMatch('زهب', 'ذهب'));          // كلمة قصيرة: حرف شبيه واحد مقبول
  assert.ok(isMatch('مصتشفى', 'مستشفى'));
  assert.ok(!isMatch('قطر', 'قطن'));          // حرف مو شبيه: مرفوض
  assert.ok(!isMatch('سلام', 'ثلاث'));
});

test('الأسماء المركّبة', () => {
  assert.equal(findBest('عبدالله', ['عبد الله']).score, 0);
  assert.equal(findBest('عبد الرحمن', ['عبدالرحمن']).score, 0);
  assert.equal(findBest('ابومحمد', ['أبو محمد']).score, 0);
  assert.equal(findBest('ابو الحسن', ['أبوالحسن']).score, 0);
  assert.equal(normalize('عبد الله', { article: true }), 'عبد الله');
});

test('الحروف قبل "ال"', () => {
  assert.equal(findBest('بالرياض', ['جدة', 'الرياض']).value, 'الرياض');
  assert.equal(findBest('للمدرسة', ['المدرسة']).value, 'المدرسة');
  assert.equal(findBest('والدمام', ['الدمام', 'جدة']).value, 'الدمام');
  assert.ok(!isMatch('بالون', 'ون'));         // ما نقص من الكلمات العادية
});

test('إبقاء التشكيل ما يقطّع الكلمة', () => {
  assert.equal(normalize('مُحَمَّدٌ', { diacritics: false }), 'مُحَمَّدٌ');
  assert.equal(normalize('مُحَمَّدٌ!', { diacritics: false }), 'مُحَمَّدٌ');
});

// ---------- الإصدار 0.3.0 ----------
import { highlight, highlightHTML } from '../src/index.js';
const marked = (t, q) => highlight(t, q).map(p => (p.match ? '[' + p.text + ']' : p.text)).join('');

test('highlight: يظلل في النص المشكّل ويحافظ على التشكيل', () => {
  const v = 'الخَيْلُ وَاللّيْلُ وَالقَلَمُ';
  assert.equal(marked(v, 'الليل'), 'الخَيْلُ وَ[اللّيْلُ] وَالقَلَمُ');
  assert.equal(marked(v, 'القلم'), 'الخَيْلُ وَاللّيْلُ وَ[القَلَمُ]');
  assert.equal(highlight(v, 'الليل').map(p => p.text).join(''), v);   // النص الأصلي ما تغيّر
});

test('highlight: أكثر من كلمة، وأكثر من مكان', () => {
  assert.equal(marked('السيفُ والرمحُ والقلم', 'السيف والرمح'), '[السيفُ والرمحُ] والقلم');
  assert.equal(marked('الرياض، الرياضُ جميلة', 'رياض'), 'ال[رياض]، ال[رياضُ] جميلة');
});

test('highlight: تقريبي', () => {
  assert.equal(marked('ذهب الضابط', 'ظابط'), 'ذهب [الضابط]');
  assert.equal(highlight('ذهب الضابط', 'ظابط', { fuzzy: false }).length, 1);
  assert.equal(marked('ذهبت إلى المدرسة', 'قطار'), 'ذهبت إلى المدرسة');
});

test('highlight: حالات خاصة', () => {
  assert.deepEqual(highlight('', 'x'), []);
  assert.deepEqual(highlight('نص', ''), [{ text: 'نص', match: false }]);
  assert.equal(highlightHTML('<b>مدرسة</b>', 'مدرسه'), '&lt;b&gt;<mark>مدرسة</mark>&lt;/b&gt;');
  assert.equal(highlightHTML('مدرسة', 'مدرسة', { tag: 'strong' }), '<strong>مدرسة</strong>');
});

// ---------- الإصدار 0.3.1 ----------
test('"ال" اللي هي جزء من الكلمة', () => {
  assert.equal(normalize('ألمانيا', { article: true }), 'المانيا');   // بالهمزة: مو أداة تعريف
  assert.equal(normalize('المانيا', { article: true }), 'المانيا');   // بدون همزة: من القائمة
  assert.equal(normalize('ألف', { article: true }), 'الف');
  assert.equal(normalize('الرياض', { article: true }), 'رياض');
  assert.equal(normalize('الكمبيوتر', { article: true, keepAl: ['الكمبيوتر'] }), 'الكمبيوتر');
  assert.ok(isMatch('المانيا', 'ألمانيا'));
  assert.ok(isMatch('المانيه', 'ألمانيا'));
  assert.ok(!isMatch('مانيا', 'ألمانيا'));
  assert.ok(!isMatch('مانيا', 'المانيا'));
  assert.ok(!isMatch('الليل', 'الخيل'));
  assert.ok(isMatch('رياض', 'الرياض'));
});

test('الحروف قبل الكلمة بدون "ال": مطفية افتراضياً', () => {
  assert.ok(!isMatch('وردة', 'رده'));          // الواو من أصل الكلمة
  assert.ok(!isMatch('وزير', 'زير'));
  assert.ok(!isMatch('وجدة', 'جدة'));
  assert.equal(findBest('وجدة', ['جدة', 'الرياض'], { conjunctions: true }).value, 'جدة');
  assert.equal(findBest('بجدة', ['جدة', 'الرياض'], { conjunctions: true }).via, 'prefix');
  assert.equal(findBest('وردة', ['وردة', 'ردة'], { conjunctions: true }).value, 'وردة');
  assert.ok(isMatch('والرياض', 'الرياض'));     // مع "ال" تبقى تشتغل
  assert.equal(marked('زرت الرياض وجدة', 'جدة'), 'زرت الرياض و[جدة]');   // والتظليل يلقاها
});

test('الهمزة في آخر الكلمة', () => {
  assert.ok(isMatch('سما', 'سماء'));
  assert.ok(isMatch('ابنا', 'أبناء'));
  assert.equal(distance('سما', 'سماء', { confusable: true }), 0.5);
  assert.ok(!isMatch('ما', 'ماء'));   // الكلمات القصيرة جداً لازم تطابق بالضبط
});

// ---------- الإصدار 0.4.0 ----------
import { toArabicDigits } from '../src/index.js';

test('toArabicDigits: الأرقام الغربية ← العربية', () => {
  assert.equal(toArabicDigits('عام 2026'), 'عام ٢٠٢٦');
  assert.equal(toArabicDigits('2026', { persian: true }), '۲۰۲۶');
  assert.equal(toArabicDigits('3.5 و 1,000'), '٣.٥ و ١,٠٠٠');
  assert.equal(toArabicDigits('3.5 و 1,000', { separators: true }), '٣٫٥ و ١٬٠٠٠');
  assert.equal(toArabicDigits('نص بدون أرقام'), 'نص بدون أرقام');
  assert.equal(toArabicDigits(null), '');
});

test('الذهاب والرجوع بين الأرقام', () => {
  assert.equal(normalizeDigits(toArabicDigits('3.5 1,000', { separators: true })), '3.5 1,000');
  assert.equal(normalizeDigits('٢٠٢٦'), '2026');
});

// ---------- الإصدار 0.5.0 ----------
test('وضع الأسماء: يرفض الأسماء المتقاربة', () => {
  const N = { names: true };
  for (const [a, b] of [['حسن', 'حسين'], ['محمد', 'محمود'], ['منير', 'منيرة'], ['عبد الرحمن', 'عبد الرحيم'],
    ['عبد الله', 'عبد الإله'], ['احمد محمد علي', 'احمد محمود علي'], ['سعد', 'سعيد'], ['خالد', 'خلود']]) {
    assert.ok(!isMatch(a, b, N), `${a} ≠ ${b}`);
  }
});

test('وضع الأسماء: يقبل اختلافات الكتابة', () => {
  const N = { names: true };
  for (const [a, b] of [['احمد', 'أحمد'], ['فاطمه', 'فاطمة'], ['يحيي', 'يحيى'], ['عبدالرحمن', 'عبد الرحمن'],
    ['ظافر', 'ضافر'], ['اسامه', 'أسامة'], ['ابوبكر', 'أبو بكر'], ['مُحَمَّد', 'محمد'], ['ذكريا', 'زكريا'], ['هيفا', 'هيفاء']]) {
    assert.ok(isMatch(a, b, N), `${a} = ${b}`);
  }
  assert.equal(findBest('محمد علي', ['محمد'], N).score, 1);
});

test('وضع الأسماء ما يأثر على الوضع العادي', () => {
  assert.ok(isMatch('برشلونا', 'برشلونة'));
  assert.ok(!isMatch('برشلونا', 'برشلونة', { names: true }));
  assert.equal(distance('محمد', 'محمود', { names: true }) >= 10, true);
});

test('highlight: الإيموجي قبل الكلمة ما يزحلق التظليل', () => {
  assert.equal(marked('🎉 وصلت الرياض اليوم', 'الرياض'), '🎉 وصلت [الرياض] اليوم');
  assert.equal(marked('😀😀 ذهب الضابط 👮 مع الضابط', 'الضابط'), '😀😀 ذهب [الضابط] 👮 مع [الضابط]');
  assert.equal(marked('👨‍👩‍👧 عائلة أحمد 🇸🇦', 'احمد'), '👨‍👩‍👧 عائلة [أحمد] 🇸🇦');
  assert.equal(marked('مبروك 🎉 لكم', '🎉'), 'مبروك [🎉] لكم');
});

// ---------- الإصدار 0.6.0 ----------
import { translitDistance, isSameName } from '../src/index.js';

test('الأسماء بين العربي واللاتيني: نفس الاسم', () => {
  for (const [l, a] of [['Mohammed', 'محمد'], ['Muhammad', 'محمد'], ['Mo7amed', 'محمد'], ['Abdulrahman', 'عبد الرحمن'],
    ['Abdurrahman', 'عبدالرحمن'], ['Abd al-Rahman', 'عبد الرحمن'], ['Fatima', 'فاطمة'], ['Hussein', 'حسين'], ['Hassan', 'حسن'],
    ['Khaled', 'خالد'], ['Omar', 'عمر'], ['Ali', 'علي'], ['Saad', 'سعد'], ['Saeed', 'سعيد'], ['Faisal', 'فيصل'], ['Noura', 'نورة'],
    ['Abdullah', 'عبد الله'], ['Abdulaziz', 'عبد العزيز'], ['Mustafa', 'مصطفى'], ['Yahya', 'يحيى'], ['Ismail', 'إسماعيل'],
    ['Othman', 'عثمان'], ['Gamal', 'جمال'], ['Mohammed Al-Khatib', 'محمد الخطيب'], ['Saad Alshamrani', 'سعد الشمراني']]) {
    assert.ok(isSameName(l, a), `${l} = ${a} (${translitDistance(l, a)})`);
  }
});

test('الأسماء بين العربي واللاتيني: أسماء مختلفة', () => {
  for (const [l, a] of [['Hassan', 'حسين'], ['Hussein', 'حسن'], ['Munir', 'منيرة'], ['Mahmoud', 'محمد'], ['Mohamed', 'محمود'],
    ['Saad', 'سعيد'], ['Khalid', 'خلود'], ['Ali', 'عالي'], ['Abdulrahman', 'عبد الرحيم'], ['Ahmed', 'محمد'], ['Omar', 'عامر'], ['Sami', 'سامية']]) {
    assert.ok(!isSameName(l, a), `${l} ≠ ${a} (${translitDistance(l, a)})`);
  }
});

test('وضع الأسماء يطابق بين العربي واللاتيني', () => {
  const N = { names: true };
  assert.ok(isMatch('Mohammed', 'محمد', N));
  assert.ok(isMatch('محمد', 'Mohammed', N));
  assert.ok(!isMatch('Mohammed', 'محمد'));   // بس في وضع الأسماء
  const r = findBest('Abdulrahman', ['عبد الرحيم', 'عبد الرحمن'], N);
  assert.equal(r.value, 'عبد الرحمن');
  assert.equal(r.via, 'transliteration');
  assert.deepEqual(search('Khalid', ['خلود', 'خالد', 'خليل'], N).map(x => x.value), ['خالد']);
});
