module react_compiler

import estree
import treesitter

// The passes on the reactive scopes are compared with upstream's by tests/react-compiler; these are the
// parts that can be read on their own, and what they report.

fn lint_source(src string, options Options) Result {
	p := treesitter.new_tsx_parser() or { panic(err) }
	tree := p.parse(src) or { panic(err) }
	t := estree.convert(treesitter.root_node(tree), src, true) or { panic(err) }
	return lint(&t, src, '/a.tsx', options, [])
}

// reports are the errors, as `line:column Category: reason`.
fn reports(src string) []string {
	return reports_with(src, Options{})
}

fn reports_with(src string, options Options) []string {
	mut out := []string{}
	for event in lint_source(src, options).events {
		if event.kind == .compile_error {
			loc := event.detail.primary_location()
			out << '${loc.start_line}:${loc.start_column} ${event.detail.category.text()}: ${event.detail.reason}'
		}
	}
	return out
}

fn new_scope(id int, start int, end int) &ReactiveScope {
	return &ReactiveScope{
		id:    id
		range: &MutableRange{start, end}
	}
}

fn new_identifier(id int, name string) &Identifier {
	return &Identifier{
		id:             id
		declaration_id: id
		name:           IdentifierName{
			kind:  if name == '' { .none_ } else { .named }
			value: name
		}
		mutable_range:  &MutableRange{}
		type_:          poly_type()
	}
}

fn test_scope_groups() {
	a, b, c, d := new_scope(0, 1, 2), new_scope(1, 2, 3), new_scope(2, 3, 4), new_scope(3,
		4, 5)
	mut g := ScopeGroups{}
	g.join(a, b)
	g.join(c, d)
	assert unsafe { g.find(b).id } == 0 && unsafe { g.find(d).id } == 2
	// The group of the first takes the other one.
	g.join(d, b)
	assert [a, b, c, d].map(unsafe { g.find(it).id }) == [2, 2, 2, 2]
	assert isnil(unsafe { g.find(new_scope(9, 1, 2)) })
	assert g.each().map(it.scope.id) == [0, 1, 2, 3]
}

fn test_sort_is_stable() {
	mut items := []NestedRange{}
	for i in 0 .. 100 {
		items << NestedRange{
			start: (i * 7) % 5
			end:   10 + (i * 3) % 4
			scope: new_scope(i, 0, 0)
		}
	}
	merge_sort_ranges(mut items)
	for i in 1 .. items.len {
		a, b := items[i - 1], items[i]
		assert a.start < b.start || (a.start == b.start && a.end > b.end)
			|| (a.start == b.start && a.end == b.end && a.scope.id < b.scope.id)
	}
}

// path is `a.b?.c` as a dependency of `root`.
fn new_dependency(root &Identifier, path string) &ReactiveScopeDependency {
	mut entries := []DependencyPathEntry{}
	for part in path.split('.').filter(it != '') {
		entries << DependencyPathEntry{
			property: property_string(part.trim_left('?'))
			optional: part.starts_with('?')
		}
	}
	return &ReactiveScopeDependency{
		identifier: unsafe { root }
		path:       entries
	}
}

fn minimal(non_null []string, deps []string) ![]string {
	root := new_identifier(1, 'a')
	mut registry := PropertyPathRegistry{}
	mut paths := PathSet(map[voidptr]&PropertyPathNode{})
	for item in non_null {
		node := registry.path(new_dependency(root, item))!
		paths[voidptr(node)] = node
	}
	mut tree := new_dependency_tree(paths)!
	for dep in deps {
		tree.add(new_dependency(root, dep))!
	}
	return tree.minimal().map('a' + print_path(it.path))
}

fn test_minimal_dependencies() {
	// `a` may be null: reading `a.b` early could throw.
	assert minimal([], ['b.c'])! == ['a']
	assert minimal([''], ['b.c'])! == ['a.b']
	assert minimal(['', 'b'], ['b.c', 'd'])! == ['a.b.c', 'a.d']
	assert minimal(['', 'b'], ['b.c', 'b'])! == ['a.b']
	// An optional read is safe, and it is not optional if the object is not null.
	assert minimal([], ['?b.?c'])! == ['a?.b?.c']
	assert minimal([''], ['?b.?c'])! == ['a.b?.c']
	assert minimal([], ['?b.c'])! == ['a?.b']
}

fn test_path_registry() {
	a := new_identifier(1, 'a')
	mut registry := PropertyPathRegistry{}
	one := registry.path(new_dependency(a, 'b.c'))!
	assert voidptr(one) == voidptr(registry.path(new_dependency(a, 'b.c'))!)
	assert voidptr(one) != voidptr(registry.path(new_dependency(a, 'b.?c'))!)
	assert registry.path(new_dependency(a, '?b.c'))!.has_optional && !one.has_optional
	assert property_number(1).key() != property_string('1').key()
	// The same variable is reactive or it is not.
	if _ := registry.identifier(a, true, generated_source) {
		assert false
	}
}

