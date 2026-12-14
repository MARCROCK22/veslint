module react_compiler

import estree
import json2
import math
import treesitter

// The whole of the module is compared with upstream's by tests/react-compiler (the text of the IR
// after every pass, over the fixtures of the React Compiler); these are the parts that can be read on
// their own, and the files that must not stop a run. The expected values of the functions of
// JavaScript are Node's.

fn parse(src string) estree.EsTree {
	p := treesitter.new_tsx_parser() or { panic(err) }
	tree := p.parse(src) or { panic(err) }
	return estree.convert(treesitter.root_node(tree), src, true) or { panic(err) }
}

fn lint_text(src string, filename string, options Options) Result {
	t := parse(src)
	return lint(&t, src, filename, options, [])
}

// messages are the first line of each error, with its position.
fn messages(result Result) []string {
	mut out := []string{}
	for event in result.events {
		if event.kind == .compile_error {
			loc := event.detail.primary_location()
			out << '${loc.start_line}:${loc.start_column} ${event.detail.category.text()}: ${event.detail.reason}'
		}
	}
	return out
}

fn test_number_string() {
	for x, want in {
		'0':      '0'
		'-0':     '0'
		'0.1':    '0.1'
		'1e21':   '1e+21'
		'1.5e-7': '1.5e-7'
	} {
		assert js_number_string(x.f64()) == want
	}
	assert js_number_string(123456789012345680000.0) == '123456789012345680000'
	assert js_number_string(0.000001) == '0.000001'
	assert js_number_string(5e-324) == '5e-324'
	assert js_number_string(1.7976931348623157e308) == '1.7976931348623157e+308'
	assert js_number_string(math.nan()) == 'NaN'
	assert js_number_string(math.inf(-1)) == '-Infinity'
}

fn test_string_to_number() {
	for text, want in {
		'':          '0'
		' 12 ':      '12'
		'0x1F':      '31'
		'0b101':     '5'
		'0o17':      '15'
		'1e3':       '1000'
		'1_000':     'NaN'
		'abc':       'NaN'
		'+5':        '5'
		'-0x1':      'NaN'
		'Infinity':  'Infinity'
		'-Infinity': '-Infinity'
		'.5':        '0.5'
		'5.':        '5'
		' 7﻿':       '7'
		'1n':        'NaN'
		'0x':        'NaN'
	} {
		assert js_number_string(js_string_to_number(text)) == want, text
	}
}

fn test_operators() {
	assert js_to_uint32(-1) == u32(4294967295)
	assert js_to_uint32(4294967296) == 0
	assert js_to_uint32(1e21) == u32(3735027712)
	assert js_to_uint32(math.nan()) == 0
	assert js_to_int32(1e21) == i32(-559939584)
	assert js_to_int32(-2147483649) == i32(2147483647)
	assert js_number_string(js_remainder(-5, 3)) == '-2'
	assert js_number_string(js_remainder(5.5, 2)) == '1.5'
	assert js_number_string(js_remainder(1, 0)) == 'NaN'
	assert js_number_string(js_remainder(3, math.inf(1))) == '3'
	assert js_number_string(js_power(math.nan(), 0)) == '1'
	assert js_number_string(js_power(1, math.inf(1))) == 'NaN'
	assert js_number_string(js_power(0, -1)) == 'Infinity'
	assert loose_equals(primitive_number(1), PrimitiveValue{ kind: .string_, str: ' 1 ' })
	assert !loose_equals(primitive_number(0), PrimitiveValue{ kind: .null })
	assert loose_equals(PrimitiveValue{ kind: .undefined }, PrimitiveValue{ kind: .null })
	assert !loose_equals(primitive_number(math.nan()), primitive_number(math.nan()))
}

fn test_text() {
	assert json_string('a"\\\n \u0007é😀</') == '"a\\"\\\\\\n \\u0007é😀</"'
	assert utf16_len('é😀 ') == 4
	assert js_trim(' ﻿ a\t') == 'a'
	assert is_hook_name('useA') && is_hook_name('use') == false && !is_hook_name('user')
	assert is_valid_identifier('café') && !is_valid_identifier('class') && !is_valid_identifier('1a')
	assert split_lines('a\r\nb\nc') == ['a', 'b', 'c']
}

