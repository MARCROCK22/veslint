// Writes what the React Compiler of eslint-plugin-react-hooks 7.1.1 gives for the fixtures of the
// compiler: the IR after every pass and the events (see compile in oracle_lib.mjs).
//
//   node tests/react-compiler/oracle.mjs <out dir> [--mode all|infer] [--dir <files>] [--options <json>] [fixture...]
//       <out dir>/<mode>/<fixture>.gz and <out dir>/<mode>/index.json (what was skipped, and why)
//       --options: the options of the rules, `context.options[0]`
//   node tests/react-compiler/oracle.mjs --show <fixture> [--mode …] [--pass <name>] [--fn <n>]
//       one fixture to the standard output
//   node tests/react-compiler/oracle.mjs --check [fixture...]
//       the events of the patched bundle are what the rules of the published one report
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { compile, detailJson, fixturesDir, lintName, listFiles, published, rcc, sourceCodeOf } from './oracle_lib.mjs';

const args = process.argv.slice(2);
function take(name) {
	const at = args.indexOf(name);
	if (at < 0) return null;
	return args.splice(at, 2)[1];
}
function flag(name) {
	const at = args.indexOf(name);
	if (at >= 0) args.splice(at, 1);
	return at >= 0;
}
const mode = take('--mode') ?? 'all';
const dir = path.resolve(take('--dir') ?? fixturesDir);
const userOpts = JSON.parse(take('--options') ?? '{}');
const pass = take('--pass');
const fn = take('--fn');
const read = (file) => fs.readFileSync(path.join(dir, file), 'utf8');
const virtual = (file) => `/fixtures/${lintName(file)}`;

if (flag('--show')) {
	const result = compile(read(args[0]), virtual(args[0]), mode, userOpts);
	if (result.skipped) console.log(`skipped: ${result.skipped}`);
	else {
		if (result.babel) console.log(`Babel: ${result.babel}`);
		let current = '', currentFn = '';
		const lines = result.dump.split('\n').filter((line) => {
			if (line.startsWith('@@fn')) currentFn = line.slice(5);
			if (line.startsWith('@@')) current = line.split(' ')[1] ?? line;
			if (line.startsWith('@@events')) currentFn = fn;
			return (pass == null || current === pass || line.startsWith('@@fn')) && (fn == null || currentFn === fn);
		});
		console.log(lines.join('\n'));
	}
} else if (flag('--check')) {
	// As ReactCompiler.ts: the rules of the published plugin report the CompileError events.
	const files = args.length ? args : listFiles(dir);
	let compared = 0, different = 0, reports = 0;
	for (const file of files) {
		const name = virtual(file);
		const sourceCode = sourceCodeOf(read(file), name);
		if (typeof sourceCode === 'string') continue;
		const got = [];
		for (const rule of rcc.LintRules) {
			const context = { sourceCode, filename: name, options: [], report: (r) => got.push(`${rule.category} ${JSON.stringify([r.loc.start.line, r.loc.start.column, r.loc.end.line, r.loc.end.column])} ${r.message}`) };
			published.rules[rule.name].create(context);
		}
		const { events } = compile(read(file), name, 'infer');
		const expected = events.filter((e) => e.kind === 'CompileError').map((e) => detailJson(e.detail, sourceCode.text)).filter((d) => d.loc != null).map((d) => `${d.category} ${JSON.stringify(d.loc)} ${d.message}`);
		compared++;
		reports += got.length;
		if (JSON.stringify(got.sort()) !== JSON.stringify(expected.sort())) {
			different++;
			console.log(`DIFFERENT ${file}`);
		}
	}
	console.log(`${compared} files, ${reports} reports of the published rules, ${different} files different`);
	process.exitCode = different ? 1 : 0;
} else {
	const out = path.join(path.resolve(args.shift()), mode);
	const files = args.length ? args : listFiles(dir);
	const index = { skipped: {}, babel: {}, files: [] };
	let functions = 0;
	for (const file of files) {
		const result = compile(read(file), virtual(file), mode, userOpts);
		if (result.skipped) {
			index.skipped[file] = result.skipped;
			continue;
		}
		if (result.babel) index.babel[file] = result.babel;
		index.files.push(file);
		functions += result.functions;
		const target = path.join(out, `${file}.gz`);
		fs.mkdirSync(path.dirname(target), { recursive: true });
		fs.writeFileSync(target, zlib.gzipSync(result.dump, { level: 6 }));
	}
	fs.mkdirSync(out, { recursive: true });
	if (!args.length) fs.writeFileSync(path.join(out, 'index.json'), JSON.stringify(index, null, 1));
	console.log(`${mode}: ${files.length} files; ${index.files.length} parse as TypeScript (${Object.keys(index.babel).length} of them not with Babel), ${Object.keys(index.skipped).length} do not; ${functions} functions compiled`);
}
