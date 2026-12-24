// أمثلة الملف التعريفي (README) لازم تشتغل مثل ما هي مكتوبة
import 'package:arabic_match/arabic_match.dart';
import 'package:test/test.dart';

void main() {
  test('README', () {
    expect(normalize('قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦'),
        'قال مصطفي المدرسه 2026');
    expect(isMatch('مدرسه', 'مدرسة'), isTrue);
    expect(isMatch('برشلونا', 'برشلونة'), isTrue);
    expect(isMatch('قطر', 'قطن'), isFalse);
    expect(isMatch('ظابط', 'ضابط'), isTrue);
    expect(isMatch('hgvdhq', 'الرياض'), isTrue);
    expect(isMatch('بالرياض', 'الرياض'), isTrue);
    expect(fixKeyboard('hgvdhq'), 'الرياض');
    expect(toArabicDigits('عام 2026'), 'عام ٢٠٢٦');
    expect(
        findBest('امريكا', [
          const Candidate('الهند'),
          const Candidate('الولايات المتحدة', ['أمريكا'])
        ])!
            .value,
        'الولايات المتحدة');
    expect(searchIn('رياض', ['جدة', 'الرياض', 'الدمام']).map((m) => m.value),
        ['الرياض']);
    expect(isMatch('عبدالرحمن', 'عبد الرحمن', names: true), isTrue);
    expect(isMatch('محمد', 'محمود', names: true), isFalse);
    expect(isMatch('منير', 'منيرة', names: true), isFalse);
    expect(isSameName('Mohammed', 'محمد'), isTrue);
    expect(isSameName('Mo7amed', 'محمد'), isTrue);
    expect(isSameName('Hassan', 'حسين'), isFalse);
    expect(
        highlight('خُلِقْتَ طَلِيقًا كَطَيْفِ النَّسِيمِ', 'النسيم')
            .where((p) => p.match)
            .map((p) => p.text),
        ['النَّسِيمِ']);
    expect(highlightHTML('ذهبت إلى الرياض', 'الرياض'),
        'ذهبت إلى <mark>الرياض</mark>');
  });
}