fn test_code_frame() {
	lines := split_lines('const a = 1;\n\tconst bé😀 = f(\n  x,\n  y\n);\r\nlast')
	one := SourceLocation{
		start_line:   2
		start_column: 8
		end_line:     2
		end_column:   10
	}
	assert print_code_frame(lines, one, 'msg') == '  1 | const a = 1;\n> 2 | \tconst bé😀 = f(\n    | \t       ^^ msg\n  3 |   x,\n  4 |   y\n  5 | );'
	several := SourceLocation{
		...one
		end_line:   5
		end_column: 1
	}
	assert print_code_frame(lines, several, 'msg') == '  1 | const a = 1;\n> 2 | \tconst bé😀 = f(\n    | \t       ^^^^^^^^\n> 3 |   x,\n    | ^^^^\n> 4 |   y\n    | ^^^^\n> 5 | );\n    | ^^ msg\n  6 | last'
	last := SourceLocation{
		start_line: 6
		end_line:   6
		end_column: 4
	}
	assert print_code_frame(lines, last, 'msg') == '  4 |   y\n  5 | );\n> 6 | last\n    | ^^^^ msg'
}

fn test_options() {
	assert parse_options([]).compilation_mode == .infer
	given := json2.decode[json2.Any]('{"compilationMode": "ALL", "eslintSuppressionRules": ["a/b"], "target": "18", "unknown": 1,
		"environment": {"validateHooksUsage": false, "validateNoCapitalizedCalls": ["Foo"], "customMacros": ["cx"]}}')!
	o := parse_options([given])
	assert o.compilation_mode == .all
	assert o.has_eslint_suppression && o.eslint_suppression_rules == ['a/b']
	assert !o.environment.validate_hooks_usage && o.environment.validate_capitalized_calls
	assert o.environment.capitalized_calls_allowed == ['Foo'] && o.environment.custom_macros == ['cx']
	assert o.reads_comments() && !parse_options([]).reads_comments()
	bogus := json2.decode[json2.Any]('{"compilationMode": "some", "sources": 3}')!
	assert parse_options([bogus]).compilation_mode == .unknown
	assert !parse_options([bogus]).has_sources
}

const conditional_hook = 'function Component(props) {
  if (props.a) {
    useEffect(() => {});
  }
  return <div />;
}
'

fn test_events() {
	result := lint_text(conditional_hook, '/a.tsx', Options{})
	assert messages(result) == [
		'3:4 Hooks: Hooks must always be called in a consistent order, and may not be called conditionally. See the Rules of Hooks (https://react.dev/warnings/invalid-hook-call-warning)',
	]
	message := result.events.filter(it.kind == .compile_error)[0].detail.message(split_lines(conditional_hook),
		'/a.tsx')
	assert message.contains('\n\n/a.tsx:3:5\n')
	// hermes-parser's locations have no file name.
	assert !result.events.filter(it.kind == .compile_error)[0].detail.message(split_lines(conditional_hook),
		'/a.mts').contains('/a.mts')
}

fn test_what_is_compiled() {
	// Nothing has the name of a component or a hook.
	assert lint_text('export function f(a) { return a; }', '/a.ts', Options{}).events.len == 0
	// Neither JSX nor hooks inside: not a component.
	assert lint_text('function Component(a) { return a; }', '/a.ts', Options{}).events.len == 0
	assert lint_text('function Component(a) { return a; }', '/a.ts', Options{
		compilation_mode: .all
	}).events.len == 1
	// An unknown mode stops at the first function without a directive.
	assert lint_text(conditional_hook, '/a.tsx', Options{
		compilation_mode: .unknown
	}).events.len == 0
}

fn test_rejected_by_hermes() {
	src := 'const useA = (a: number) => useState<string>(a);'
	assert lint_text(src, '/a.ts', Options{}).events.len == 1
	assert lint_text(src, '/a.mts', Options{}).skipped == 'hermes-parser'
}

// Code nested as deep as Node cannot read it gives no report; what is below that is compiled.
fn test_deep_code() {
	for n in [50, 2500] {
		for expression in ['props' + '.a'.repeat(n), 'props' + '?.a'.repeat(n),
			'['.repeat(n / 5) + ']'.repeat(n / 5), 'a = '.repeat(n) + '1'] {
			result := lint_text('function Component(props) { let a; const x = ${expression}; return <div>{x}</div>; }',
				'/a.tsx', Options{})
			if n == 50 {
				assert result.events.len == 1 && result.skipped == '', expression
			}
		}
	}
}

