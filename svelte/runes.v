module svelte

// What turns runes mode on when no option decides it (hasRuneReference and hasTopLevelAwait of
// svelte-eslint-parser's src/parser/svelte-parse-context.ts), as the compiler does after parsing.

// runes_by_code: the code of the component turns runes mode on, with a rune or an `await` outside
// functions.
pub fn (d &Document) runes_by_code() bool {
	return d.rune_reference || d.has_top_level_await()
}

// has_rune_reference is hasRuneReference: a reference to a rune that is not declared anywhere, before the
// runes are added to the global scope.
fn (c &Conv) has_rune_reference() bool {
	if c.doc.scope.scopes.len < 2 {
		return false
	}
	return c.doc.scope.scopes[0].through.any(c.ref_name(it) in rune_globals
		&& !c.in_type(c.doc.scope.references[it].identifier)
		&& !c.is_store_subscription(c.ref_name(it)))
}

// in_type is isInType: the node is in a TypeScript type, which the compiler removes before it decides.
fn (c &Conv) in_type(node int) bool {
	mut n := node
	for n >= 0 {
		if c.is_type_only(n) {
			return true
		}
		if n in c.doc.es_parent {
			return false
		}
		n = c.doc.es.nodes[n].parent
	}
	return false
}

// expression_ts_nodes is tsNodesWithExpression: the compiler keeps their expression.
const expression_ts_nodes = ['TSAsExpression', 'TSSatisfiesExpression', 'TSNonNullExpression',
	'TSTypeAssertion', 'TSInstantiationExpression', 'TSParameterProperty', 'TSExportAssignment']

// is_type_only is isTypeOnlyNode.
fn (c &Conv) is_type_only(node int) bool {
	if node < 0 {
		return false
	}
	name := c.doc.es.nodes[node].typ.type_name()
	if name.starts_with('TS') {
		return name !in expression_ts_nodes
	}
	return (c.doc.es.flag(node, .declare_) or { false })
		|| (c.doc.es.string_of(node, .import_kind) or { '' }) == 'type'
		|| (c.doc.es.string_of(node, .export_kind) or { '' }) == 'type'
}

// is_store_subscription is isStoreSubscription: the compiler takes `$state` for a store when the
// component declares `state`.
fn (c &Conv) is_store_subscription(name string) bool {
	for vi in c.doc.scope.scopes[1].variables {
		variable := c.doc.scope.variables[vi]
		if variable.name != name[1..] {
			continue
		}
		for def in variable.defs {
			if def.computed {
				return true
			}
			// def.node: the declarator, the import specifier or the declaration of the name.
			mut node := def.name
			for node >= 0 && c.doc.es.nodes[node].typ !in [.variable_declarator, .import_specifier,
				.import_default_specifier, .import_namespace_specifier]
				&& !c.doc.es.nodes[node].typ.type_name().ends_with('Declaration') {
				node = if node in c.doc.es_parent { -1 } else { c.doc.es.nodes[node].parent }
			}
			if node < 0 {
				return true
			}
			parent := c.doc.es.nodes[node].parent
			if c.is_type_only(node) {
				continue
			}
			match c.doc.es.nodes[node].typ {
				.variable_declarator {
					if c.is_type_only(parent) {
						continue
					}
					// `$state` is still a rune in `let state = $state(0)`.
					return !c.is_rune_call(c.es_node(node, .init))
				}
				.import_specifier, .import_default_specifier, .import_namespace_specifier {
					if c.is_type_only(parent) {
						continue
					}
					// `import { derived } from 'svelte/store'` does not make `$derived` a store.
					source := c.es_node(parent, .source)
					return name != '\$derived' || source < 0
						|| (c.doc.es.string_of(source, .value) or { '' }) != 'svelte/store'
				}
				else {
					return true
				}
			}
		}
		return false
	}
	return false
}

// is_rune_call is isRuneCall: `$state(0)`, `$state.raw(0)`, `$inspect(1).with(f)`.
fn (c &Conv) is_rune_call(node int) bool {
	expression := c.skip_types(node)
	if expression < 0 || c.doc.es.nodes[expression].typ != .call_expression {
		return false
	}
	mut callee := c.skip_types(c.es_node(expression, .callee))
	for callee >= 0 && c.doc.es.nodes[callee].typ == .member_expression
		&& !(c.doc.es.flag(callee, .computed) or { false }) {
		callee = c.skip_types(c.es_node(callee, .object))
	}
	if callee >= 0 && c.doc.es.nodes[callee].typ == .call_expression {
		callee = c.skip_types(c.es_node(callee, .callee))
	}
	return callee >= 0 && c.doc.es.nodes[callee].typ == .identifier
		&& (c.doc.es.string_of(callee, .name) or { '' }) in rune_globals
}

fn (c &Conv) skip_types(node int) int {
	mut n := node
	for n >= 0 && c.doc.es.nodes[n].typ.type_name() in expression_ts_nodes {
		n = c.es_node(n, .expression)
	}
	return n
}

// has_top_level_await is hasTopLevelAwait: an `await` that is not inside a function, in the instance
// script or in the template.
fn (d &Document) has_top_level_await() bool {
	for i, n in d.es.nodes {
		if n.typ == .await_expression && d.is_top_level_await(i) {
			return true
		}
	}
	return false
}

fn (d &Document) is_top_level_await(node int) bool {
	mut n := node
	for n >= 0 {
		if parent := d.es_parent[n] {
			if d.nodes[parent].typ != .script_element {
				return true
			}
			return d.cast.module < 0 || d.nodes[parent].start != d.cast.nodes[d.cast.module].start
		}
		n = d.es.nodes[n].parent
		if n >= 0 && d.es.nodes[n].typ in [.arrow_function_expression, .function_expression,
			.function_declaration] {
			return false
		}
	}
	// A copy of an expression that only gives a type.
	return false
}
