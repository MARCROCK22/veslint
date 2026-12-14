// The oracle of the React Compiler port (react_compiler/): the compiler bundled in
// eslint-plugin-react-hooks 7.1.1, loaded from its own file with two changes made in memory:
// - `debugLogIRs` of the logger is ours, so the IR can be printed after every pass;
// - the module also exports the internals the scripts here need (`__rcc`). `resetShapes` makes the ids
//   of the types a file defines (`<generated_111>`) start again for every file; the counter is the
//   process's.
// PrintReactiveFunction is not in the bundle (nothing there prints reactive functions): it is taken
// from the repository's TypeScript, with its types stripped, and bound to the bundle's functions.
import fs from 'node:fs';
import path from 'node:path';
import Module, { createRequire, stripTypeScriptTypes } from 'node:module';

process.removeAllListeners('warning');
export const root = path.resolve(import.meta.dirname, '../..');
export const upstream = path.join(root, 'build/upstream');
const modules = path.join(upstream, 'react-plugins/node_modules');
const bundle = path.join(modules, 'eslint-plugin-react-hooks/cjs/eslint-plugin-react-hooks.development.js');
const compilerSource = path.join(upstream, 'react-repo/compiler/packages/babel-plugin-react-compiler/src');
export const fixturesDir = path.join(compilerSource, '__tests__/fixtures/compiler');
export const requireReact = createRequire(path.join(modules, 'x.js'));

function replaceOnce(text, from, to) {
	const at = text.indexOf(from);
	if (at < 0 || text.indexOf(from, at + 1) >= 0) throw new Error(`the bundle changed: ${JSON.stringify(from)}`);
	return text.replace(from, () => to);
}

const exported = ['runReactCompiler', 'runReactCompilerImpl', 'mayContainReactCode', 'printFunction', 'printHIR', 'printIdentifier',
	'printInstructionValue', 'printPlace', 'printSourceLocation', 'printType', 'printDependency',
	'CompilerError', 'GeneratedSource', 'LintRules', 'EnvironmentConfigSchema', 'parsePluginOptions',
	'DEFAULT_SHAPES', 'DEFAULT_GLOBALS', 'Environment'];

function loadModule(file, change) {
	const m = new Module(file);
	m.filename = file;
	m.paths = Module._nodeModulePaths(path.dirname(file));
	m._compile(change(fs.readFileSync(file, 'utf8')), file);
	return m.exports;
}

export const published = loadModule(bundle, (text) => text);

const patched = loadModule(bundle, (text) => {
	text = replaceOnce(text, 'options.logger = {\n        logEvent: (eventFilename, event) => {', 'options.logger = {\n        debugLogIRs: (value) => { var _a; (_a = module.exports.__rcc.onIR) === null || _a === void 0 ? void 0 : _a.call(null, value); },\n        logEvent: (eventFilename, event) => {');
	return replaceOnce(text, 'module.exports = plugin;\n', `module.exports = plugin;\nconst __anonStart = nextAnonId;\nmodule.exports.__rcc = { onIR: null, resetShapes: () => { nextAnonId = __anonStart; }, ${exported.map((n) => `${n}: typeof ${n} === 'undefined' ? undefined : ${n}`).join(', ')} };\n`);
});

export const rcc = patched.__rcc;

function loadReactivePrinter() {
	const file = path.join(compilerSource, 'ReactiveScopes/PrintReactiveFunction.ts');
	const text = stripTypeScriptTypes(fs.readFileSync(file, 'utf8')).replace(/^import [^;]*;/gm, '').replace(/^export /gm, '');
	const names = ['CompilerError', 'GeneratedSource', 'printFunction', 'printIdentifier', 'printInstructionValue', 'printPlace', 'printSourceLocation', 'printType'];
	const assertExhaustive = (_, message) => { throw new Error(message); };
	return new Function('assertExhaustive', ...names, `${text}\nreturn { printReactiveFunctionWithOutlined, printReactiveScopeSummary };`)(assertExhaustive, ...names.map((n) => rcc[n]));
}
const reactivePrinter = loadReactivePrinter();

// printFunctionWithOutlined of PrintHIR.ts, which the bundle drops.
export function printFunctionWithOutlined(fn) {
	const output = [rcc.printFunction(fn)];
	for (const outlined of fn.env.getOutlinedFunctions()) output.push(`\nfunction ${outlined.fn.id}:\n${rcc.printHIR(outlined.fn.body)}`);
	return output.join('\n');
}

export function printIR(value) {
	switch (value.kind) {
		case 'hir': return printFunctionWithOutlined(value.value);
		case 'reactive': return reactivePrinter.printReactiveFunctionWithOutlined(value.value);
		case 'debug': return value.value;
		default: return '';
	}
}

const tsParser = requireReact('@typescript-eslint/parser');
const babelParser = requireReact('@babel/parser');

// sourceCodeOf is what the plugin reads of ESLint's SourceCode, or a string: why ESLint cannot lint
// the file as TypeScript.
export function sourceCodeOf(text, filename) {
	text = text.replace(/^﻿/, '');
	let ast;
	try {
		ast = tsParser.parseForESLint(text, { filePath: filename, range: true, loc: true, comment: true, tokens: false, sourceType: 'module', ecmaFeatures: { jsx: filename.endsWith('x') } }).ast;
	} catch (error) {
		return `typescript-eslint: ${error.message}`;
	}
	return { text, ast, getAllComments: () => ast.comments };
}

