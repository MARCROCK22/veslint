// Writes react_compiler/shapes_table.v: the shapes of objects and the types of globals of the React
// Compiler, read from the compiler bundled in eslint-plugin-react-hooks (DEFAULT_SHAPES and
// DEFAULT_GLOBALS), with the ids its anonymous shapes have there.
// Usage: node tools/gen_react_compiler_shapes.mjs
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { rcc } from '../tests/react-compiler/oracle_lib.mjs';

const root = path.resolve(import.meta.dirname, '..');
const V = process.env.V ?? 'v';
const q = (s) => `'${s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`;

function pick(table, value) {
	if (!Object.hasOwn(table, value)) throw new Error(`unknown value ${value}`);
	return `.${table[value]}`;
}
const effects = { '<unknown>': 'unknown', freeze: 'freeze', read: 'read', capture: 'capture', 'mutate-iterator?': 'conditionally_mutate_iterator', 'mutate?': 'conditionally_mutate', mutate: 'mutate', store: 'store' };
const valueKinds = { maybefrozen: 'maybe_frozen', frozen: 'frozen', primitive: 'primitive', global: 'global', mutable: 'mutable', context: 'context' };
const snake = (s) => s.replace(/-/g, '_').replace(/[A-Z]/g, (c, i) => (i ? '_' : '') + c.toLowerCase());
const enumOf = (names) => Object.fromEntries(names.map((n) => [n, snake(n)]));
const reasons = enumOf(['global', 'jsx-captured', 'hook-captured', 'hook-return', 'effect', 'known-return-signature', 'context', 'state', 'reducer-state', 'reactive-function-argument', 'other']);
const hookKinds = enumOf(['useContext', 'useState', 'useActionState', 'useReducer', 'useRef', 'useEffect', 'useLayoutEffect', 'useInsertionEffect', 'useMemo', 'useCallback', 'useTransition', 'useImperativeHandle', 'useEffectEvent', 'useOptimistic', 'Custom']);
const effectKinds = enumOf(['Freeze', 'Mutate', 'MutateTransitiveConditionally', 'Capture', 'Alias', 'Assign', 'Create', 'CreateFrom', 'ImmutableCapture', 'Apply']);
const knownKeys = new Set(['positionalParams', 'restParam', 'returnType', 'calleeEffect', 'returnValueKind', 'returnValueReason', 'aliasing', 'hookKind', 'noAlias', 'mutableOnlyIfOperandsAreMutable', 'impure', 'canonicalName', 'knownIncompatible']);

function type(t) {
	switch (t.kind) {
		case 'Primitive': return 'primitive_type()';
		case 'Poly': return 'poly_type()';
		case 'Object': return `object_type(${q(t.shapeId ?? '')})`;
		case 'Function': return `function_type(${q(t.shapeId ?? '')}, ${type(t.return)}, ${t.isConstructor})`;
		default: throw new Error(`type ${t.kind}`);
	}
}

const place = (p) => `signature_argument(${p.identifier.id})`;

function aliasingEffect(e) {
	const fields = [`kind: ${pick(effectKinds, e.kind)}`];
	for (const [key, value] of Object.entries(e)) {
		switch (key) {
			case 'kind': break;
			case 'from': case 'into': case 'receiver': case 'function': fields.push(`${key}: ${place(value)}`); break;
			case 'value': fields.push(typeof value === 'string' ? `value_kind: ${pick(valueKinds, value)}` : `value: ${place(value)}`); break;
			case 'reason': fields.push(`reason: ${pick(reasons, value)}`); break;
			case 'mutatesFunction': fields.push(`mutates_function: ${value}`); break;
			case 'args': fields.push(`args: [${value.map((a) => a.kind === 'Hole' ? 'PlaceItem{kind: .hole}' : a.kind === 'Spread' ? `PlaceItem{kind: .spread, place: ${place(a.place)}}` : `PlaceItem{place: ${place(a)}}`).join(', ')}]`); break;
			case 'loc': if (typeof value !== 'symbol') throw new Error('loc'); break;
			case 'signature': if (value !== null) throw new Error('signature'); break;
			default: throw new Error(`effect key ${key}`);
		}
	}
	return `&AliasingEffect{${fields.join(', ')}}`;
}

