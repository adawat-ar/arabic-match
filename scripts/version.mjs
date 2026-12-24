// رقم الإصدار واحد في كل اللغات.
// node scripts/version.mjs 0.6.1  ← يغيّره في كل الملفات
// node scripts/version.mjs        ← يتأكد إنه متطابق
import { readFileSync, writeFileSync } from 'node:fs';

const FILES = {
  'package.json': /("version": ")([^"]+)(")/,
  'dart/pubspec.yaml': /(^version: )(\S+)()/m,
  'python/src/arabic_match/__init__.py': /(__version__ = ")([^"]+)(")/,
  'php/src/ArabicMatch.php': /(const VERSION = ')([^']+)(')/,
  'csharp/src/ArabicMatch.csproj': /(<Version>)([^<]+)(<)/,
};
const next = process.argv[2];
if (next && !/^\d+\.\d+\.\d+$/.test(next)) throw new Error('اكتب الرقم مثل 0.6.1');

const found = new Set();
for (const [file, pattern] of Object.entries(FILES)) {
  const url = new URL('../' + file, import.meta.url);
  const text = readFileSync(url, 'utf8');
  const match = pattern.exec(text);
  if (!match) throw new Error('ما لقيت رقم الإصدار في ' + file);
  if (next) writeFileSync(url, text.replace(pattern, `$1${next}$3`));
  found.add(next || match[2]);
  console.log(next || match[2], file);
}
if (found.size > 1) {
  console.error('أرقام الإصدار مختلفة بين اللغات. شغّل: node scripts/version.mjs <الرقم>');
  process.exit(1);
}
