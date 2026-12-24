# arabic_match

Arabic search and text matching that works the way people actually type. For Dart and Flutter, with no dependencies.

People write the same Arabic word in many ways: with or without hamza, with taa marbuta or haa, with or without diacritics. Comparing the strings directly misses all of them. `arabic_match` treats those spellings as equal and tolerates typos.

[العربية: الشرح الكامل](https://github.com/adawat-ar/arabic-match#readme) · [Live demo](https://adawat-ar.github.io/arabic-match/)

## Features

- **Spelling variants:** hamza forms, taa marbuta, alef maqsura, diacritics, tatweel, and Arabic or Persian digits
- **Typos:** the number of allowed mistakes grows with the length of the word, and short words must match closely
- **Easily confused letters:** pairs such as `ض` and `ظ`, or a letter typed twice, count as half a mistake
- **Wrong keyboard layout:** `hgvdhq` is recognized as `الرياض`
- **People's names:** a strict mode that accepts spelling differences but rejects similar names
- **Arabic and English names:** `Mohammed`, `Muhammad` and `Mo7amed` all match `محمد`
- **Highlighting:** marks the match inside the original text and keeps its diacritics

## Install

```bash
flutter pub add arabic_match
```

For a Dart project without Flutter, use `dart pub add arabic_match`.

## Usage

### Compare two strings

```dart
import 'package:arabic_match/arabic_match.dart';

isMatch('مدرسه', 'مدرسة'); // true, taa marbuta written as haa
isMatch('برشلونا', 'برشلونة'); // true, one typo
isMatch('ظابط', 'ضابط'); // true, easily confused letters
isMatch('hgvdhq', 'الرياض'); // true, typed with the English layout
isMatch('قطر', 'قطن'); // false, different short words
```

### Search a list

`searchIn` filters a list and sorts it from the closest match to the furthest. Every `Match` has the `value`, its `index` in your list, and a `score` where 0 is an exact match.

```dart
final cities = ['جدة', 'الرياض', 'الدمام'];

searchIn('رياض', cities).first.value; // 'الرياض'
```

In a Flutter search field:

```dart
TextField(
  onChanged: (text) => setState(() {
    results = text.isEmpty ? cities : [for (final m in searchIn(text, cities)) m.value];
  }),
)
```

### Find the best answer

`findBest` returns the closest item, or `null` when nothing is close enough or when two items match equally well. Use `Candidate` to give an item alternative names.

```dart
final best = findBest('امريكا', [
  Candidate('الهند'),
  Candidate('الولايات المتحدة', ['أمريكا']),
]);

best?.value; // 'الولايات المتحدة'
```

### Match people's names

Two different names can be one letter apart, so turn on `names: true` for lists of employees, patients, customers or students.

```dart
isMatch('عبدالرحمن', 'عبد الرحمن', names: true); // true
isMatch('محمد', 'محمود', names: true); // false
isMatch('Mo7amed', 'محمد', names: true); // true
isMatch('Hassan', 'حسين', names: true); // false
```

Some Latin spellings are ambiguous. `Rashid`, for example, can be `راشد` or `رشيد`, and the package accepts both. When a match has real consequences, such as a patient record, have a person confirm it.

### Highlight the match

```dart
highlightHTML('ذهبت إلى الرياض', 'الرياض'); // 'ذهبت إلى <mark>الرياض</mark>'
```

In Flutter, `highlight` returns the text in parts, ready for a `Text.rich`:

```dart
Text.rich(TextSpan(children: [
  for (final part in highlight(text, query))
    TextSpan(
      text: part.text,
      style: part.match ? const TextStyle(fontWeight: FontWeight.bold) : null,
    ),
]))
```

### Clean up text

```dart
normalize('أحْمَد'); // 'احمد'
fixKeyboard('hgvdhq'); // 'الرياض'
toArabicDigits('2026'); // '٢٠٢٦'
normalizeDigits('٢٠٢٦'); // '2026'
```

To search a large database, store the result of `normalize` in its own column, query that column, and use this package to rank the results.

## Functions

| Function | What it does |
|---|---|
| `isMatch` | Checks whether two strings are the same, allowing for spelling mistakes |
| `findBest`, `findBestIn` | Returns the closest item in a list, or `null` |
| `search`, `searchIn` | Filters a list and sorts it by closeness |
| `normalize` | Unifies the different ways of writing the same text |
| `similarity` | Returns a value from 0 to 1 |
| `distance` | Counts the edits between two strings |
| `isSameName`, `translitDistance` | Compares a Latin spelling with an Arabic name |
| `highlight`, `highlightHTML` | Marks the match inside a text |
| `fixKeyboard` | Fixes text typed with the wrong keyboard layout |
| `normalizeDigits`, `toArabicDigits` | Converts between Arabic and Western digits |
| `removeDiacritics`, `removeTatweel`, `isArabic`, `areConfusable` | Small helpers |

`findBest` and `search` take `Candidate` objects. `findBestIn` and `searchIn` take plain strings.

## Other languages

The same library is available for [JavaScript](https://www.npmjs.com/package/arabic-match), [Python](https://pypi.org/project/arabic-match/), [PHP](https://packagist.org/packages/adawat-ar/arabic-match) and [C#](https://www.nuget.org/packages/ArabicMatch). All versions are tested against the same set of more than 2,500 cases.

Found a wrong match? Please [open an issue](https://github.com/adawat-ar/arabic-match/issues) with the two strings.

## License

MIT
