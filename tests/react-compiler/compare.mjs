// Compares what react_compiler/ gives for the fixtures of the React Compiler with the oracle's: the
// text of the IR after every pass, the errors recorded by every pass and the events.
//
//   node tests/react-compiler/compare.mjs <oracle dir> <react_compiler_dump> [--mode all|infer]
//        [--pass <name>] [--max <n>] [--list] [--complete] [--options <json>] [fixture...]
//
// <oracle dir> is what oracle.mjs wrote. A new pass needs nothing here: it is compared as soon as the
// V side calls env.log_hir (or log_reactive) with its name. A function counts for a pass as
//   equal      the same text
//   different  another text
//   not run    the V side does not have the pass for the function (not ported, or it stopped before)
//   extra      only the V side has it
// --options are the ones that oracle.mjs got. The events are compared for the passes that the V side has, except the last one (what comes after it
// is not ported yet); with --complete, all of them and their order. --pass shows the first functions
// whose text differs; --list, the names of the fixtures of every row.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import { spawnSync } from 'node:child_process';
import { fixturesDir, lintName } from './oracle_lib.mjs';

const args = process.argv.slice(2);
const take = (name) => { const at = args.indexOf(name); return at < 0 ? null : args.splice(at, 2)[1]; };
const flag = (name) => { const at = args.indexOf(name); if (at >= 0) args.splice(at, 1); return at >= 0; };
const mode = take('--mode') ?? 'all';
const userOpts = take('--options');
const onlyPass = take('--pass');
const max = Number(take('--max') ?? 3);
const list = flag('--list');
const complete = flag('--complete');
const dir = path.resolve(take('--dir') ?? fixturesDir);
const [oracleDir, bin, ...names] = args;
const index = JSON.parse(fs.readFileSync(path.join(oracleDir, mode, 'index.json'), 'utf8'));
const files = names.length ? index.files.filter((f) => names.some((n) => f.includes(n))) : index.files;
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'rcc-compare-'));