function signature(s) {
	const keys = Object.keys(s).filter((k) => s[k] !== undefined);
	for (const k of keys) if (!knownKeys.has(k)) throw new Error(`signature key ${k}`);
	const fields = [];
	if (s.positionalParams.length) fields.push(`positional_params: [${s.positionalParams.map((e) => 'Effect' + pick(effects, e)).join(', ')}]`);
	if (s.restParam !== null) fields.push('has_rest_param: true', `rest_param: ${pick(effects, s.restParam)}`);
	fields.push(`return_type: ${type(s.returnType)}`, `return_value_kind: ${pick(valueKinds, s.returnValueKind)}`);
	if (s.returnValueReason) fields.push('has_return_value_reason: true', `return_value_reason: ${pick(reasons, s.returnValueReason)}`);
	fields.push(`callee_effect: ${pick(effects, s.calleeEffect)}`);
	if (s.hookKind) fields.push(`hook_kind: ${pick(hookKinds, s.hookKind)}`);
	if (s.noAlias) fields.push('no_alias: true');
	if (s.mutableOnlyIfOperandsAreMutable) fields.push('mutable_only_if_operands_are_mutable: true');
	if (s.impure) fields.push('impure: true');
	if (s.knownIncompatible) fields.push(`known_incompatible: ${q(s.knownIncompatible)}`);
	if (s.canonicalName) fields.push(`canonical_name: ${q(s.canonicalName)}`);
	if (s.aliasing) {
		const a = s.aliasing;
		fields.push(`aliasing: &AliasingSignature{receiver: ${a.receiver}, params: ${a.params.length ? `[${a.params.join(', ')}]` : '[]int{}'}, rest: ${a.rest ?? 'no_id'}, returns: ${a.returns}, temporaries: ${a.temporaries.length ? `[${a.temporaries.map(place).join(', ')}]` : '[]&Place{}'}, effects: [${a.effects.map(aliasingEffect).join(', ')}]}`);
	}
	fields.push(`keys: ${q(keys.join(','))}`);
	return `&FunctionSignature{${fields.join(', ')}}`;
}

const out = [`module react_compiler

// Generated by tools/gen_react_compiler_shapes.mjs from the compiler bundled in eslint-plugin-react-hooks
// ${JSON.parse(fs.readFileSync(path.join(root, 'build/upstream/react-plugins/node_modules/eslint-plugin-react-hooks/package.json'), 'utf8')).version}. Do not edit.
`];
let last = -1;
const shapes = [...rcc.DEFAULT_SHAPES];
for (const [id] of shapes) last = Math.max(last, Number(/^<generated_(\d+)>$/.exec(id)?.[1] ?? -1));
out.push(`// first_anonymous_shape is the number of the first anonymous shape a file adds.
const first_anonymous_shape = ${last + 1}
`);
// Several functions: one with every shape is slow to compile.
const size = 30;
const parts = [];
for (let at = 0; at < shapes.length; at += size) {
	parts.push(`add_default_shapes_${parts.length}`);
	out.push(`fn ${parts.at(-1)}(mut r ShapeRegistry) {`);
	for (const [id, s] of shapes.slice(at, at + size)) {
		out.push(`\tr.shapes[${q(id)}] = &ObjectShape{`);
		if (s.properties.size) out.push(`\t\tproperties: {${[...s.properties].map(([k, t]) => `${q(k)}: ${type(t)}`).join('\n')}}`);
		if (s.functionType) out.push(`\t\tfunction_type: ${signature(s.functionType)}`);
		out.push('\t}');
	}
	out.push('}\n');
}
out.push(`// default_shapes gives a new registry with DEFAULT_SHAPES and DEFAULT_GLOBALS.
fn default_shapes() &ShapeRegistry {
	mut r := &ShapeRegistry{}
${parts.map((p) => `\t${p}(mut r)`).join('\n')}
${[...rcc.DEFAULT_GLOBALS].map(([k, t]) => `\tr.globals[${q(k)}] = ${type(t)}`).join('\n')}
	return r
}`);
const file = path.join(root, 'react_compiler/shapes_table.v');
fs.writeFileSync(file, out.join('\n') + '\n');
execFileSync(V, ['fmt', '-w', file], { stdio: 'inherit' });
console.log(`${shapes.length} shapes, ${rcc.DEFAULT_GLOBALS.size} globals -> react_compiler/shapes_table.v`);
