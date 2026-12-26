// كل حالة في سطر، عشان يقراها psql
import { readFileSync } from 'node:fs';
for (const v of JSON.parse(readFileSync(process.argv[2], 'utf8'))) console.log(JSON.stringify(v));