// errors_of are the errors of the body of a component, without the positions. What the tests below expect
// is what the plugin gives.
fn errors_of(body string, environment string) ![]string {
	given := json2.decode[json2.Any]('{"environment": {${environment}}}')!
	src := 'import {useCallback, useEffect, useMemo, useRef, useState} from "react";\nfunction Component(props) {\n${body}\n}\n'
	return messages(lint_text(src, '/a.tsx', parse_options([given]))).map(it.all_after(' '))
}

// What each validation after the inference of mutation and aliasing reports.
fn test_validations() {
	assert errors_of('props.a = 1; return <div />;', '')! == [
		'Immutability: This value cannot be modified',
	]
	assert errors_of('let a = 1; const f = () => { a = 2; }; return <div onClick={f}>{a}</div>;', '')! == [
		'Immutability: Cannot reassign variable after render completes',
		'Immutability: Cannot modify local variables after render completes',
	]
	assert errors_of('const r = useRef(null); return <div>{r.current}</div>;', '')! == [
		'Refs: Cannot access refs during render',
	]
	assert errors_of('const [a, setA] = useState(0); setA(1); return <div>{a}</div>;', '')! == [
		'RenderSetState: Cannot call setState during render',
	]
	assert errors_of('try { return <div />; } catch { return null; }', '')! == [
		'ErrorBoundaries: Avoid constructing JSX within try/catch',
	]
	assert errors_of('const A = props.make(); return <A />;', '')! == [
		'StaticComponents: Cannot create components during render',
	]
	effect := 'const [a, setA] = useState(0); useEffect(() => { setA(props.b); }, [props.b]); return <div>{a}</div>;'
	assert errors_of(effect, '')! == [
		'EffectSetState: Calling setState synchronously within an effect can trigger cascading renders',
	]
	assert errors_of(effect, '"validateNoDerivedComputationsInEffects_exp": true, "validateNoSetStateInEffects": false')! == [
		'EffectDerivationsOfState: You might not need an effect. Derive values in render, not effects.',
	]
}

fn test_exhaustive_dependencies() {
	memo := 'const a = useMemo(() => [props.b.c, props.z, props.a?.x], [props.b.c.d, props.z]); return <div>{a}</div>;'
	src := 'import {useMemo} from "react";\nfunction Component(props) {\n${memo}\n}\n'
	result := lint_text(src, '/a.tsx', Options{})
	d := result.events.filter(it.kind == .compile_error)[0].detail
	assert d.category == .memo_dependencies
	assert d.reason == 'Found missing/extra memoization dependencies'
	assert d.details.map(it.message) == [
		'Missing dependency `props.a?.x`',
		'Missing dependency `props.b.c`',
		'Overly precise dependency `props.b.c.d`, use `props.b.c` instead',
		'Inferred dependencies: `[props.z, props.a?.x, props.b.c]`',
	]
	assert d.suggestions.len == 1
	assert src[d.suggestions[0].start..d.suggestions[0].end] == '[props.b.c.d, props.z]'
	assert d.suggestions[0].text == '[props.z, props.a?.x, props.b.c]'
	// hermes-parser's locations have no index: no suggestion and no hint.
	hermes := lint_text(src.replace('<div>{a}</div>', 'a'), '/a.mts', Options{})
	other := hermes.events.filter(it.kind == .compile_error)[0].detail
	assert other.suggestions.len == 0 && other.details.len == 3
	effect := 'useEffect(() => { props.f(); }, []); return <div />;'
	assert errors_of(effect, '')!.len == 0
	for mode, found in {
		'all':          1
		'missing-only': 1
		'extra-only':   0
	} {
		assert errors_of(effect, '"validateExhaustiveEffectDependencies": "${mode}"')!.len == found, mode
	}
}

// Many variables that take the values of the ones before, in branches and loops.
fn test_large_functions() {
	n := 100
	for part in ['if (props.a) { x = [x]; }', 'for (const b of props.a) { x = foo(x, b); }',
		'try { x = foo(x); } catch (e) { x = [e]; }'] {
		src := 'function Component(props) { let x = {}; ${part.repeat(n)} return <div a={x} />; }'
		assert lint_text(src, '/a.tsx', Options{}).events.len > 0
	}
	mut closures := 'const f0 = () => props.a;\n'
	for i in 1 .. 1000 {
		closures += 'const f${i} = () => f${i - 1}();\n'
	}
	src := 'function Component(props) { ${closures} return <div onClick={f999} />; }'
	assert lint_text(src, '/a.tsx', Options{}).events.len > 0
}
