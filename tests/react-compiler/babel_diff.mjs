// Compares the tree react_compiler/ makes of a file (babel.v, scope.v) with @babel/parser's and
// @babel/traverse's: types, locations, names, values, the bindings of every scope and the binding of
// every reference.
//
//   node tests/react-compiler/babel_diff.mjs <react_compiler_dump> [--dir <files>] [--max <n>] [--types] [file...]
//
// The inside of a type annotation is only compared with --types: the compiler reads almost nothing
// there.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fixturesDir, lintName, listFiles, requireReact, sourceCodeOf } from './oracle_lib.mjs';

const args = process.argv.slice(2);
const take = (name) => { const at = args.indexOf(name); return at < 0 ? null : args.splice(at, 2)[1]; };
const flag = (name) => { const at = args.indexOf(name); if (at >= 0) args.splice(at, 1); return at >= 0; };
const dir = path.resolve(take('--dir') ?? fixturesDir);
const max = Number(take('--max') ?? 3);
const types = flag('--types');
const [bin, ...names] = args;
const t = requireReact('@babel/types');
const { transformFromAstSync } = requireReact('@babel/core');
const { parse } = requireReact('@babel/parser');

const loc = (l) => `${l.start.line}:${l.start.column}-${l.end.line}:${l.end.column}`;
const json = JSON.stringify;
function dump(text, filename) {
	let ast;
	try {
		ast = parse(text, { sourceFilename: filename, sourceType: 'unambiguous', plugins: ['typescript', 'jsx'] });
	} catch (error) {
		return { skipped: error.message };
	}
	const out = [];
	const visit = (n, key, depth, paths) => {
		const p = paths.get(n);
		let line = `${' '.repeat(depth)}${key} ${n.type} ${loc(n.loc)}`;
		for (const a of [typeof n.name === 'string' ? n.name : '', n.operator, n.kind ?? n.importKind ?? (n.type === 'ExportDefaultDeclaration' ? null : n.exportKind)]) if (typeof a === 'string' && a !== '') line += ` ${a}`;
		switch (n.type) {
			case 'StringLiteral': case 'JSXText': case 'DirectiveLiteral': case 'BigIntLiteral': line += ` ${json(n.value)}`; break;
			case 'RegExpLiteral': line += ` ${json(n.pattern)}${n.flags && ` ${n.flags}`}`; break;
			case 'TemplateElement': line += ` ${json(n.value.cooked ?? null)} ${json(n.value.raw)}`; break;
			case 'NumericLiteral': line += ` ${n.value}`; break;
			case 'BooleanLiteral': line += ` ${n.value}`; break;
		}
		for (const f of ['computed', 'static', 'async', 'generator', 'optional', 'prefix', 'shorthand', 'delegate', 'await']) if (n[f] === true) line += ` +${f}`;
		if (p?.isReferencedIdentifier()) {
			const b = p.scope.getBinding(n.name);
			line += b ? ` => ${b.kind} ${loc(b.identifier.loc)}` : ' => global';
		}
		if (p && p.isScope()) line += ` {${Object.entries(p.scope.bindings).filter(([, b]) => b).map(([name, b]) => ` ${name}:${b.kind}@${loc(b.identifier.loc)}/${b.path.type}`).join('')} }`;
		out.push(line);
		for (const k of t.VISITOR_KEYS[n.type]) {
			const c = n[k];
			if (Array.isArray(c)) c.forEach((item, i) => (item == null ? out.push(`${' '.repeat(depth + 1)}${k}[${i}] null`) : visit(item, `${k}[${i}]`, depth + 1, paths)));
			else if (c != null) visit(c, k, depth + 1, paths);
		}
	};
	try {
		transformFromAstSync(ast, text, {
			filename, highlightCode: false, sourceType: 'module', configFile: false, babelrc: false, code: false,
			plugins: [() => ({ visitor: { Program(program) {
				const paths = new Map([[program.node, program]]);
				program.traverse({ enter(p) { paths.set(p.node, p); } });
				visit(program.node, 'program', 0, paths);
			} } })],
		});
	} catch (error) {
		return { skipped: error.message };
	}
	return { lines: out };
}

