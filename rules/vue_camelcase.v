module rules

import estree
import treesitter { node_parent }

// Port of the `camelcase` rule of ESLint 10.17.0 as `vue/camelcase` (eslint-plugin-vue 10.14.0's
// wrapCoreRule) runs it: its listeners (camelcase.v) on the template's snippets (vue_wrap.v), where
// getDeclaredVariables is the one of an eslint-scope analysis of the expression container (the
// scope tree of the snippet), and its `Program` listener, which wrapRuleModule moves to the root
// element of the template: there sourceCode.getScope(node) finds no scope of the template and
// gives the global scope of the script, so it reports the script's references to global
// variables (vcamel_program). Options: allow, ignoreDestructuring, ignoreGlobals, ignoreImports and
// properties, over the rule's meta.defaultOptions.

// vcamel_declared_variables ports getDeclaredVariables of a declaration, a function, a class or a
// catch clause: the variables whose definitions that node makes.
fn vcamel_declared_variables(tree &ScopeTree, t &estree.EsTree, node int) []int {
	ts := t.nodes[node].ts
	typ := t.typ(node)
	mut out := []int{}
	for v, variable in tree.variables {
		for def in variable.defs {
			hit := match typ {
				.variable_declaration {
					def.kind == .variable && if p := node_parent(def.node) {
						node_key(p) == node_key(ts)
					} else {
						false
					}
				}
				.catch_clause {
					def.kind == .catch_clause && node_key(def.node) == node_key(ts)
				}
				.class_declaration, .class_expression {
					def.kind == .class_name && node_key(def.node) == node_key(ts)
				}
				else {
					def.kind in [.parameter, .function_name] && node_key(def.node) == node_key(ts)
				}
			}
			if hit {
				out << v
				break
			}
		}
	}
	return out
}

// vcamel_id_of is the ESTree Identifier of a variable's name or reference: of a shorthand
// property, which has its key and its value on the same tree-sitter node, the value.
fn (mut c Checker) vcamel_id_of(t &estree.EsTree, n C.vt_node) ?int {
	id := c.es_index_of(t, n)?
	parent := cna_parent(t, id)
	if parent >= 0 && t.typ(parent) == .property && cna_has(t, parent, .key, id) {
		if value := t.node(parent, .value) {
			if t.nodes[value].start == t.nodes[id].start && t.typ(value) == .identifier {
				return value
			}
			if t.typ(value) == .assignment_pattern {
				left := t.node(value, .left) or { return id }
				if t.nodes[left].start == t.nodes[id].start {
					return left
				}
			}
		}
	}
	return id
}

fn (mut c Checker) lint_camelcase_base(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	o := ccase_options(vue_camelcase, c.rule_options(vue_wrap_camelcase))!
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut x := c.ccase_ctx(t, o)
	if x.bad != '' {
		c.ccase_throw(x, t.nodes[t.root].ts)!
	}
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		match t.typ(node) {
			.variable_declaration, .function_declaration, .function_expression,
			.arrow_function_expression, .class_declaration, .class_expression, .catch_clause {
				stats.checked++
				// The scope tree only when there is a declaration (most expressions have none).
				tree := c.scope_tree(t.nodes[t.root].ts)
				for v in vcamel_declared_variables(tree, t, node) {
					variable := tree.variables[v]
					if x.is_good_name(variable.name) || variable.identifiers.len == 0 {
						continue
					}
					id := c.vcamel_id_of(t, variable.identifiers[0]) or { continue }
					if !(o.ignore_destructuring && ccase_equals_to_original_name(t, id)) {
						x.report(c, id)
					}
					for r in variable.references {
						reference := tree.references[r]
						if reference.init {
							continue
						}
						ref := c.vcamel_id_of(t, reference.identifier) or { continue }
						x.report_reference_id(c, ref)
					}
				}
			}
			.identifier, .private_identifier {
				x.check_name(c, node)
			}
			else {}
		}
	}
	return x.findings
}

// vcamel_program ports the `Program` listener as it runs on the template: on the global scope of
// the script (its globals without declarations and the references that resolve to nothing).
fn (mut c Checker) vcamel_program(root C.vt_node, abs_path string) ![]Finding {
	o := ccase_options(vue_camelcase, c.rule_options(vue_camelcase))!
	// Every name it reports has a `_`: a script without one needs no scope tree.
	if !c.vue.doc.script.code.contains('_') && c.ccase_bad(o) == '' {
		return []Finding{}
	}
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	tree := c.scope_tree(root)
	mut x := c.ccase_ctx(t, o)
	if tree.scopes.len == 0 {
		return []Finding{}
	}
	if x.throws_at_program(tree) {
		c.visiting_program(root)
		return IError(NodeThrow{
			message: x.bad
		})
	}
	if !o.ignore_globals {
		for v in tree.scopes[tree.global_scope()].variables {
			variable := unsafe { &tree.variables[v] }
			if variable.identifiers.len > 0 || x.is_good_name(variable.name) {
				continue
			}
			for r in variable.references {
				ref := c.vcamel_id_of(t, tree.references[r].identifier) or { continue }
				x.report_reference_id(c, ref)
			}
		}
	}
	for r in tree.through {
		reference := tree.references[r]
		id := c.vcamel_id_of(t, reference.identifier) or { continue }
		if x.is_good_name(reference.name) || cna_is_import_attribute_key(t, id) {
			continue
		}
		x.report_reference_id(c, id)
	}
	return x.findings
}
