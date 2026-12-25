// Dev-time: looks for texts that veslint's parser (TypeScript 7.1's with tsgo/inproc/parser.patch, and
// the checks of tsgo/inproc/convert_checks.go) and ESLint's (typescript-estree with TypeScript 6) read
// otherwise. It takes small texts of the corpus (the cases of the upstream.json files, the statements
// of the fixtures), breaks each one a little (a token removed, doubled, swapped with the next or
// replaced by one of another text, a modifier added, a piece cut) and compares what both give: the
// same first error, at the same position, or no error and the same ESTree.
//
//   node tools/syntax_fuzz.mjs [COUNT] [SEED]     (default 20000 texts, seed 1; V: the v binary)
//   node tools/syntax_fuzz.mjs --texts FILE       the texts of a JSON list, `text` or `[text, tsx, script]`
//
// It prints the kinds of difference (ESLint's message, veslint's), with the count and the shortest
// texts of each (FUZZ_EXAMPLES, 3), and ends with 1 when there is one. With FUZZ_TREES=1 two trees
// that differ are a kind by the first line that does, without its positions, and each text has the two
// lines. The texts of the kinds that were solved are in tools/gen_syntax_error_cases.mjs, whose cases
// tsgo/syntax_errors_test.v checks, and in tests/estree/cases (their trees). It needs
// build/eval/spider-byte (tests/eval_spider_byte.sh) and veslint's libraries (make deps).
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { serialize } from '../tests/estree/oracle.mjs';

const root = path.resolve(import.meta.dirname, '..');
const require = createRequire(path.join(root, 'build/eval/spider-byte/package.json'));
const { parse } = require('@typescript-eslint/typescript-estree');
const ts = createRequire(require.resolve('@typescript-eslint/typescript-estree'))('typescript');

// ESLint's side: `e<TAB>position<TAB>message`, `t<TAB>hash of the tree`, or `x<TAB>…` for a crash.
function oracle([code, tsx, script]) {
	try {
		const ast = parse(code, {
			comment: false, tokens: false, range: true, loc: true, jsx: tsx, filePath: tsx ? 'a.tsx' : 'a.ts',
			sourceType: script ? 'script' : 'module', suppressDeprecatedPropertyWarnings: true,
		});
		const tree = serialize(ast, code);
		return `t\t${process.env.FUZZ_TREES ? tree.replaceAll('\n', '\\n') : crypto.createHash('sha1').update(tree).digest('hex')}`;
	} catch (error) {
		if (error?.location === undefined) return `x\t${String(error?.message).split('\n')[0]}`;
		return `e\t${error.location.start.offset}\t${error.message.replaceAll('\n', '\\n')}`;
	}
}

function random(seed) {
	let state = seed >>> 0;
	return n => {
		state = (state + 0x6d2b79f5) >>> 0;
		let t = state;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) % n;
	};
}

