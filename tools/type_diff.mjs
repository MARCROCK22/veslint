// Dev-time: looks for expressions to which veslint's TypeScript (7.1.2 with the patches of tsgo/inproc)
// and ESLint's (6.0.3) give another type. For each .ts and .tsx file of the directories given, with the
// tsconfig.json next to it or above, it asks both for the type of every identifier, in the order of the
// text, and compares their texts (typeToString).
//
//   node tools/type_diff.mjs [--all] DIRECTORY|FILE...     (V: the v binary)
//
// It prints each difference, TypeScript 6's type before veslint's, and how many there are by kind: two
// types that only differ in the order of the members of a union are counted and, without --all, not
// printed. It ends with 1 when another one differs. It needs build/eval/spider-byte
// (tests/eval_spider_byte.sh) and veslint's libraries (make deps).
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const root = path.resolve(import.meta.dirname, '..');
const require = createRequire(path.join(root, 'build/eval/spider-byte/package.json'));
const ts = createRequire(require.resolve('@typescript-eslint/typescript-estree'))('typescript');

function walk(target, out) {
	if (!fs.statSync(target).isDirectory()) {
		out.push(target);
		return;
	}
	for (const entry of fs.readdirSync(target, { withFileTypes: true })) {
		const file = path.join(target, entry.name);
		if (entry.isDirectory()) {
			if (entry.name !== 'node_modules') walk(file, out);
		} else if (/(?<!\.d)\.tsx?$/.test(entry.name)) out.push(file);
	}
}

function configOf(file) {
	for (let dir = path.dirname(file); ; dir = path.dirname(dir)) {
		if (fs.existsSync(path.join(dir, 'tsconfig.json'))) return path.join(dir, 'tsconfig.json');
		if (dir === path.dirname(dir)) return undefined;
	}
}

// The type of each identifier of `files`: `file<TAB>start<TAB>end` in bytes to its text.
function typesOf(config, files) {
	const parsed = ts.getParsedCommandLineOfConfigFile(config, {}, { ...ts.sys, onUnRecoverableConfigFileDiagnostic() {} });
	const program = ts.createProgram({ rootNames: parsed.fileNames, options: parsed.options });
	const checker = program.getTypeChecker();
	const out = new Map();
	for (const file of files) {
		const source = program.getSourceFile(file);
		if (!source) continue;
		const bytes = at => Buffer.byteLength(source.text.slice(0, at));
		const visit = node => {
			if (ts.isIdentifier(node)) {
				const type = checker.getTypeAtLocation(node);
				out.set(`${file}\t${bytes(node.getStart(source))}\t${bytes(node.end)}`, [type ? checker.typeToString(type).replaceAll('\n', '\\n') : '(none)', source, node]);
			}
			ts.forEachChild(node, visit);
		};
		visit(source);
	}
	return out;
}

// Two long texts from a little before the first difference between them.
function excerpts(a, b) {
	let at = 0;
	while (at < a.length && a[at] === b[at]) at++;
	const from = Math.max(a.length, b.length) > 300 ? Math.max(0, at - 80) : 0;
	return [a, b].map(text => (from > 0 ? '… ' : '') + text.slice(from, from + 300) + (text.length > from + 300 ? ' …' : ''));
}

// A text without the order of the members of its unions: its characters, sorted.
const unordered = text => [...text.replaceAll(/[\s()]/g, '')].sort().join('');

const all = process.argv.includes('--all');
const found = [];
for (const target of process.argv.slice(2)) if (target !== '--all') walk(path.resolve(target), found);
const projects = new Map();
for (const file of found.sort()) {
	const config = configOf(file);
	if (!config) continue;
	if (!projects.has(config)) projects.set(config, []);
	projects.get(config).push(file);
}
const work = path.join(root, 'build/type-diff');
fs.mkdirSync(work, { recursive: true });
fs.writeFileSync(path.join(work, 'files.json'), JSON.stringify([...projects].map(([config, files]) => [config, ...files])));
const v = process.env.V ?? 'v';
// A V built from its C sources has no libgc.a: V compiles the collector.
const bundled = path.isAbsolute(v) && !fs.existsSync(path.join(path.dirname(v), 'thirdparty/tcc/lib/libgc.a')) ? ['-d', 'use_bundled_libgc'] : [];
execFileSync(v, [...bundled, '-cc', 'gcc', '-o', path.join(work, 'dump'), path.join(root, 'tools/type_dump.v')], { cwd: root, stdio: ['ignore', 'ignore', 'inherit'] });
const got = new Map(execFileSync(path.join(work, 'dump'), [path.join(work, 'files.json')], { maxBuffer: 1 << 30, encoding: 'utf8' }).split('\n').slice(0, -1).map(line => {
	const [file, start, end, text] = line.split('\t');
	return [`${file}\t${start}\t${end}`, text];
}));
let same = 0;
let order = 0;
let other = 0;
for (const [config, files] of projects) {
	for (const [key, [wanted, source, node]] of typesOf(config, files)) {
		const text = got.get(key);
		if (text === undefined || text === wanted) {
			same++;
			continue;
		}
		const onlyOrder = unordered(text) === unordered(wanted);
		if (onlyOrder) order++;
		else other++;
		if (onlyOrder && !all) continue;
		const [before, now] = excerpts(wanted, text);
		const { line, character } = source.getLineAndCharacterOfPosition(node.getStart(source));
		console.log(`${path.relative(root, source.fileName)}:${line + 1}:${character + 1} ${node.text}\n    6: ${before}\n    7: ${now}`);
	}
}
console.log(`type diff: ${same} identifiers with the same type, ${order} with the members of a union in another order, ${other} with another type`);
process.exitCode = other > 0 ? 1 : 0;
