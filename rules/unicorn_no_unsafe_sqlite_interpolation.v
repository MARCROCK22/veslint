module rules

import estree
import time

// Port of the `unicorn/no-unsafe-sqlite-interpolation` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unusi_messages = {
	'no-unsafe-sqlite-interpolation': 'Do not interpolate values into `node:sqlite` SQL strings.'
}

fn (mut c Checker) lint_unicorn_no_unsafe_sqlite_interpolation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		callee := un_unwrap_chain_and_ts_expression(t, t.node(node, .callee) or { continue })
		arguments := t.list(node, .arguments) or { continue }
		if arguments.len == 0 || t.typ(callee) != .member_expression
			|| (c.un_property_name_in(t, callee) or { '' }) !in ['exec', 'prepare']
			|| !c.unusi_is_database(root, t, t.node(callee, .object) or { continue }, [])
			|| !c.unusi_is_unsafe_sql(root, t, arguments[0], []) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, arguments[0])
			message_id: 'no-unsafe-sqlite-interpolation'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// UnusiVariable is a variable of the file with its only definition that is not a type.
struct UnusiVariable {
	index int
	def   ScopeDefinition
}

// unusi_variable ports getVariableInfo.
fn (mut c Checker) unusi_variable(root C.vt_node, t &estree.EsTree, node int) ?UnusiVariable {
	name := t.string_of(node, .name)?
	tree := c.scope_tree(root)
	mut scope := c.unb_scope_of(root, t, node)
	for scope >= 0 {
		if v := tree.set_get(scope, name) {
			defs := tree.variables[v].defs.filter(it.kind != .type_definition)
			if defs.len > 0 {
				return if defs.len == 1 { UnusiVariable{v, defs[0]} } else { none }
			}
		}
		scope = tree.scopes[scope].upper
	}
	return none
}

// unusi_initializer ports getSimpleConstVariableInfo: the variable of `const name = value` an
// identifier names and its value, when it is not one of `seen`.
fn (mut c Checker) unusi_initializer(root C.vt_node, t &estree.EsTree, node int, seen []int) ?(int, int) {
	variable := c.unusi_variable(root, t, node)?
	if variable.index in seen || !unb_is_simple_declarator(variable.def)
		|| variable.def.parent_kind != 'const' {
		return none
	}
	declarator := c.es_index_of(t, variable.def.node)?
	return variable.index, t.node(declarator, .init)?
}

// unusi_import is what the identifier names of `node:sqlite`: 'DatabaseSync' or another name, 'default'
// for the whole module too, and '' for anything else.
fn (mut c Checker) unusi_import(root C.vt_node, t &estree.EsTree, node int) string {
	variable := c.unusi_variable(root, t, node) or { return '' }
	if variable.def.kind != .import_binding {
		return ''
	}
	name := c.es_index_of(t, variable.def.name) or { return '' }
	specifier := t.nodes[name].parent
	declaration := if specifier >= 0 { t.nodes[specifier].parent } else { -1 }
	if !un_is_type(t, declaration, .import_declaration) || unc_is_type_import_specifier(t, specifier)
		|| (un_static_string_value(t, t.node(declaration, .source) or { return '' }) or { '' }) != 'node:sqlite' {
		return ''
	}
	if t.typ(specifier) != .import_specifier {
		return 'default'
	}
	imported := t.node(specifier, .imported) or { return '' }
	return if t.typ(imported) == .identifier {
		t.string_of(imported, .name) or { '' }
	} else {
		un_static_string_value(t, imported) or { '' }
	}
}

// unusi_is_constructor ports isDatabaseSyncConstructor.
fn (mut c Checker) unusi_is_constructor(root C.vt_node, t &estree.EsTree, from int, seen []int) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	if t.typ(node) == .member_expression {
		return (c.un_property_name_in(t, node) or { '' }) == 'DatabaseSync'
			&& c.unusi_is_namespace(root, t, t.node(node, .object) or { return false }, [])
	}
	if t.typ(node) != .identifier {
		return false
	}
	if c.unusi_import(root, t, node) == 'DatabaseSync' {
		return true
	}
	v, initializer := c.unusi_initializer(root, t, node, seen) or { return false }
	mut variables := seen.clone()
	variables << v
	return c.unusi_is_constructor(root, t, initializer, variables)
}

// unusi_is_namespace ports isSqliteNamespace.
fn (mut c Checker) unusi_is_namespace(root C.vt_node, t &estree.EsTree, from int, seen []int) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	if t.typ(node) != .identifier {
		return false
	}
	if c.unusi_import(root, t, node) == 'default' {
		return true
	}
	v, initializer := c.unusi_initializer(root, t, node, seen) or { return false }
	mut variables := seen.clone()
	variables << v
	return c.unusi_is_namespace(root, t, initializer, variables)
}

// unusi_is_database ports isDatabaseInstance.
fn (mut c Checker) unusi_is_database(root C.vt_node, t &estree.EsTree, from int, seen []int) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	if t.typ(node) == .new_expression {
		return c.unusi_is_constructor(root, t, t.node(node, .callee) or { return false }, [])
	}
	if t.typ(node) != .identifier {
		return false
	}
	v, initializer := c.unusi_initializer(root, t, node, seen) or { return false }
	mut variables := seen.clone()
	variables << v
	return c.unusi_is_database(root, t, initializer, variables)
}

// unusi_is_unsafe_sql ports isUnsafeSqlArgument.
fn (mut c Checker) unusi_is_unsafe_sql(root C.vt_node, t &estree.EsTree, from int, seen []int) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	match t.typ(node) {
		.template_literal {
			return (t.list(node, .expressions) or { []int{} }).len > 0
		}
		.tagged_template_expression {
			return true
		}
		.identifier {
			v, initializer := c.unusi_initializer(root, t, node, seen) or { return false }
			mut variables := seen.clone()
			variables << v
			return c.unusi_is_unsafe_sql(root, t, initializer, variables)
		}
		else {
			return false
		}
	}
}
