// Pins what ESLint gives on the React Compiler's own test cases with every rule of the compiler on:
//
//   node tests/react-compiler-lint/pin.mjs
//
// The cases are the inputs of babel-plugin-react-compiler's fixtures at eslint-plugin-react-hooks 7.1.1
// (the ones that can be linted as TypeScript: a .js file is linted as .tsx, as tests/react-compiler
// does), the files of own/ and the cases of the plugin's own ReactCompilerRule*-test.ts. cases.json has them, with the lines
// that `veslint --fixes` must print for each set of options, with the file's path (the messages have it) as
// its name; check.py compares.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fixturesDir, lintName, listFiles, root, upstream } from '../react-compiler/oracle_lib.mjs';

const require = createRequire(path.join(upstream, 'react-plugins/package.json'));
const { Linter } = require('eslint');
const parser = require('@typescript-eslint/parser');
const reactHooks = require('eslint-plugin-react-hooks');

const sets = {
	default: null,
	all: { compilationMode: 'all', environment: { validateExhaustiveEffectDependencies: 'all', validateNoDerivedComputationsInEffects_exp: true } },
	suppressions: { environment: { validateHooksUsage: false, validateExhaustiveMemoizationDependencies: false }, eslintSuppressionRules: ['react-hooks/exhaustive-deps', 'react-hooks/rules-of-hooks', 'no-console'] },
};
const classic = ['rules-of-hooks', 'exhaustive-deps', 'component-hook-factories'];
const names = Object.keys(reactHooks.rules).filter((name) => !classic.includes(name));
const rulesOf = (options) => Object.fromEntries(names.map((name) => [`react-hooks/${name}`, options ? ['error', options] : 'error']));

// The cases of the plugin's tests: the `code` of each one, read from the text of the file (they are
// literals; `normalizeIndent` takes the indentation of the first line away).
function pluginCases(file) {
	const text = fs.readFileSync(path.join(upstream, 'react-repo/packages/eslint-plugin-react-hooks/__tests__', file), 'utf8');
	const list = [];
	for (const m of text.matchAll(/code: (normalizeIndent)?`((?:[^`\\]|\\.)*)`/g)) {
		let code = new Function(`return \`${m[2]}\``)();
		if (m[1]) {
			const pad = code.split('\n')[1]?.match(/\s+/)?.[0] ?? '';
			code = code.split('\n').map((line) => line.slice(pad.length)).join('\n');
		}
		list.push([`plugin/${file.replace(/-test\.ts$/, '')}-${list.length}.tsx`, code]);
	}
	return list;
}

const own = path.join(root, 'tests/react-compiler-lint/own');
const field = (s) => s.replaceAll('\\', '\\\\').replaceAll('\n', '\\n').replaceAll('\r', '\\r').replaceAll('\t', '\\t');
const linter = new Linter({ configType: 'flat', cwd: root });
const inputs = [
	...listFiles(fixturesDir).map((file) => [lintName(file), fs.readFileSync(path.join(fixturesDir, file), 'utf8')]),
	...fs.readdirSync(own).sort().map((file) => [`own/${file}`, fs.readFileSync(path.join(own, file), 'utf8')]),
	...pluginCases('ReactCompilerRuleTypescript-test.ts'),
	...pluginCases('ReactCompilerRuleFlow-test.ts'),
];
const cases = [];
const skipped = [];
const count = {};
for (const [name, code] of inputs) {
	const expected = {};
	let fatal = false;
	for (const [set, options] of Object.entries(sets)) {
		const messages = linter.verify(code, [{
			files: ['**/*.{ts,tsx,mts,cts}'], plugins: { 'react-hooks': reactHooks }, rules: rulesOf(options),
			languageOptions: { parser, parserOptions: { ecmaFeatures: { jsx: true } } },
			linterOptions: { reportUnusedDisableDirectives: 'off' },
		}], { filename: path.join(root, name) });
		fatal ||= messages.some((m) => m.fatal);
		const lines = messages.filter((m) => m.ruleId?.startsWith('react-hooks/')).map((m) => [
			`${m.line}:${m.column}`, m.ruleId, field(m.message),
			...(m.suggestions ?? []).flatMap((s) => ['suggestion', '', field(s.desc), ...s.fix.range, field(s.fix.text)]),
			...(m.endLine ? ['end', m.endLine, m.endColumn] : []),
		].join('\t').replaceAll(path.join(root, name), name));
		count[set] = (count[set] ?? 0) + lines.length;
		if (lines.length) expected[set] = lines.sort();
	}
	if (fatal) skipped.push(name);
	else cases.push({ name, code, expected });
}
const body = cases.map((c) => JSON.stringify(c)).join(',\n');
fs.writeFileSync(path.join(root, 'tests/react-compiler-lint/cases.json'), `{"rules": ${JSON.stringify(names)},\n"sets": ${JSON.stringify(sets)},\n"skipped": ${JSON.stringify(skipped)},\n"cases": [\n${body}\n]}\n`);
console.log(`${inputs.length} cases, ${skipped.length} are not TypeScript; reports: ${JSON.stringify(count)}`);
