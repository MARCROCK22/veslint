// Compares the rules of the React Compiler of veslint (messages, positions, ends and suggestions) with
// ESLint's on files of their own:
//
//   node tests/react-compiler/rules_diff.mjs <veslint> <work dir> [--dir <dir>] [--options <json>]
//        [--ext <.tsx|.ts|.mts|…>] [--max <n>] [file...]
//
// The files (the fixtures of the React Compiler by default) are written below <work dir>, which keeps
// them, as `<name><ext>`: ESLint lints them with the 26 rules on and the given options, and so does
// veslint. The table has a row per rule: the reports that both give, the ones only ESLint gives and the
// ones only veslint gives. A file where ESLint gives a parsing error is not compared.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { spawnSync } from 'node:child_process';
import { fixturesDir, lintName, listFiles } from './oracle_lib.mjs';

const args = process.argv.slice(2);
const take = (name) => { const at = args.indexOf(name); return at < 0 ? null : args.splice(at, 2)[1]; };
const dir = path.resolve(take('--dir') ?? fixturesDir);
const options = JSON.parse(take('--options') ?? 'null');
const ext = take('--ext');
const max = Number(take('--max') ?? 5);
const [bin, work, ...names] = args;
const require = createRequire(new URL('../../build/upstream/react-plugins/package.json', import.meta.url));
const { Linter } = require('eslint');
const parser = require('@typescript-eslint/parser');
const reactHooks = require('eslint-plugin-react-hooks');

const classic = ['rules-of-hooks', 'exhaustive-deps', 'component-hook-factories'];
const rules = Object.fromEntries(Object.keys(reactHooks.rules).filter((r) => !classic.includes(r)).map((r) => [`react-hooks/${r}`, options ? ['error', options] : 'error']));
fs.mkdirSync(work, { recursive: true });
const root = fs.realpathSync(work);
fs.writeFileSync(path.join(root, 'rules.json'), JSON.stringify({ rules }));
fs.writeFileSync(path.join(root, 'tsconfig.json'), JSON.stringify({ compilerOptions: { jsx: 'preserve', allowImportingTsExtensions: true, noEmit: true, strict: true, types: [] }, include: ['**/*'] }));

const field = (s) => s.replaceAll('\\', '\\\\').replaceAll('\n', '\\n').replaceAll('\r', '\\r').replaceAll('\t', '\\t');
const linter = new Linter({ configType: 'flat', cwd: root });
const config = [{ files: ['**/*.{js,jsx,mjs,ts,tsx,mts,cts}'], plugins: { 'react-hooks': reactHooks }, languageOptions: { parser, parserOptions: { ecmaFeatures: { jsx: true } } }, linterOptions: { reportUnusedDisableDirectives: 'off' }, rules }];
const theirs = new Map();
let unparsed = 0;
for (const file of listFiles(dir).filter((f) => !names.length || names.some((n) => f.includes(n)))) {
	const name = path.join(root, 'files', ext ? file.replace(/\.[^.]*$/, ext) : lintName(file));
	const text = fs.readFileSync(path.join(dir, file), 'utf8');
	const messages = linter.verify(text, config, { filename: name });
	if (messages.some((m) => m.fatal)) {
		unparsed++;
		continue;
	}
	fs.mkdirSync(path.dirname(name), { recursive: true });
	fs.writeFileSync(name, text);
	theirs.set(name, messages.filter((m) => m.ruleId?.startsWith('react-hooks/')).map((m) => [m.ruleId, [
		`${m.line}:${m.column}`, m.ruleId, field(m.message),
		...(m.fix ? ['fix', ...m.fix.range, field(m.fix.text)] : []),
		...(m.suggestions ?? []).flatMap((s) => ['suggestion', '', field(s.desc), ...s.fix.range, field(s.fix.text)]),
		...(m.endLine ? ['end', m.endLine, m.endColumn] : []),
	].join('\t')]));
}

const ours = new Map([...theirs.keys()].map((f) => [f, []]));
const run = spawnSync(path.resolve(bin), ['--config', path.join(root, 'rules.json'), '--fixes', ...theirs.keys()], { cwd: root, encoding: 'utf8', maxBuffer: 1 << 30 });
let others = 0;
for (const line of run.stdout.split('\n')) {
	const m = /^(.*?):(\d+:\d+)\t(react-hooks\/[\w-]+)\t\w*\t(.*)$/.exec(line);
	if (!m) {
		if (line) others++;
		continue;
	}
	const list = ours.get(path.resolve(root, m[1]));
	if (!list) throw new Error(`a report of an unknown file: ${line}`);
	list.push([m[3], `${m[2]}\t${m[3]}\t${m[4]}`]);
}
const rows = new Map(Object.keys(rules).map((r) => [r, [0, 0, 0]]));
const shown = new Map();
const show = (rule, side, file, line) => {
	const key = `${side} ${rule}`;
	shown.set(key, (shown.get(key) ?? 0) + 1);
	if (shown.get(key) <= max) console.log(`${side} ${path.relative(root, file)}:${line.slice(0, 600)}`);
};
for (const [file, list] of theirs) {
	const rest = [...ours.get(file)];
	for (const [rule, line] of list) {
		const at = rest.findIndex(([, other]) => other === line);
		rows.get(rule)[at < 0 ? 1 : 0]++;
		if (at >= 0) rest.splice(at, 1);
		else if (max > 0) show(rule, 'only ESLint ', file, line);
	}
	for (const [rule, line] of rest) {
		rows.get(rule)[2]++;
		show(rule, 'only veslint', file, line);
	}
}
console.log(`${theirs.size} files, ${unparsed} with a parsing error; veslint: exit ${run.status ?? run.signal}, ${others} other lines${run.stderr ? `\n${run.stderr.slice(0, 1500)}` : ''}`);
console.log(`${'rule'.padEnd(46)} ${'both'.padStart(6)} ${'ESLint'.padStart(7)} ${'veslint'.padStart(8)}`);
for (const [rule, [both, eslint, veslint]] of rows) console.log(`${rule.padEnd(46)} ${String(both).padStart(6)} ${String(eslint).padStart(7)} ${String(veslint).padStart(8)}`);
process.exitCode = [...rows.values()].some(([, , v]) => v > 0) ? 1 : 0;
