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

// ---------- الإصدار 0.7.0: حالات واقعية ----------
const pairs = s => s.replace(/\n/g, '').split(',').map(x => x.split('|'));

const SAME = pairs(`Al Sayed|السيد,Sayed|سيد,Alsayyed|السيد,Al-Sayyid|السيد,Sayyid|سيد,Tayyib|طيب,Al Tayyar|الطيار,Mahmud|محمود,
Mahmoud|محمود,Tariq|طارق,Ishaq|إسحاق,Al Salem|السالم,Al Zahrani|الزهراني,Alzahrani|الزهراني,
Az-Zahrani|الزهراني,Al Ghamdi|الغامدي,Al Shehri|الشهري,Ash-Shehri|الشهري,Al Otaibi|العتيبي,Al Harbi|الحربي,
Alshamrani|الشمراني,Al Dossary|الدوسري,Aldosari|الدوسري,Khaled|خالد,Yousef|يوسف,Yusuf|يوسف,Yousuf|يوسف,
Yunus|يونس,Younus|يونس,Abdulaziz|عبدالعزيز,Abdul Aziz|عبد العزيز,Abdelaziz|عبدالعزيز,Noura|نورة,Nora|نورة,
Turki|تركي,Bandar|بندر,Mishal|مشعل,Nawaf|نواف,Al Mutairi|المطيري,Al Qahtani|القحطاني,Alqahtani|القحطاني,
Qahtani|القحطاني,Reem|ريم,Mashael|مشاعل,Thamer|ثامر,Hessa|حصة,Ghada|غادة,Abdullah|عبدالله,Abdullah|عبد الله,
Abdallah|عبدالله,Abdulrahman|عبدالرحمن,Abdurrahman|عبد الرحمن,Abdul Rahman|عبدالرحمن,Ziyad|زياد,Ziad|زياد,
Zaid|زيد,Zayed|زايد,Riyadh|الرياض,Ar Riyadh|الرياض,Fathi|فتحي,Medhat|مدحت,Adham|أدهم,Masoud|مسعود,Masud|مسعود,
Dawood|داود,Dawud|داود,Saud|سعود,Mansour|منصور,Mansur|منصور,Khalid Al Shammari|خالد الشمري,
Mohammed Abdullah Al Harbi|محمد عبدالله الحربي,Fatimah|فاطمة,Sarah|سارة,Sara|سارة,Huda|هدى,Mona|منى,Muna|منى,
Maha|مها,Taha|طه,Nuha|نهى,Shahad|شهد,Fahd|فهد,Fahad|فهد,Badr|بدر,Bader|بدر,Sultan|سلطان,Faisal|فيصل,
Feisal|فيصل,Hamza|حمزة,Osama|أسامة,Usama|أسامة,Othman|عثمان,Uthman|عثمان,Umar|عمر,Omar|عمر,Ayoub|أيوب,
Ayub|أيوب,Yaqub|يعقوب,Yaqoub|يعقوب,Haroun|هارون,Harun|هارون,Marwan|مروان,Mazin|مازن,Mazen|مازن,Suleiman|سليمان,
Sulaiman|سليمان,Ibrahim|إبراهيم,Ismail|إسماعيل,Abu Bakr|أبو بكر,Abubakr|أبوبكر,Umm Kulthum|أم كلثوم,Shaikh|شيخ,
Al Sheikh|الشيخ,Al Khaldi|الخالدي,Al Anazi|العنزي,Al Enezi|العنزي,Al Juhani|الجهني,Al Balawi|البلوي,
Al Asmari|الأسمري,Al Amri|العمري,Asma|أسماء,Hanan|حنان,Abeer|عبير,Maryam|مريم,Mariam|مريم,Khadija|خديجة,
Khadijah|خديجة,Aisha|عائشة,Ayesha|عائشة,Aljohara|الجوهرة,Lulwa|لولوة,Latifa|لطيفة,Munira|منيرة,Hamoud|حمود,
Hamud|حمود,Hammoud|حمود,Tawfiq|توفيق,Rayan|ريان,Rayyan|ريان,Layan|ليان,Bayan|بيان,Eyad|إياد,Iyad|إياد,
Fayez|فايز,Fawaz|فواز,Fawwaz|فواز,Yahya|يحيى,Yehia|يحيى,Mustafa|مصطفى,Mostafa|مصطفى,Musa|موسى,Isa|عيسى,
Eissa|عيسى,Al Shareef|الشريف,Al Sharif|الشريف,Nasser|ناصر,Anas|أنس,Muath|معاذ,Moath|معاذ,Muadh|معاذ,Hatem|حاتم,
Hathal|هذال,Dhafer|ظافر,Thafer|ظافر,Mishari|مشاري,Meshari|مشاري,Abdulmohsen|عبدالمحسن,Abdulmajeed|عبدالمجيد,
Abdulkarim|عبدالكريم,Mohsen|محسن,Muhsin|محسن,Duaa|دعاء,Doaa|دعاء,Alaa|علاء,Bahaa|بهاء,Raed|رائد,Wael|وائل,
Nael|نائل,Rafea|رافع,Manea|مانع,Saleh|صالح,Salih|صالح,Adel|عادل,Adil|عادل,Amer|عامر,Amir|أمير,Ameer|أمير,
Asem|عاصم,Atef|عاطف,Aref|عارف,Abed|عابد,Ayed|عايد,Ayedh|عايض,Eid|عيد,Eida|عيدة,Odeh|عودة,Awad|عوض,Awadh|عوض,
Aida|عايدة,Amina|أمينة,Aminah|أمينة,Amna|آمنة,Asia|آسيا,Adam|آدم,Emad|عماد,Imad|عماد,Essam|عصام,Esam|عصام,
Ihab|إيهاب,Ehab|إيهاب,Iman|إيمان,Eman|إيمان,Islam|إسلام,Israa|إسراء,Isra|إسراء,Esraa|إسراء,Afnan|أفنان,
Ashwaq|أشواق,Amjad|أمجد,Ayman|أيمن,Aymen|أيمن,Anwar|أنور,Asaad|أسعد,Ashraf|أشرف,Akram|أكرم,Areej|أريج,
Arwa|أروى,Hind|هند,Haya|هيا,Haifa|هيفاء,Hayfa|هيفاء,Heba|هبة,Hiba|هبة,Hisham|هشام,Hesham|هشام,Hosam|حسام,
Hussam|حسام,Husam|حسام,Jaber|جابر,Jabir|جابر,Jasem|جاسم,Jassim|جاسم,Jawad|جواد,Jood|جود,Joud|جود,Joory|جوري,
Kareem|كريم,Karim|كريم,Kamal|كمال,Kholoud|خلود,Khulood|خلود,Khulud|خلود,Lama|لمى,Lina|لينا,Leena|لينا,
Lamia|لمياء,Lamya|لمياء,Loay|لؤي,Louay|لؤي,Maan|معن,Mahdi|مهدي,Mehdi|مهدي,Malak|ملاك,Malik|مالك,Malek|مالك,
Manal|منال,Manar|منار,Marzouq|مرزوق,Marzuq|مرزوق,Mashhour|مشهور,Mubarak|مبارك,Mobarak|مبارك,Muhannad|مهند,
Mohannad|مهند,Mohanad|مهند,Murad|مراد,Mutlaq|مطلق,Mutaz|معتز,Moataz|معتز,Nabil|نبيل,Nabeel|نبيل,Nada|ندى,
Nadia|نادية,Naif|نايف,Nayef|نايف,Najla|نجلاء,Najlaa|نجلاء,Nouf|نوف,Nizar|نزار,Obaid|عبيد,Obeid|عبيد,Ubaid|عبيد,
Qasim|قاسم,Qassem|قاسم,Kassem|قاسم,Rabab|رباب,Rahaf|رهف,Rakan|راكان,Rami|رامي,Rana|رنا,Rania|رانيا,Rasha|رشا,
Rashid|رشيد,Rasheed|رشيد,Raghad|رغد,Razan|رزان,Ridha|رضا,Reda|رضا,Rima|ريما,Ruba|ربى,Saad|سعد,Saeed|سعيد,
Said|سعيد,Safa|صفاء,Sahar|سحر,Salma|سلمى,Salman|سلمان,Salwa|سلوى,Samar|سمر,Sameer|سمير,Samir|سمير,Samira|سميرة,
Shaima|شيماء,Shaimaa|شيماء,Shahd|شهد,Sharifa|شريفة,Shoaib|شعيب,Shuaib|شعيب,Suad|سعاد,Souad|سعاد,Suhail|سهيل,
Sohail|سهيل,Tahani|تهاني,Talal|طلال,Tala|تالا,Walid|وليد,Waleed|وليد,Wafa|وفاء,Wafaa|وفاء,Yaser|ياسر,
Yasser|ياسر,Yasir|ياسر,Yazid|يزيد,Yazeed|يزيد,Zainab|زينب,Zaynab|زينب,Zeinab|زينب,Zakaria|زكريا,Zakariya|زكريا,
Zahra|زهراء,Zuhair|زهير,Zuhayr|زهير,Al Ahmadi|الأحمدي,Al Ansari|الأنصاري,Al Ayed|العايد,Al Rashidi|الرشيدي,
Al Rasheedi|الرشيدي,Ar-Rashidi|الرشيدي,Al Subaie|السبيعي,Al Shahrani|الشهراني,Al Tamimi|التميمي,Al Yami|اليامي,
Al Zaidi|الزيدي,Al Ruwaili|الرويلي,Al Hazmi|الحازمي,Al Maliki|المالكي,Al Saadi|السعدي,Al Omari|العمري,
Al Jaber|الجابر,Al Saud|آل سعود,Al Faisal|الفيصل,Al Hassan|الحسن,Al Hussain|الحسين,Noor|نور,Nour|نور,Nur|نور,
Nur Al Din|نور الدين,Noureddine|نور الدين,Saif Al Din|سيف الدين,Hamzah|حمزة,Talha|طلحة,Usamah|أسامة,
Khalifa|خليفة,Khalifah|خليفة,Qutaibah|قتيبة,Muawiyah|معاوية,Bilal|بلال,Belal|بلال,Bassam|بسام,Basma|بسمة,
Budur|بدور,Dalal|دلال,Dalia|داليا,Dana|دانة,Deema|ديمة,Dima|ديمة,Dina|دينا,Fadi|فادي,Fadel|فاضل,Fahda|فهدة,
Farah|فرح,Farid|فريد,Fareed|فريد,Fatin|فاتن,Fawzi|فوزي,Fuad|فؤاد,Fouad|فؤاد,Ghalib|غالب,Ghanem|غانم,Ghazi|غازي,
Habib|حبيب,Hadeel|هديل,Hadi|هادي,Haitham|هيثم,Hakim|حكيم,Hala|هالة,Haneen|حنين,Haneef|حنيف,
Fatimah Ali|فاطمة علي,Adel Al Harbi|عادل الحربي,Mohammed Ahmed Al Zahrani|محمد أحمد الزهراني,
Abdullah bin Fahad Al Otaibi|عبدالله بن فهد العتيبي,Abdur Rahman Al Sudais|عبدالرحمن السديس,
Noura Bint Abdulaziz|نورة بنت عبدالعزيز,Sarah Al-Qahtani|سارة القحطاني,
Khalid Ibrahim Al-Dossary|خالد إبراهيم الدوسري,Mahmoud Hassan|محمود حسن,Yusuf Al Shehri|يوسف الشهري,
Aisha Al Ghamdi|عائشة الغامدي,Omar Abdul Aziz|عمر عبدالعزيز,Saleh Al Fawzan|صالح الفوزان,
Turki Al Sheikh|تركي آل الشيخ,Nasser Al Shamrani|ناصر الشمراني,Hind Al Mutairi|هند المطيري,
Abu Bakr Al Siddiq|أبو بكر الصديق,Salman Al Farsi|سلمان الفارسي,Noor Al Huda|نور الهدى,
Badr Ash-Shammari|بدر الشمري,Ziyad Al Johani|زياد الجهني,Isa Al Hazmi|عيسى الحازمي,
Hamzah Yahya Asiri|حمزة يحيى عسيري,Tariq Al Subaie|طارق السبيعي,Mariam Al Anazi|مريم العنزي,
Saud Al Faisal|سعود الفيصل,Majed Al Enazi|ماجد العنزي,Reem Abdullah|ريم عبدالله,Wael Al Juhani|وائل الجهني,
Hussain Al Yami|حسين اليامي`);
SAME.push(['Fatima', 'فاطمه'], ['Noura', 'نوره'], ['Abdulla', 'عبدالله'], ['Abdalla', 'عبد الله'], ['Ismael', 'إسماعيل'], ['Saed', 'سعيد'], ['Abdou Khalik', 'عبد الخالق'], ['Abdoukhalik', 'عبدالخالق'], ['Abdul Hakem', 'عبد الحكيم'], ['Abdou Hafiz Ali', 'عبدالحفيظ علي']);