// inTypes drops the lines under a type annotation, type arguments or type parameters.
function filtered(lines) {
	if (types) return lines;
	const kept = [];
	let skip = -1;
	for (const line of lines) {
		const depth = line.length - line.trimStart().length;
		if (skip >= 0 && depth > skip) continue;
		skip = -1;
		const type = line.trimStart().split(' ')[1] ?? '';
		if (/^TS(TypeAnnotation|TypeParameterInstantiation|TypeParameterDeclaration|InterfaceDeclaration|TypeAliasDeclaration)$/.test(type) || (type.startsWith('TS') && line.trimStart().startsWith('typeAnnotation '))) {
			skip = depth;
			kept.push(line.replace(/ \{.*\}$/, '').replace(/ value$/, ''));
			continue;
		}
		kept.push(line);
	}
	return kept;
}

const files = (names.length ? listFiles(dir).filter((f) => names.some((n) => f.includes(n))) : listFiles(dir)).filter((f) => typeof sourceCodeOf(fs.readFileSync(path.join(dir, f), 'utf8'), `/fixtures/${lintName(f)}`) !== 'string');
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'rcc-babel-'));
const list = path.join(work, 'list');
const counts = { equal: 0, different: 0, 'rejected by both': 0, 'only Babel rejects': 0, 'only veslint rejects': 0 };
const kinds = new Map();
let shown = 0;
for (let at = 0; at < files.length; at += 200) {
	const part = files.slice(at, at + 200);
	fs.writeFileSync(list, part.map((f) => `${path.join(dir, f)}\t/fixtures/${lintName(f)}\n`).join(''));
	const run = spawnSync(bin, ['babel', list], { encoding: 'utf8', maxBuffer: 1 << 30 });
	if (run.status !== 0) console.log(`crash: ${run.signal} ${run.stderr.slice(0, 300)}`);
	const ours = run.stdout.split(/^@@file .*\n/m).slice(1);
	for (const [i, file] of part.entries()) {
		const text = fs.readFileSync(path.join(dir, file), 'utf8').replace(/^﻿/, '');
		const theirs = dump(text, `/fixtures/${lintName(file)}`);
		const mine = (ours[i] ?? '').trimEnd();
		const skipped = mine.startsWith('@@skipped');
		let row = null;
		if (theirs.skipped || skipped) row = theirs.skipped && skipped ? 'rejected by both' : skipped ? 'only veslint rejects' : 'only Babel rejects';
		const a = theirs.skipped ? [] : filtered(theirs.lines), b = skipped ? [] : filtered(mine.split('\n'));
		if (!row) row = a.join('\n') === b.join('\n') ? 'equal' : 'different';
		counts[row]++;
		if (row === 'equal' || row === 'rejected by both') continue;
		if (row === 'different') {
			let k = 0;
			while (a[k] === b[k]) k++;
			const kind = `${(a[k] ?? '').trim().split(' ').slice(0, 2).join(' ').replace(/\[\d+\]/, '')} / ${(b[k] ?? '').trim().split(' ').slice(0, 2).join(' ').replace(/\[\d+\]/, '')}`;
			kinds.set(kind, (kinds.get(kind) ?? 0) + 1);
			if (shown++ < max) console.log(`--- ${file}\n  babel  | ${a[k - 1]?.slice(0, 300)}\n  babel  | ${a[k]?.slice(0, 300)}\n  veslint| ${b[k]?.slice(0, 300)}`);
			continue;
		}
		const reason = `${row}: ${(theirs.skipped ?? mine.split('\n')[0]).replace(/\S*\/fixtures\/\S*/g, '').replace(/\(\d+:\d+\)/g, '').slice(0, 120)}`;
		if (!kinds.has(reason)) kinds.set(reason, 0);
		kinds.set(reason, kinds.get(reason) + 1);
		if (shown++ < max) console.log(`--- ${file}: ${row}: ${theirs.skipped ?? mine.slice(0, 200)}`);
	}
}
fs.rmSync(work, { recursive: true });
console.log(`${files.length} files: ${Object.entries(counts).map(([k, v]) => `${v} ${k}`).join(', ')}`);
for (const [k, v] of [...kinds].sort((a, b) => b[1] - a[1])) console.log(`  ${v} ${k}`);
process.exitCode = counts.different || counts['only Babel rejects'] || counts['only veslint rejects'] ? 1 : 0;