fn test_nodes_equivalent() {
	a := fn (name string) &CodeNode {
		return code_node(typ: .identifier, text: name)
	}
	assert are_nodes_equivalent(a('x'), a('x')) && !are_nodes_equivalent(a('x'), a('y'))
	nan := primitive_node(primitive_number(0.0 / zero()))
	call := code_node(typ: .call_expression, a: a('f'), list: [nan])
	// NaN is not equal to itself, not even in the same node.
	assert !are_nodes_equivalent(call, call)
	assert primitive_node(primitive_number(-2)).typ == .unary_expression
}

fn zero() f64 {
	return 0
}

fn test_value_kind_names() {
	assert InstructionValueKind.store_local.text() == 'StoreLocal'
	assert InstructionValueKind.jsx_text.text() == 'JSXText'
	assert InstructionValueKind.reg_exp_literal.text() == 'RegExpLiteral'
	assert InstructionValueKind.get_iterator.text() == 'GetIterator'
}

fn test_preserved_memoization() {
	assert reports('import {useMemo} from "react";
function Component(props) {
  const x = useMemo(() => [props.a.b], [props.a.b]);
  return <div x={x} />;
}
') == []
	mut options := Options{}
	options.environment.validate_exhaustive_memoization_dependencies = false
	found := reports_with('import {useCallback} from "react";
function useF(x) {
  return useCallback(() => [x.y.z], [x.y.z.w]);
}
', options)
	assert found.len == 1
	assert found[0].starts_with('3:21 PreserveManualMemo: Existing memoization could not be preserved'), found[0]
}

// The builder of methods throws for a computed key: no error of the function is reported.
fn test_computed_methods() {
	assert reports('function A(props) {
  const o = { *a() { yield props; } };
  return <div>{o}</div>;
}
').map(it.split(' ')[0]) == ['2:21']
	src := 'function A(props) {
  const o = { *[Symbol.iterator]() { yield props; } };
  return <div>{o}</div>;
}
'
	assert reports(src) == []
	assert lint_source(src, Options{}).events.map(it.kind) == [EventKind.pipeline_error]
}

fn test_loops_that_codegen_rejects() {
	found := reports('function Component(props) {
  const out = [];
  for (const [k, v] of props.items) { out.push(k + v); }
  for (const key in props) { out.push(key); }
  for (let i = 0, {a} = props; i < 3; i++) { out.push(i, a); }
  return <div>{out}</div>;
}
')
	assert found == [], found.str()
}

// What is nested or chained too deep ends without a crash.
fn test_deep_statements() {
	for n in [20, 160] {
		for body in [
			'if (props.a) {'.repeat(n) + 'x = [props];' + '}'.repeat(n),
			'x = props.a ? [props] : x; '.repeat(n),
			'x = ' + 'props.a ? [] : '.repeat(n) + '1;',
			'x = ' + '() => '.repeat(n / 4) + 'props;',
			'try { x = [props]; } catch (e) {'.repeat(n / 4) + '}'.repeat(n / 4),
		] {
			lint_source('function Component(props) { let x; ${body} return <div>{x}</div>; }',
				Options{})
		}
	}
}

// A function with more blocks in a row than Node's stack takes reports nothing, and soon.
fn test_long_functions() {
	source := fn (n int) string {
		return 'function Component(props) { if (props.b) useB(); ' + 'if (props.a) props.a = 1; '.repeat(n) +
			'return null; }'
	}
	assert reports(source(20)).len > 0
	assert reports(source(2500)) == []
	assert lint_source(source(2500), Options{}).events.map(it.reason) == ['Maximum call stack size exceeded']
}

fn test_columns() {
	src := 'const a = "é😀";\r\n' + 'f("日本😀é");'.repeat(200) + '\nlast("ñ")'
	tree := treesitter.new_tsx_parser()!.parse(src)!
	t := estree.convert(treesitter.root_node(tree), src, true)!
	for text in [src, 'plain("ascii");\nlast()'] {
		file := if text == src {
			t
		} else {
			plain := treesitter.new_tsx_parser()!.parse(text)!
			estree.convert(treesitter.root_node(plain), text, true)!
		}
		c := BabelConverter{
			t:     &file
			units: unit_table(text)
		}
		for at in 0 .. text.len + 1 {
			if at < text.len && text[at] & 0xc0 == 0x80 {
				continue
			}
			line, column := c.line_column(at)
			wanted_line, wanted_column := file.line_column(at)
			assert line == wanted_line && column == wanted_column, '${at}'
		}
	}
}