function walk(directory, wanted, out) {
	for (const entry of fs.readdirSync(directory, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
		const file = path.join(directory, entry.name);
		if (entry.isDirectory()) {
			if (entry.name !== 'node_modules') walk(file, wanted, out);
		} else if (wanted.test(entry.name)) out.push(file);
	}
	return out;
}

const longest = 220;

// The small texts, by the directory they come from: `[text, tsx]`.
function corpus() {
	const groups = new Map();
	const seen = new Set();
	const add = (file, code, tsx) => {
		if (code.length < 3 || code.length > longest || seen.has(code) || !code.isWellFormed()) return;
		seen.add(code);
		const group = path.dirname(file);
		if (!groups.has(group)) groups.set(group, []);
		groups.get(group).push([code, tsx]);
	};
	for (const file of walk(path.join(root, 'tests/rules'), /^upstream\.json$/, [])) {
		for (const test of JSON.parse(fs.readFileSync(file, 'utf8')).cases ?? []) {
			if (typeof test.code === 'string') add(file, test.code, /\.tsx$/.test(test.file ?? ''));
		}
	}
	for (const file of walk(path.join(root, 'tests/rules'), /^cases\.tsx?$/, [])) {
		const text = fs.readFileSync(file, 'utf8');
		const tsx = file.endsWith('.tsx');
		const source = ts.createSourceFile(file, text, ts.ScriptTarget.Latest, false, tsx ? ts.ScriptKind.TSX : ts.ScriptKind.TS);
		for (const statement of source.statements) add(file, text.slice(ts.skipTrivia(text, statement.pos), statement.end), tsx);
	}
	return [...groups.values()];
}

// The tokens of a text, as ranges.
function tokens(code, tsx) {
	const scanner = ts.createScanner(ts.ScriptTarget.Latest, true, tsx ? ts.LanguageVariant.JSX : ts.LanguageVariant.Standard, code, () => {});
	const out = [];
	const braces = [];
	for (let kind = scanner.scan(); kind !== ts.SyntaxKind.EndOfFileToken; kind = scanner.scan()) {
		// The rest of a template: what follows the `}` of a `${`.
		if (kind === ts.SyntaxKind.TemplateHead) braces.push(0);
		else if (kind === ts.SyntaxKind.OpenBraceToken && braces.length > 0) braces[braces.length - 1]++;
		else if (kind === ts.SyntaxKind.CloseBraceToken && braces.length > 0) {
			if (braces.at(-1) === 0) {
				if (scanner.reScanTemplateToken(false) === ts.SyntaxKind.TemplateTail) braces.pop();
			} else braces[braces.length - 1]--;
		}
		out.push([scanner.getTokenStart(), scanner.getTokenEnd()]);
		if (out.length > 200) break;
	}
	return out;
}

const extra = ['public', 'private', 'protected', 'static', 'abstract', 'override', 'readonly', 'declare', 'async', 'export', 'default',
	'accessor', 'const', 'in', 'out', 'await', 'yield', 'using', 'type', 'defer', 'get', 'set', 'new', 'keyof', 'unique', 'infer', 'is', 'asserts',
	'typeof', 'as', 'satisfies', 'extends', 'implements', 'super', 'this', 'import', 'let', 'var', 'enum', 'namespace', 'module', 'global', 'function',
	'?', '!', '<', '>', '...', '@a', '#a', '=', '=>', ':', ';', ',', '.', '?.', '(', ')', '[', ']', '{', '}', '*', '**', '++', '-', '`', '/', '|', '&', '??', '||=', '1', "'a'", '\n', 'a',
	'source', 'with', 'if', 'else', 'for', 'of', 'while', 'do', 'switch', 'case', 'try', 'catch', 'finally', 'return', 'throw', 'break', 'continue', 'debugger', 'delete', 'void',
	'instanceof', 'null', 'true', 'undefined', 'any', 'string', 'symbol', 'never', 'object', 'intrinsic', 'constructor', 'require', 'assert', 'arguments', 'from', 'interface', 'class',
	'--', '+', '~', '^', '%', '<<', '>>', '>>>', '>=', '<=', '==', '===', '!=', '!==', '&&', '||', '+=', '**=', '??=', '>>=', '</', '/>', '${', '#', '@', '\\', '"', "'", '/*', '*/', '//',
	'0n', '08', '1_', '.5', '1.', '0x', '1e', '1a', '`a`', '/a/g', '/a/gg', '/(/', '\\u0061', '\\u{61}', 'aw\\u0061it', 'é', '😀', '\u2028', '\u00a0', '\ufeff', '<!--', '-->', '#!'];

function mutate(code, tsx, pool, pick) {
	const list = tokens(code, tsx);
	if (list.length === 0) return code;
	const at = pick(list.length);
	const [start, end] = list[at];
	const token = code.slice(start, end);
	const replaced = text => code.slice(0, start) + text + code.slice(end);
	switch (pick(9)) {
		case 0: // Removed.
			return replaced('');
		case 1: // Doubled.
			return replaced(`${token} ${token}`);
		case 2: { // Swapped with the next one.
			if (at + 1 >= list.length) return replaced('');
			const [next, last] = list[at + 1];
			return code.slice(0, start) + code.slice(next, last) + code.slice(end, next) + token + code.slice(last);
		}
		case 3: // One of another text in its place.
			return replaced(pool[pick(pool.length)]);
		case 4: // One of another text before it.
			return replaced(`${pool[pick(pool.length)]} ${token}`);
		case 5:
		case 6: // A modifier, a keyword or punctuation before it.
			return replaced(`${extra[pick(extra.length)]} ${token}`);
		case 7: { // A piece cut.
			const other = pick(list.length);
			const [from, to] = at < other ? [at, other] : [other, at];
			return code.slice(0, list[from][0]) + code.slice(list[to][1]);
		}
		default: // The end, or the start, cut.
			return pick(2) === 0 ? code.slice(0, start) : code.slice(start);
	}
}

function texts(count, seed) {
	const pick = random(seed);
	const groups = corpus();
	const pool = [];
	for (const group of groups) {
		for (let i = 0; i < 12; i++) {
			const [code, tsx] = group[pick(group.length)];
			const list = tokens(code, tsx);
			if (list.length > 0) pool.push(code.slice(...list[pick(list.length)]));
		}
	}
	const seen = new Set();
	const out = [];
	for (let tries = 0; out.length < count && tries < count * 3; tries++) {
		const group = groups[pick(groups.length)];
		const [original, isTsx] = group[pick(group.length)];
		const tsx = isTsx || pick(12) === 0;
		let code = mutate(original, tsx, pool, pick);
		if (pick(4) === 0) code = mutate(code, tsx, pool, pick);
		if (seen.has(code) || !code.isWellFormed()) continue;
		seen.add(code);
		out.push([code, tsx, pick(12) === 0]);
	}
	return out;
}

async function eslintOn(cases) {
	const shards = os.availableParallelism();
	const size = Math.ceil(cases.length / shards);
	const parts = await Promise.all(Array.from({ length: shards }, (_, i) => new Promise((resolve, reject) => {
		const worker = new Worker(new URL(import.meta.url), { workerData: cases.slice(i * size, (i + 1) * size) });
		worker.once('message', resolve).once('error', reject);
	})));
	return parts.flat();
}

// What a line says without its position: the message of an error.
const kind = line => {
	const [status, , message] = line.split('\t');
	return status === 'e' ? message : status === 't' ? '(a tree)' : line;
};

// The first lines two trees differ in.
function firstDifference(wanted, got) {
	const [a, b] = [wanted, got].map(line => line.split('\t')[1].split('\\n'));
	let at = 0;
	while (at < a.length && a[at] === b[at]) at++;
	return [a[at], b[at]].map(line => (line ?? '(the end)').trim());
}

// The same without their positions.
function treeDifference(wanted, got) {
	if (!process.env.FUZZ_TREES) return ' (another one)';
	const [a, b] = firstDifference(wanted, got).map(line => line.replace(/ \d+-\d+$/, ''));
	return ` (${a} / ${b}${a === b ? ', another range' : ''})`;
}

async function main() {
	const cases = process.argv[2] === '--texts'
		? JSON.parse(fs.readFileSync(process.argv[3], 'utf8')).map(entry => (typeof entry === 'string' ? [entry, false, false] : [entry[0], !!entry[1], !!entry[2]]))
		: texts(Number(process.argv[2] ?? 20000), Number(process.argv[3] ?? 1));
	const work = path.join(root, 'build/syntax-fuzz');
	fs.mkdirSync(work, { recursive: true });
	const file = path.join(work, 'texts.json');
	const dump = path.join(work, 'dump');
	fs.writeFileSync(file, JSON.stringify(cases));
	const v = process.env.V ?? 'v';
	// A V built from its C sources has no libgc.a: V compiles the collector.
	const bundled = path.isAbsolute(v) && !fs.existsSync(path.join(path.dirname(v), 'thirdparty/tcc/lib/libgc.a')) ? ['-d', 'use_bundled_libgc'] : [];
	execFileSync(v, [...bundled, '-cc', 'gcc', '-o', dump, path.join(root, 'tools/syntax_fuzz_dump.v')], { cwd: root, stdio: 'inherit' });
	const wanted = await eslintOn(cases);
	const got = execFileSync(dump, [file], { maxBuffer: 1 << 30, encoding: 'utf8' }).split('\n').slice(0, -1);
	if (got.length !== cases.length) throw new Error(`${got.length} answers of veslint for ${cases.length} texts`);
	const kinds = new Map();
	let errors = 0;
	let crashes = 0;
	let different = 0;
	cases.forEach((entry, i) => {
		if (wanted[i].startsWith('e')) errors++;
		if (wanted[i].startsWith('x')) crashes++;
		if (wanted[i] === got[i] || wanted[i].startsWith('x')) return;
		different++;
		const [eslint, veslint] = [kind(wanted[i]), kind(got[i])];
		const key = `ESLint: ${eslint}\n     veslint: ${veslint}${eslint !== veslint ? '' : wanted[i].startsWith('e') ? ' (another position)' : treeDifference(wanted[i], got[i])}`;
		if (!kinds.has(key)) kinds.set(key, []);
		kinds.get(key).push([entry, wanted[i], got[i]]);
	});
	console.log(`syntax fuzz: ${cases.length} texts, ESLint has an error in ${errors} and crashes in ${crashes}; veslint differs in ${different}, ${kinds.size} kinds`);
	const place = line => (line.startsWith('e') ? line.split('\t')[1] : '-');
	for (const [key, list] of [...kinds].sort((a, b) => b[1].length - a[1].length)) {
		console.log(`\n${list.length}  ${key}`);
		for (const [[code, tsx, script], eslint, veslint] of list.sort((a, b) => a[0][0].length - b[0][0].length).slice(0, Number(process.env.FUZZ_EXAMPLES ?? 3))) {
			console.log(`     ${place(eslint)} ${place(veslint)}${tsx ? ' tsx' : ''}${script ? ' script' : ''}  ${JSON.stringify(code)}`);
			if (process.env.FUZZ_TREES && eslint.startsWith('t') && veslint.startsWith('t')) console.log(`         ${firstDifference(eslint, veslint).join('  /  ')}`);
		}
	}
	return different > 0 ? 1 : 0;
}

if (isMainThread) process.exitCode = await main();
else parentPort.postMessage(workerData.map(oracle));