const OTHER = pairs(`Ahmed|الحميد,Mahmud|محمد,Mahmoud|محمد,Ziyad|زيد,Al Hai|العلي,Mohammed|محمود,Hassan|حسين,Hussein|حسن,
Munir|منيرة,Ali|عالي,Saad|سعيد,Khalid|خلود,Omar|عامر,Sami|سامية,Hamad|حمود,Hamoud|حمد,Fahad|فهيد,Saad|سعود,
Saud|سعد,Nasser|منصور,Salem|سليم,Saleem|سالم,Rashed|رشود,Majed|مجدي,Ahmed|حامد,Ahmed|محمد,Hamid|أحمد,
Abdulrahman|عبدالرحيم,Abdulaziz|عبدالله,Masoud|مسعد,Dawood|داد,Khaled|خليل,Yasser|يسرى,Amer|أمير,Hani|هاني م,
Fares|فارسي,Al Harbi|الحارثي,Al Shehri|الشهراني,Al Amri|العامري,Al Otaibi|العتيق,Al Ghamdi|الغانم,Turki|تركية,
Abdullah|عبيدالله,Riyad|رياضي,Jamal|جميل,Jameel|جمال,Kamal|كميل,Bandar|بدر,Badr|بندر,Sara|سارية,Reem|رام,
Hamed|محمد,Adel|عدلي,Adel|عديل,Amira|أمير,Amir|أميرة,Amina|أمين,Amin|أمينة,Nabil|نبيلة,Samer|سمير,Samir|سميرة,
Karima|كريم,Karam|كريم,Hadi|هدى,Huda|هادي,Rami|ريم,Rima|رامي,Rana|رانيا,Nada|نادية,Nadia|ندى,Salma|سالم,
Salman|سليمان,Salman|سالم,Sulaiman|سلمان,Saif|يوسف,Talal|طلحة,Waleed|خالد,Yazid|زايد,Zaid|يزيد,Zahra|زاهر,
Zuhair|زاهر,Malik|ملاك,Rashid|رشدي,Rasha|رشيد,Mubarak|مبروك,Muhannad|محمد,Muhammad|مهند,Fahda|فهد,Fahad|فهدة,
Hala|هلال,Hilal|هالة,Nayef|نواف,Nawaf|نايف,Noura|نور,Nour|نورة,Noor|نوير,Hisham|هاشم,Hashem|هشام,Hossam|حسن,
Hassan|حسام,Al Rashidi|الراشد,Al Hassan|الحسين,Al Omari|العمر,Obaid|عبد,Fadel|فضيل,Ghanem|غنام,Hamza|حمد,
Bader|بدرية,Badria|بدر,Lina|لين,Layan|ليلى,Laila|ليان,Mona|أمينة,Khalifa|خليف,Bilal|بلبل,Tariq|طارقي,
Turki|طريق,Eid|عايد,Mahmud Ali|محمد علي,Ahmed Ali|حميد علي,Mohammed Saad|محمد سعيد,Mohammed Saad|محمود سعد,
Hassan Al Harbi|حسين الحربي,Ali Al Maliki|علي الملك,Salem Al Shehri|سليم الشهري,Saud Al Harbi|سعد الحربي,
Fahad Al Otaibi|فهد العتيق,Nadia Saleh|ندى صالح,Khalid Al Omari|خالد العمر,Noura Al Saad|نور السعد,
Abdulaziz Fahad|عبدالعزيز فيصل,Abdulrahman Saad|عبدالرحيم سعد,Ziyad Tariq|زيد طارق,Munir Ahmed|منيرة أحمد,
Amira Hassan|أمير حسن,Mohammed Ahmed|أحمد محمد,Sara Ali|سمر علي,Khaled Nasser|خالد منصور`);

