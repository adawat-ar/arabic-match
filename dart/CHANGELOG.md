## 0.7.2

- No code changes. The main guide and the demo page are now in English and Arabic.

## 0.7.1

- No code changes. The library is now also available for Kotlin, Java, Swift, Go, Rust, Ruby and PostgreSQL.

## 0.7.0

- Search finds more typos: swapped letters (`الرايض`), doubled letters (`جددة`) and a missing letter in short words.
- An item that matches the whole query with a typo now ranks above an item that covers only a small part of it.
- Arabic and English names: fewer mix-ups (`Ahmed` no longer matches `الحميد`, `Mahmud` no longer matches `محمد`) and more correct spellings accepted (`Sayyid`, `Ishaq`, `Adel`, `Aisha`).
- `distance` with `confusable: true` counts a swap of two neighboring letters as 1 and a doubled letter as 0.5.

## 0.6.2

- English README and changelog. No code changes.

## 0.6.1

- Same version number as the other languages, shared emoji highlighting tests, formatted code. No behavior changes.

## 0.6.0

- First release for Dart and Flutter, with the same functions and results as arabic-match 0.6.0 on npm: normalization, matching and search, wrong keyboard layout, easily confused letters, names mode, Arabic and English names, and highlighting.
