// رقم الإصدار واحد في كل اللغات.
// node scripts/version.mjs 0.6.1  ← يغيّره في كل الملفات
// node scripts/version.mjs        ← يتأكد إنه متطابق
import { readFileSync, writeFileSync } from 'node:fs';

const FILES = {
  'package.json': /("version": ")([^"]+)(")/g,
  'dart/pubspec.yaml': /(^version: )(\S+)()/gm,
  'python/src/arabic_match/__init__.py': /(__version__ = ")([^"]+)(")/g,
  'php/src/ArabicMatch.php': /(const VERSION = ')([^']+)(')/g,
  'csharp/src/ArabicMatch.csproj': /(<Version>)([^<]+)(<)/g,
  'README.md': /(com\.adawat-ar:arabic-match:)([\d.]+)()/g,
  'rust/Cargo.toml': /(^version = ")([^"]+)(")/gm,
  'kotlin/pom.xml': /(<artifactId>arabic-match<\/artifactId>\s*<version>)([^<]+)(<)/g,
  'kotlin/README.md': /(arabic-match:|<version>)(\d+\.\d+\.\d+)()/g,
  'ruby/lib/arabic_match/version.rb': /(VERSION = ")([^"]+)(")/g,
  'swift/README.md': /(from: ")([^"]+)(")/g,
  'sql/arabic_match.sql': /(SELECT ')(\d+\.\d+\.\d+)(')/g,
};
// Go و Swift ياخذون الرقم من وسم Git، والوسم ينسوى من package.json
const next = process.argv[2];
if (next && !/^\d+\.\d+\.\d+$/.test(next)) throw new Error('اكتب الرقم مثل 0.6.1');

const found = new Set();
for (const [file, pattern] of Object.entries(FILES)) {
  const url = new URL('../' + file, import.meta.url);
  const text = readFileSync(url, 'utf8');
  const matches = [...text.matchAll(pattern)];
  if (!matches.length) throw new Error('ما لقيت رقم الإصدار في ' + file);
  if (next) writeFileSync(url, text.replace(pattern, `$1${next}$3`));
  for (const match of matches) found.add(next || match[2]);
  console.log(next || matches[0][2], file);
}
if (found.size > 1) {
  console.error('أرقام الإصدار مختلفة بين اللغات. شغّل: node scripts/version.mjs <الرقم>');
  process.exit(1);
}