test('أسماء شائعة: الكتابات الصحيحة تنقبل', () => {
  for (const [l, a] of SAME) assert.ok(isMatch(l, a, { names: true }), `${l} = ${a} (${translitDistance(l, a)})`);
});

test('أسماء متقاربة: ما تنخلط', () => {
  for (const [l, a] of OTHER) assert.ok(!isMatch(l, a, { names: true }), `${l} ≠ ${a} (${translitDistance(l, a)})`);
});

const PLACES = ['الرياض', 'جدة', 'مكة المكرمة', 'المدينة المنورة', 'الدمام', 'الخبر', 'الظهران', 'الجبيل', 'القطيف', 'الأحساء', 'حفر الباطن', 'الطائف', 'تبوك',
  'بريدة', 'عنيزة', 'حائل', 'أبها', 'خميس مشيط', 'نجران', 'جازان', 'الباحة', 'عرعر', 'سكاكا', 'ينبع', 'رأس تنورة', 'القنفذة', 'بيشة', 'الدوادمي', 'المجمعة',
  'الأمير سلطان', 'مطار الأمير سلطان بن عبدالعزيز', 'قيال', 'الزلفي', 'شقراء', 'وادي الدواسر'];

test('أخطاء كتابة شائعة: المكان الصحيح أول نتيجة', () => {
  for (const [q, place] of pairs(`الرايض|الرياض,الرياضض|الرياض,الريضا|الرياض,الدمما|الدمام,الدماام|الدمام,جددة|جدة,جدهه|جدة,الجيبل|الجبيل,الجبييل|الجبيل,الضهران|الظهران,
القطيق|القطيف,الاحسا|الأحساء,الطايف|الطائف,تبوكك|تبوك,تبةك|تبوك,بريده|بريدة,بريةد|بريدة,عنيزه|عنيزة,حايل|حائل,ابهاا|أبها,خميس مشييط|خميس مشيط,نجرن|نجران,
جيزان|جازان,الباحه|الباحة,عرعرر|عرعر,راس تنوره|رأس تنورة,القنفده|القنفذة,بيشه|بيشة,قال|قيال,شقرا|شقراء,وادي الدواسير|وادي الدواسر,المدينه المنوره|المدينة المنورة,
مطار الامير سلطان بن عبدالعزيزز|مطار الأمير سلطان بن عبدالعزيز,بالرياض|الرياض,hgvdhq|الرياض`)) {
    assert.equal(search(q, PLACES)[0]?.value, place, q);
  }
});

test('distance: حرف مكرر وتبديل حرفين', () => {
  assert.equal(distance('الرايض', 'الرياض'), 2);
  assert.equal(distance('الرايض', 'الرياض', { confusable: true }), 1);
  assert.equal(distance('جددة', 'جدة', { confusable: true }), 0.5);
  assert.equal(distance('محممد', 'محمد', { names: true }), 10);   // الأسماء ما نتساهل فيها
  assert.ok(!isMatch('قطر', 'قطن'));
});
