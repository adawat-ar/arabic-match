// يبني نسخة CommonJS للمكتبة، والصفحة التجريبية docs/index.html (ملف واحد مستقل)
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const src = readFileSync(join(root, 'src/index.js'), 'utf8');

// الكود بدون export
const body = src
  .replace(/^export default [\s\S]*?;\s*$/m, '')
  .replace(/^export function /gm, 'function ');
const names = [...src.matchAll(/^export function (\w+)/gm)].map(m => m[1]);

mkdirSync(join(root, 'dist'), { recursive: true });
writeFileSync(join(root, 'dist/index.cjs'),
  `'use strict';\n${body}\nconst api = { ${names.join(', ')} };\nmodule.exports = api;\nmodule.exports.default = api;\n`);

const demo = readFileSync(join(root, 'demo/template.html'), 'utf8')
  .replace('/*__LIB__*/', `${body}\nconst ArabicMatch = { ${names.join(', ')} };`);
mkdirSync(join(root, 'docs'), { recursive: true });
writeFileSync(join(root, 'docs/index.html'), demo);

console.log('built dist/index.cjs and docs/index.html');
