import 'package:arabic_match/arabic_match.dart';

void main() {
  print(normalize('أحْمَد')); // احمد
  print(isMatch('مدرسه', 'مدرسة')); // true
  print(isMatch('hgvdhq', 'الرياض')); // true
  print(searchIn(
      'رياض', ['جدة', 'الرياض', 'الدمام'])); // [Match(الرياض, score: 0)]
  print(isSameName('Mohammed', 'محمد')); // true
  print(highlightHTML(
      'ذهبت إلى الرياض', 'الرياض')); // ذهبت إلى <mark>الرياض</mark>
}