export function babelError(text, filename) {
	try {
		babelParser.parse(text, { sourceFilename: filename, sourceType: 'unambiguous', plugins: ['typescript', 'jsx'] });
	} catch (error) {
		return error.message;
	}
	return null;
}

const locText = (loc) => (loc == null || typeof loc === 'symbol' ? null : [loc.start.line, loc.start.column, loc.end.line, loc.end.column]);

export function detailJson(detail, text) {
	return {
		category: detail.category,
		loc: locText(detail.primaryLocation()),
		message: detail.printErrorMessage(text, { eslint: true }),
		suggestions: (detail.suggestions ?? []).map((s) => ({ op: s.op, range: s.range, text: s.text ?? '', description: s.description })),
	};
}

function eventJson(event, text, tags) {
	switch (event.kind) {
		case 'CompileError': return { kind: event.kind, after: tags.get(event.detail) ?? '', ...detailJson(event.detail, text) };
		case 'CompileSuccess': return { kind: event.kind, loc: locText(event.fnLoc), name: event.fnName };
		case 'CompileSkip': return { kind: event.kind, loc: locText(event.loc), reason: event.reason };
		case 'CompileUnexpectedThrow': return { kind: event.kind, loc: locText(event.fnLoc), data: event.data };
		case 'PipelineError': return { kind: event.kind, loc: locText(event.fnLoc), data: event.data.split('\n')[0] };
		default: return { kind: 'Thrown', data: String(event.message ?? event).split('\n')[0] };
	}
}

// compile runs the compiler on a file as the rules of the plugin do (mode `infer`), or on every
// function of the top level whatever their names (mode `all`: `compilationMode: 'all'`, and the
// check of the names the plugin makes first is skipped). Gives the dump the scripts here compare:
//   @@fn <n>            one per compiled function
//   @@pass <name>       the IR after the pass; the second time a pass runs it is `<name> (2)`
//   @@errors <name>     the errors recorded between the pass before and this one
//   @@events            one JSON per line
// An error says after which pass it was recorded or thrown.
export function compile(text, filename, mode, userOpts = {}) {
	const sourceCode = sourceCodeOf(text, filename);
	if (typeof sourceCode === 'string') return { skipped: sourceCode };
	text = sourceCode.text;
	rcc.resetShapes();
	const bad = babelError(text, filename);
	const out = [];
	const tags = new Map();
	let last = 'start';
	let functions = 0;
	let env = null;
	let fresh = [];
	let passes = new Map();
	const seen = () => {
		for (const d of env == null ? [] : env.aggregateErrors().details) {
			if (tags.has(d)) continue;
			tags.set(d, last);
			fresh.push(d);
		}
	};
	rcc.onIR = (value) => {
		if (value.kind === 'debug' && value.name === 'EnvironmentConfig') {
			seen();
			env = null;
			fresh = [];
			passes = new Map();
			last = 'start';
			out.push(`@@fn ${functions++}`);
			return;
		}
		env = value.value?.env ?? env;
		seen();
		passes.set(value.name, (passes.get(value.name) ?? 0) + 1);
		const name = passes.get(value.name) > 1 ? `${value.name} (${passes.get(value.name)})` : value.name;
		if (fresh.length > 0) out.push(`@@errors ${name}`, ...fresh.map((d) => JSON.stringify(detailJson(d, text))));
		fresh = [];
		last = name;
		if (value.kind === 'ast') return;
		let printed;
		try {
			printed = printIR(value);
		} catch (error) {
			printed = `<print failed: ${error.message}>`;
		}
		out.push(`@@pass ${name}`, printed);
	};
	const options = mode === 'all' ? { compilationMode: 'all', ...userOpts } : userOpts;
	let result;
	try {
		const events = [];
		const logger = {
			logEvent(_, event) {
				if (event.kind === 'CompileError') {
					seen();
					// FindContextIdentifiers and the look for suppressions run before the first text of their function.
					const early = event.detail.reason?.startsWith('[FindContextIdentifiers]') || event.detail.category === 'Suppression';
					if (!tags.has(event.detail)) tags.set(event.detail, early ? 'start' : last);
					// The errors of logErrors are logged in the middle of the passes: the last one stays.
					events.push(event);
				} else {
					events.push(event);
				}
			},
		};
		if (mode !== 'all' && !rcc.mayContainReactCode(sourceCode)) {
			result = { events: [] };
		} else {
			result = rcc.runReactCompilerImpl({ sourceCode, filename, userOpts: { ...options, logger } });
		}
	} finally {
		rcc.onIR = null;
	}
	out.push('@@events', ...result.events.map((e) => JSON.stringify(eventJson(e, text, tags))));
	return { dump: out.join('\n') + '\n', babel: bad, events: result.events, functions, text, sourceCode };
}

export function listFiles(dir) {
	return fs.readdirSync(dir, { recursive: true }).filter((f) => /\.(js|jsx|mjs|ts|tsx)$/.test(f)).sort((a, b) => (a < b ? -1 : 1));
}

// lintName is the name a fixture is linted with: ESLint lints it as TypeScript.
export const lintName = (file) => file.replace(/\.(js|jsx|mjs)$/, '$&.tsx');
