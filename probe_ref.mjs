// The import-x rules of ESLint on Windows on their own fixtures.
import path from 'node:path';
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';
import { createRequire } from 'node:module';
const root = process.cwd();
const req = createRequire(path.join(root, 'build/eval/spider-byte/node_modules/x.js'));
const { ESLint } = req('eslint');
const parser = req('@typescript-eslint/parser');
const imp = (await import(pathToFileURL(path.join(root, 'build/upstream/import-x/node_modules/eslint-plugin-import-x/lib/index.js')))).default;
for (const rule of process.argv.slice(2)) {
  for (const dir of [`tests/rules/import-x/${rule}`, `tests/rules/import-x/${rule}/options`]) {
    if (!fs.existsSync(`${dir}/cases.ts`)) continue;
    const options = fs.existsSync(`${dir}/options.json`) ? JSON.parse(fs.readFileSync(`${dir}/options.json`)) : [];
    const eslint = new ESLint({ overrideConfigFile: true, overrideConfig: [{ files: ['**/*.ts'], languageOptions: { parser }, plugins: { 'import-x': imp }, rules: { [`import-x/${rule}`]: ['error', ...options] } }] });
    for (const r of await eslint.lintFiles([`${dir}/cases.ts`])) for (const m of r.messages) console.log(`${dir}:${m.line}:${m.column}\t${m.messageId}\t${m.message}\t${m.fix?.text ?? ''}`);
  }
}