// A crash ends the process: what it was doing is noted and the rest goes on in another. The files go in
// groups, because the dump of a project does not fit in a string.
const crashed = [];
let got = new Map();
function* dumps() {
for (let left = files; left.length; ) {
	const rest = left.slice(0, 100);
	got = new Map();
	const input = path.join(work, 'list');
	fs.writeFileSync(input, rest.map((f) => `${path.join(dir, f)}\t/fixtures/${lintName(f)}\n`).join(''));
	const run = spawnSync(bin, ['dump', mode, input, ...(userOpts ? [userOpts] : [])], { encoding: 'utf8', maxBuffer: 1 << 30, timeout: 600000 });
	const parts = run.stdout.split(/^@@file \/fixtures\//m).slice(1);
	for (const [k, part] of parts.entries()) got.set(rest[k], part.slice(part.indexOf('\n') + 1));
	left = left.slice(Math.max(parts.length, 1));
	if (parts.length < rest.length || run.status !== 0) {
		const last = Math.max(parts.length - 1, 0);
		crashed.push(`${rest[last]}: ${run.signal ?? ''} ${run.stderr.split('\n').slice(0, 3).join(' | ')}`);
		got.delete(rest[last]);
	}
	yield* got.keys();
}
fs.rmSync(work, { recursive: true });
}

// sections gives the passes, the errors and the events of a dump.
function sections(text) {
	const result = { functions: [], events: [], skipped: null };
	let target = null, buffer = [];
	const flush = () => {
		if (target) target.set(target.key, buffer.join('\n').trimEnd());
		target = null;
		buffer = [];
	};
	for (const line of text.split('\n')) {
		if (line.startsWith('@@')) {
			if (target || buffer.length === 0 || line.startsWith('@@events')) flush();
			const [kind, name] = [line.slice(2).split(' ')[0], line.slice(line.indexOf(' ') + 1)];
			if (kind === 'fn') result.functions.push({ passes: new Map(), errors: new Map() });
			else if (kind === 'skipped') result.skipped = name;
			else {
				target = kind === 'events' ? new Map() : result.functions.at(-1)[kind === 'pass' ? 'passes' : 'errors'];
				target.key = kind === 'events' ? 'events' : name;
				if (kind === 'events') result.eventsMap = target;
			}
			continue;
		}
		buffer.push(line);
	}
	flush();
	result.events = (result.eventsMap?.get('events') ?? '').split('\n').filter(Boolean);
	return result;
}

const rows = new Map();
const row = (name) => {
	if (!rows.has(name)) rows.set(name, { equal: 0, different: 0, 'not run': 0, extra: 0, files: new Set() });
	return rows.get(name);
};
const order = [];
const mine = new Set(['start']);
let lastPass = null;
const parsed = new Map();
const unparsed = [];
for (const file of dumps()) {
	const theirs = sections(zlib.gunzipSync(fs.readFileSync(path.join(oracleDir, mode, `${file}.gz`))).toString());
	const ours = sections(got.get(file));
	if (ours.skipped != null && !(file in index.babel)) unparsed.push(`${file}: ${ours.skipped}`);
	if (ours.skipped == null && file in index.babel) unparsed.push(`${file}: Babel gives ${index.babel[file]}`);
	parsed.set(file, [theirs, ours]);
	for (const [n, fn] of ours.functions.entries()) {
		for (const [pass, text] of fn.passes) {
			mine.add(pass);
			// The equal texts are not kept.
			if (theirs.functions[n]?.passes.get(pass) === text) {
				theirs.functions[n].passes.set(pass, '');
				fn.passes.set(pass, '');
			}
			if (!lastPass || (fn.passes.size > (lastPass.size ?? 0))) lastPass = { name: [...fn.passes.keys()].at(-1), size: fn.passes.size };
		}
	}
}

// split of a stored error: the key order is the same on both sides, so the JSON is normalized only once.
const normal = (json) => {
	const value = JSON.parse(json);
	return JSON.stringify([value.kind, value.after, value.category, value.loc, value.message, value.suggestions, value.name, value.reason]);
};
let shown = 0;
function show(title, a, b) {
	if (shown++ >= max) return;
	const x = (a ?? '').split('\n'), y = (b ?? '').split('\n');
	let at = 0;
	while (at < x.length && at < y.length && x[at] === y[at]) at++;
	console.log(`--- ${title}, line ${at + 1}\n${x.slice(Math.max(0, at - 2), at + 4).map((l) => `  oracle | ${l}`).join('\n')}\n${y.slice(Math.max(0, at - 2), at + 4).map((l) => `  veslint| ${l}`).join('\n')}`);
}
const problems = [];
for (const [file, [theirs, ours]] of parsed) {
	for (const [n, fn] of theirs.functions.entries()) {
		const other = ours.functions[n];
		for (const [pass, text] of fn.passes) {
			if (!order.includes(pass)) order.push(pass);
			const r = row(pass);
			const value = other?.passes.get(pass);
			const state = value === undefined ? 'not run' : value === text ? 'equal' : 'different';
			r[state]++;
			if (state === 'different' || (state === 'not run' && mine.has(pass))) r.files.add(file);
			if (state === 'different' && pass === onlyPass) show(`${file} fn ${n} ${pass}`, text, value);
			if (state === 'not run' && mine.has(pass) && pass === onlyPass) problems.push(`${file} fn ${n}: ${pass} not run; events: ${ours.events.join(' ').slice(0, 300)}`);
		}
		for (const pass of other?.passes.keys() ?? []) if (!fn.passes.has(pass)) { row(pass).extra++; row(pass).files.add(file); }
		const errors = new Set([...fn.errors.keys(), ...(other?.errors.keys() ?? [])]);
		for (const pass of errors) {
			if (!mine.has(pass)) continue;
			const r = row('errors recorded');
			const [a, b] = [fn.errors.get(pass), other?.errors.get(pass)].map((t) => (t ? t.split('\n').map(normal).join('\n') : ''));
			r[a === b ? 'equal' : 'different']++;
			if (a !== b) {
				r.files.add(file);
				if (onlyPass === 'errors') show(`${file} fn ${n} errors ${pass}`, a, b);
			}
		}
	}
	if (ours.functions.length !== theirs.functions.length) row('functions compiled').files.add(file);
	row('functions compiled')[ours.functions.length === theirs.functions.length ? 'equal' : 'different']++;
	const counted = (json) => complete || (JSON.parse(json).kind === 'CompileError' && mine.has(JSON.parse(json).after) && JSON.parse(json).after !== lastPass?.name);
	const a = theirs.events.filter(counted).map(normal), b = ours.events.filter(counted).map(normal);
	// What a pass records is lost when a later one throws.
	const recorded = new Set(theirs.functions.flatMap((fn) => [...fn.errors.values()].flatMap((t) => t.split('\n').map((l) => { const v = JSON.parse(l); return JSON.stringify([v.category, v.loc, v.message]); }))));
	const missing = complete ? (a.join('\n') === b.join('\n') ? [] : a) : a.filter((e) => !b.includes(e));
	const extra = complete ? [] : b.filter((e) => !a.includes(e) && !recorded.has(JSON.stringify([2, 3, 4].map((k) => JSON.parse(e)[k]))));
	const r = row('events (files)');
	r[missing.length || extra.length ? 'different' : 'equal']++;
	if (missing.length || extra.length) {
		r.files.add(file);
		if (onlyPass === 'events') show(`${file} events`, missing.join('\n'), complete ? b.join('\n') : extra.join('\n'));
	}
}
const names_ = [...order, ...[...rows.keys()].filter((n) => !order.includes(n))];
console.log(`${files.length} files, mode ${mode}`);
console.log(`${'pass'.padEnd(52)} ${'equal'.padStart(6)} ${'different'.padStart(9)} ${'not run'.padStart(8)} ${'extra'.padStart(6)}`);
for (const name of names_) {
	const r = rows.get(name);
	console.log(`${name.padEnd(52)} ${String(r.equal).padStart(6)} ${String(r.different).padStart(9)} ${String(r['not run']).padStart(8)} ${String(r.extra).padStart(6)}`);
	if (list && r.files.size) console.log([...r.files].map((f) => `    ${f}`).join('\n'));
}
for (const p of problems.slice(0, max)) console.log(p);
if (unparsed.length) console.log(`\nparsed by only one of the two parsers (${unparsed.length}):\n${unparsed.slice(0, 40).join('\n')}`);
if (crashed.length) console.log(`\ncrashed (${crashed.length}):\n${crashed.slice(0, 20).join('\n')}`);
const bad = [...rows].some(([name, r]) => r.different || r.extra || (r['not run'] && mine.has(name)));
process.exitCode = bad || crashed.length || unparsed.length ? 1 : 0;
