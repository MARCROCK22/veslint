module rules

import estree
import globs
import json2
import time

// Port of the `import-x/no-namespace` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_no_namespace_messages = {
	'noNamespace': 'Unexpected namespace import.'
}

const ix_reserved_words = ['arguments', 'await', 'break', 'case', 'catch', 'class', 'const', 'continue',
	'debugger', 'default', 'delete', 'do', 'else', 'enum', 'eval', 'export', 'extends', 'false',
	'finally', 'for', 'function', 'if', 'implements', 'import', 'in', 'instanceof', 'interface',
	'let', 'new', 'null', 'package', 'private', 'protected', 'public', 'return', 'static', 'super',
	'switch', 'this', 'throw', 'true', 'try', 'typeof', 'var', 'void', 'while', 'with', 'yield']

fn ix_no_namespace_options(options []json2.Any) ![]string {
	return option_object(import_x_no_namespace, options, ['ignore'])!.string_list('ignore')!
}

// ix_is_bindable_name ports isBindableName: the name of an export can be that of a variable.
fn ix_is_bindable_name(name string) bool {
	if name == '' || name[0].is_digit() || name in ix_reserved_words {
		return false
	}
	return name.bytes().all(it.is_alnum() || it in [`_`, `$`])
}

// IxNamespaceUse is a use of a namespace as `ns.name` or `ns['name']`.
struct IxNamespaceUse {
	member int
	name   string
}

// ix_namespace_uses are the uses of the namespace; none when one of them is of the namespace as an
// object, or of a name that cannot be imported as a variable (usesNamespaceAsObject).
fn (mut c Checker) ix_namespace_uses(t &estree.EsTree, tree &ScopeTree, variable int) ?[]IxNamespaceUse {
	mut uses := []IxNamespaceUse{}
	for reference in tree.variables[variable].references {
		identifier := c.es_index_of(t, tree.references[reference].identifier)?
		parent := t.nodes[identifier].parent
		if t.typ(parent) != .member_expression || prm_child(t, parent, .object) != identifier {
			return none
		}
		property := prm_child(t, parent, .property)
		mut name := ''
		if t.flag(parent, .computed) or { false } {
			name = ix_string(t, property)?
		} else if t.typ(property) == .identifier {
			name = prm_name(t, property)
		} else {
			return none
		}
		if !ix_is_bindable_name(name) {
			return none
		}
		uses << IxNamespaceUse{parent, name}
	}
	return if uses.len == 0 { none } else { uses }
}

// ix_namespace_fixes are the fixes that import each name the file uses of the namespace.
fn (mut c Checker) ix_namespace_fixes(t &estree.EsTree, tree &ScopeTree, node int, variable int, uses []IxNamespaceUse) []Fix {
	scope := tree.variables[variable].scope
	// The names the scopes between each use and the import declare would hide the new import.
	mut conflicts := map[string]map[string]bool{}
	for use in uses {
		mut hidden_names := (conflicts[use.name] or { map[string]bool{} }).clone()
		ts_node := t.ts_node(use.member) or { continue }
		for s := tree.get_scope(ts_node); s >= 0 && s != scope; s = tree.scopes[s].upper {
			for name in tree.scopes[s].own.keys() {
				hidden_names[name] = true
			}
		}
		conflicts[use.name] = hidden_names.move()
	}
	mut used := map[string]bool{}
	for reference in tree.through {
		used[tree.references[reference].name] = true
	}
	namespace := tree.variables[variable].name
	mut locals := map[string]string{}
	for name, hidden in conflicts {
		mut local := ''
		for i := -1; true; i++ {
			local = match i {
				-1 { name }
				0 { '${namespace}_${name}' }
				else { '${namespace}_${name}_${i}' }
			}
			mut taken := local in hidden || local in used
			for s := scope; !taken && s >= 0; s = tree.scopes[s].upper {
				taken = tree.set_has(s, local)
			}
			if !taken {
				break
			}
		}
		locals[name] = local
		used[local] = true
	}
	mut specifiers := []string{}
	for name, local in locals {
		specifiers << if name == local { name } else { '${name} as ${local}' }
	}
	mut fixes := [
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, '{ ${specifiers.join(', ')} }'),
	]
	for use in uses {
		fixes << fix_replace_range(t.nodes[use.member].start, t.nodes[use.member].end, locals[use.name] or {
			''
		})
	}
	return fixes
}

fn (mut c Checker) lint_import_x_no_namespace(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	ignore := ix_no_namespace_options(c.rule_options(import_x_no_namespace))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .import_namespace_specifier || !t.visits(node) {
			continue
		}
		stats.checked++
		source := ix_source_value(t, t.nodes[node].parent)
		mut ignored := false
		for glob in ignore {
			if c.ix_minimatch(source, glob, globs.MinimatchOptions{
				match_base: true
				nocomment:  true
			})! {
				ignored = true
				break
			}
		}
		if ignored {
			continue
		}
		mut fixes := []Fix{}
		if ts_node := t.ts_node(node) {
			tree := c.scope_tree(root)
			variables := c.es_declared_variables(root, ts_node)
			if variables.len > 0 {
				if uses := c.ix_namespace_uses(t, tree, variables[0]) {
					fixes = c.ix_namespace_fixes(t, tree, node, variables[0], uses)
				}
			}
		}
		findings << c.with_fixes(Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noNamespace'
		}, fixes)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
