module rules

import estree
import time

// Port of the `unicorn/no-using-resource-escape` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unure_messages = {
	'no-using-resource-escape': 'Do not {{action}} resource `{{name}}` or a value that contains or captures it. The resource is disposed when its owning scope exits.'
}

fn (mut c Checker) lint_unicorn_no_using_resource_escape(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut action := ''
	for node in 0 .. t.nodes.len {
		mut values := []int{}
		match t.typ(node) {
			.return_statement {
				action = 'return'
				values << unpromises_child(t, node, .argument)
			}
			.export_named_declaration, .export_default_declaration, .ts_export_assignment {
				action = 'export'
				values = unure_exported_values(t, node)
			}
			else {
				continue
			}
		}
		stats.checked++
		owner := unure_owner(t, node)
		mut reported := []int{}
		for value in values {
			for resource in c.unure_escaping(root, t, value, owner) {
				if resource in reported {
					continue
				}
				reported << resource
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'no-using-resource-escape'
					data:       {
						'name':   c.scope_tree(root).variables[resource].name
						'action': action
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unure_owner ports getOwner: the function the node is in, or the root.
fn unure_owner(t &estree.EsTree, node int) int {
	mut parent := t.nodes[node].parent
	for parent >= 0 && !unb_is_function(t, parent) && t.typ(parent) != .program {
		parent = t.nodes[parent].parent
	}
	return if parent < 0 { t.root } else { parent }
}

// unure_unique_definition ports getUniqueDefinition.
fn unure_unique_definition(tree &ScopeTree, variable int, kinds []DefKind) ?ScopeDefinition {
	if variable < 0 {
		return none
	}
	definitions := tree.variables[variable].defs.filter(it.kind in kinds)
	return if definitions.len == 1 { definitions[0] } else { none }
}

// unure_find_value_variable ports findValueVariable.
fn (mut c Checker) unure_find_value_variable(root C.vt_node, t &estree.EsTree, node int) int {
	tree := c.scope_tree(root)
	name := unpromises_name(t, node)
	mut scope := c.unb_scope_of(root, t, node)
	for scope >= 0 {
		if v := tree.set_get(scope, name) {
			if tree.variables[v].defs.any(it.kind != .type_definition) {
				return v
			}
		}
		scope = tree.scopes[scope].upper
	}
	return -1
}

// unure_declarator is the declarator of a variable definition, -1 for none.
fn (mut c Checker) unure_declarator(t &estree.EsTree, def ScopeDefinition) int {
	mut node := c.es_index_of(t, def.name) or { return -1 }
	for node >= 0 && t.typ(node) != .variable_declarator {
		node = t.nodes[node].parent
	}
	return node
}

// unure_is_owned ports isOwnedResource.
fn (mut c Checker) unure_is_owned(root C.vt_node, t &estree.EsTree, variable int, owner int) bool {
	def := unure_unique_definition(c.scope_tree(root), variable, [.variable]) or { return false }
	declarator := c.unure_declarator(t, def)
	return declarator >= 0 && unc_is_using_declaration(t, t.nodes[declarator].parent)
		&& unure_owner(t, declarator) == owner
}

// unure_referenced_function ports getReferencedFunction, -1 for none.
fn (mut c Checker) unure_referenced_function(root C.vt_node, t &estree.EsTree, variable int) int {
	def := unure_unique_definition(c.scope_tree(root), variable, [.variable, .function_name]) or {
		return -1
	}
	if def.kind == .function_name {
		return c.es_index_of(t, def.node) or { -1 }
	}
	declarator := c.unure_declarator(t, def)
	if declarator < 0 || t.string_of(t.nodes[declarator].parent, .kind) or { '' } != 'const'
		|| t.typ(unpromises_child(t, declarator, .id)) != .identifier {
		return -1
	}
	initializer := un_unwrap_ts_expression(t, unpromises_child(t, declarator, .init))
	return if initializer >= 0 && unb_is_function(t, initializer) { initializer } else { -1 }
}

// unure_is_type_only_key ports isTypeOnlyComputedKey.
fn unure_is_type_only_key(t &estree.EsTree, node int) bool {
	typ := t.typ(node)
	if typ in [.ts_abstract_method_definition, .ts_method_signature, .ts_property_signature] {
		return true
	}
	if unpromises_list(t, node, .decorators).len > 0 {
		return false
	}
	return typ in [.ts_abstract_accessor_property, .ts_abstract_property_definition]
		|| (typ == .property_definition && unpromises_flag(t, node, .declare_))
}

// unure_is_non_runtime ports isNonRuntimeReference.
fn unure_is_non_runtime(t &estree.EsTree, node int) bool {
	mut child := node
	mut parent := t.nodes[child].parent
	for parent >= 0 && !unb_is_function(t, parent) {
		if t.typ(parent) in [.ts_type_query, .jsx_namespaced_name]
			|| (unure_is_type_only_key(t, parent) && unpromises_child(t, parent, .key) == child) {
			return true
		}
		child = parent
		parent = t.nodes[child].parent
	}
	return false
}

// unure_captured ports getCapturedResources.
fn (mut c Checker) unure_captured(root C.vt_node, t &estree.EsTree, node int, owner int) []int {
	tree := c.scope_tree(root)
	if t.typ(node) == .function_declaration {
		if id := t.node(node, .id) {
			v := c.unure_function_variable(root, t, node, id)
			if v >= 0 && tree.variables[v].references.any(tree.references[it].write) {
				return []
			}
		}
	}
	mut out := []int{}
	// The function of a method of an object: the method's node has its scope.
	ts := t.ts_node(node) or { t.ts_node(t.nodes[node].parent) or { return out } }
	mut scope := tree.function_scope_of(ts)
	if scope < 0 {
		scope = c.unb_scope_of(root, t, node)
	}
	for r in tree.scopes[scope].through {
		reference := tree.references[r]
		if !reference.value_ref {
			continue
		}
		if identifier := c.es_index_of(t, reference.identifier) {
			if unure_is_non_runtime(t, identifier) {
				continue
			}
		}
		if c.unure_is_owned(root, t, reference.resolved, owner) {
			out << reference.resolved
		}
	}
	return out
}

// unure_function_variable is the variable a function declaration declares with its name.
fn (mut c Checker) unure_function_variable(root C.vt_node, t &estree.EsTree, node int, id int) int {
	ts := t.ts_node(node) or { return -1 }
	tree := c.scope_tree(root)
	for v in c.es_declared_variables(root, ts) {
		if tree.variables[v].identifiers.any(c.es_index_of(t, it) or { -1 } == id) {
			return v
		}
	}
	return -1
}

// unure_escaping ports getEscapingResources: the variables, repeated ones too.
fn (mut c Checker) unure_escaping(root C.vt_node, t &estree.EsTree, from int, owner int) []int {
	if from < 0 {
		return []
	}
	mut node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .identifier {
		variable := c.unure_find_value_variable(root, t, node)
		if c.unure_is_owned(root, t, variable, owner) {
			return [variable]
		}
		node = c.unure_referenced_function(root, t, variable)
		if node < 0 {
			return []
		}
	}
	if unb_is_function(t, node) {
		return c.unure_captured(root, t, node, owner)
	}
	mut out := []int{}
	match t.typ(node) {
		.array_expression {
			for element in unpromises_list(t, node, .elements) {
				out << c.unure_escaping(root, t, element, owner)
			}
		}
		.object_expression {
			for property in unpromises_list(t, node, .properties) {
				if t.typ(property) == .property {
					out << c.unure_escaping(root, t, unpromises_child(t, property, .value), owner)
				}
			}
		}
		.conditional_expression {
			out << c.unure_escaping(root, t, unpromises_child(t, node, .consequent), owner)
			test := un_unwrap_ts_expression(t, unpromises_child(t, node, .test))
			tested := if t.typ(test) == .identifier {
				c.unure_find_value_variable(root, t, test)
			} else {
				-1
			}
			// A disposable value is truthy, so a resource used as the test cannot escape through the
			// alternate.
			out << c.unure_escaping(root, t, unpromises_child(t, node, .alternate), owner).filter(it != tested)
		}
		.logical_expression {
			// Disposable values are truthy, so they cannot escape from the left of `&&`.
			if t.string_of(node, .operator) or { '' } != '&&' {
				out << c.unure_escaping(root, t, unpromises_child(t, node, .left), owner)
			}
			out << c.unure_escaping(root, t, unpromises_child(t, node, .right), owner)
		}
		.sequence_expression {
			expressions := unpromises_list(t, node, .expressions)
			if expressions.len > 0 {
				out << c.unure_escaping(root, t, expressions.last(), owner)
			}
		}
		else {}
	}
	return out
}

// unure_exported_values ports getExportedValues.
fn unure_exported_values(t &estree.EsTree, node int) []int {
	if t.typ(node) == .ts_export_assignment {
		return [unpromises_child(t, node, .expression)]
	}
	if t.typ(node) == .export_default_declaration {
		return [unpromises_child(t, node, .declaration)]
	}
	if t.node(node, .source) != none || t.string_of(node, .export_kind) or { '' } == 'type' {
		return []
	}
	if declaration := t.node(node, .declaration) {
		if t.typ(declaration) == .variable_declaration
			&& t.string_of(declaration, .kind) or { '' } == 'const' {
			declarators := unpromises_list(t, declaration, .declarations)
			return declarators.filter(un_is_type(t, unpromises_child(t, it, .id), .identifier)).map(unpromises_child(t,
				it, .init))
		}
		if unb_is_function(t, declaration) {
			return [declaration]
		}
	}
	return unpromises_list(t, node, .specifiers).filter(t.string_of(it, .export_kind) or { '' } != 'type').map(unpromises_child(t,
		it, .local))
}
