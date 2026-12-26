module rules

import estree
import jsregexp
import json2
import time

// Port of the `camelcase` rule of ESLint 10.17.0. What its listeners do on a node is shared with
// `vue/camelcase` (vue_camelcase.v), which runs them on the expressions of a template.

const ccase_messages = {
	'notCamelCase':        "Identifier '{{name}}' is not in camel case."
	'notCamelCasePrivate': '#{{name}} is not in camel case.'
}

struct CcaseOptions {
	allow                []string
	ignore_destructuring bool
	ignore_globals       bool
	ignore_imports       bool
	properties_never     bool
}

// ccase_options reads the options of `camelcase` or of the rule that wraps it.
fn ccase_options(rule string, options []json2.Any) !CcaseOptions {
	o := option_object(rule, options, ['allow', 'ignoreDestructuring', 'ignoreGlobals', 'ignoreImports',
		'properties'])!
	return CcaseOptions{
		allow:                o.string_list('allow')!
		ignore_destructuring: o.bool_value('ignoreDestructuring')!
		ignore_globals:       o.bool_value('ignoreGlobals')!
		ignore_imports:       o.bool_value('ignoreImports')!
		properties_never:     o.string_value('properties', ['always', 'never'])! == 'never'
	}
}

// ccase_is_underscored ports isUnderscored.
fn ccase_is_underscored(name string) bool {
	// Most names have no `_` (the globals of the libs among them): no copy for those.
	if !name.contains('_') {
		return false
	}
	body := name.trim_left('_').trim_right('_')
	units := utf16_units(body)
	return body.contains('_') && jsregexp.js_to_upper(units) != units
}

// CcaseCtx is what the listeners share: the tree, the options and the reported starts.
struct CcaseCtx {
	t     &estree.EsTree
	o     CcaseOptions
	allow []UncRegexp // the names of `allow` as regular expressions
	// bad is what the first of them that is none throws, when a name gets to it.
	bad string
mut:
	reported map[int]bool
	findings []Finding
}

// ccase_bad is what the first item of `allow` that is no regular expression throws, '' for none.
fn (mut c Checker) ccase_bad(o CcaseOptions) string {
	for source in o.allow {
		c.cached_js_regex(source, 'u') or { return err.msg() }
	}
	return ''
}

fn (mut c Checker) ccase_ctx(t &estree.EsTree, o CcaseOptions) CcaseCtx {
	mut allow := []UncRegexp{cap: o.allow.len}
	for source in o.allow {
		allow << c.unc_regexp(source, 'u') or { break }
	}
	return CcaseCtx{
		t:     unsafe { t }
		o:     CcaseOptions{
			...o
			allow: o.allow[..allow.len].clone()
		}
		allow: allow
		bad:   c.ccase_bad(o)
	}
}

// throws_at_program tells whether a name that the Program listener asks isGoodName of gets to `bad`: those
// of the globals no declaration makes, used or not (some of TypeScript's libs have a `_`), and of the
// references to nothing.
fn (x &CcaseCtx) throws_at_program(tree &ScopeTree) bool {
	if x.bad == '' {
		return false
	}
	if !x.o.ignore_globals {
		for v in tree.scopes[tree.global_scope()].variables {
			variable := unsafe { &tree.variables[v] }
			if variable.identifiers.len == 0 && !x.is_good_name(variable.name) {
				return true
			}
		}
	}
	return tree.through.any(!x.is_good_name(tree.references[it].name))
}

// ccase_throw throws `bad` at the first node where another listener asks isGoodName of a name that gets to
// it: a declaration, of the variables it makes, or the name itself.
fn (mut c Checker) ccase_throw(x &CcaseCtx, root C.vt_node) ! {
	t := x.t
	for step in t.steps() {
		node := step.node
		if step.leave || !t.nodes[node].has_ts {
			continue
		}
		throws := match t.typ(node) {
			.variable_declaration, .function_declaration, .function_expression,
			.arrow_function_expression,
			.class_declaration, .class_expression, .catch_clause, .import_declaration {
				tree := c.scope_tree(root)
				c.es_declared_variables(root, t.nodes[node].ts).any(!x.is_good_name(tree.variables[it].name))
			}
			.identifier, .private_identifier {
				x.is_listened(node) && !x.is_good_name(t.string_of(node, .name) or { '' })
			}
			else {
				false
			}
		}
		if throws {
			c.visiting(t.nodes[node].ts)
			return IError(NodeThrow{
				message: x.bad
			})
		}
	}
}

// is_good_name ports isGoodName, with isAllowed.
fn (x &CcaseCtx) is_good_name(name string) bool {
	return !ccase_is_underscored(name) || name in x.o.allow
		|| (x.allow.len > 0 && unc_matches_any_regexp(name, x.allow))
}

fn (mut x CcaseCtx) report(c &Checker, node int) {
	start := x.t.nodes[node].start
	if start in x.reported {
		return
	}
	x.reported[start] = true
	x.findings << Finding{
		stmt:       c.es_tree_position(x.t, node)
		message_id: if x.t.typ(node) == .private_identifier {
			'notCamelCasePrivate'
		} else {
			'notCamelCase'
		}
		data:       {
			'name': x.t.string_of(node, .name) or { '' }
		}
	}
}

// ccase_equals_to_original_name ports equalsToOriginalName.
fn ccase_equals_to_original_name(t &estree.EsTree, node int) bool {
	local := t.string_of(node, .name) or { '' }
	mut value := node
	if cna_is(t, cna_parent(t, node), .assignment_pattern) {
		value = cna_parent(t, node)
	}
	parent := cna_parent(t, value)
	if parent < 0 {
		return false
	}
	match t.typ(parent) {
		.property {
			grand := cna_parent(t, parent)
			key := cna_child(t, parent, .key)
			return grand >= 0 && t.typ(grand) in [.object_pattern, .object_expression]
				&& cna_has(t, parent, .value, value) && !cna_flag(t, parent, .computed)
				&& cna_is(t, key, .identifier) && (t.string_of(key, .name) or { '' }) == local
		}
		.import_specifier {
			return cna_has(t, parent, .local, node)
				&& cna_module_export_name(t, cna_child(t, parent, .imported)) == local
		}
		else {
			return false
		}
	}
}

// report_reference_id ports reportReferenceId.
fn (mut x CcaseCtx) report_reference_id(c &Checker, node int) {
	t := x.t
	parent := cna_parent(t, node)
	if parent >= 0 && t.typ(parent) in [.call_expression, .new_expression] {
		return
	}
	if cna_is(t, parent, .assignment_pattern) && cna_has(t, parent, .right, node) {
		return
	}
	if x.o.ignore_destructuring && ccase_equals_to_original_name(t, node) {
		return
	}
	if cna_is_import_attribute_key(t, node) {
		return
	}
	x.report(c, node)
}

// is_listened tells whether a listener of the Identifier and PrivateIdentifier nodes looks at one: the keys
// of properties and members, the names of re-exports and the labels.
fn (x &CcaseCtx) is_listened(node int) bool {
	t := x.t
	parent := cna_parent(t, node)
	if parent < 0 {
		return false
	}
	private := t.typ(node) == .private_identifier
	computed := cna_flag(t, parent, .computed)
	return match t.typ(parent) {
		.property {
			!private && !computed && cna_has(t, parent, .key, node)
				&& cna_is(t, cna_parent(t, parent), .object_expression) && !x.o.properties_never
				&& !cna_is_import_attribute_key(t, node)
		}
		.method_definition, .property_definition {
			(private || !computed) && cna_has(t, parent, .key, node) && !x.o.properties_never
		}
		.member_expression {
			!private && !computed && cna_has(t, parent, .property, node) && !x.o.properties_never
				&& cna_is_assignment_target(t, parent)
		}
		.export_all_declaration, .export_specifier {
			!private && cna_has(t, parent, .exported, node)
		}
		.labeled_statement, .break_statement, .continue_statement {
			!private && cna_has(t, parent, .label, node)
		}
		else {
			false
		}
	}
}

// check_name is those listeners.
fn (mut x CcaseCtx) check_name(c &Checker, node int) {
	if x.is_listened(node) && !x.is_good_name(x.t.string_of(node, .name) or { '' }) {
		x.report(c, node)
	}
}

// ccase_declaration tells which listener of a declaration has a definition of a variable:
// `.import_declaration` for the one of ImportDeclaration, `.variable_declaration` for the one of the other
// declarations, functions, classes and catch clauses, and none for what the rule does not listen to (a
// `declare function`, an enum, a type, the item of an {#each}…).
fn ccase_declaration(t &estree.EsTree, kind DefKind, name int) ?estree.NodeType {
	owner := cna_binding_owner(t, name)
	if owner < 0 {
		return none
	}
	match kind {
		.variable {
			if t.typ(owner) == .variable_declarator
				&& cna_is(t, cna_parent(t, owner), .variable_declaration) {
				return estree.NodeType.variable_declaration
			}
		}
		.parameter, .function_name, .class_name, .catch_clause {
			if t.typ(owner) in [.function_declaration, .function_expression,
				.arrow_function_expression, .class_declaration, .class_expression, .catch_clause] {
				return estree.NodeType.variable_declaration
			}
		}
		.import_binding {
			if cna_is(t, cna_parent(t, owner), .import_declaration) {
				return estree.NodeType.import_declaration
			}
		}
		else {}
	}
	return none
}

fn (mut c Checker) lint_camelcase(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ccase_options(camelcase, c.rule_options(camelcase))!
	// Every name it reports has a `_`, or a `\u{5f}` in it.
	if !c.src.contains('_') && !c.src.contains('\\u') && c.ccase_bad(o) == '' {
		return []Finding{}
	}
	mut file := c.cna_file(root, abs_path) or { return []Finding{} }
	mut x := c.ccase_ctx(file.t, o)
	tree := c.scope_tree(root)
	if x.bad != '' {
		if x.throws_at_program(tree) {
			c.visiting_program(root)
			return IError(NodeThrow{
				message: x.bad
			})
		}
		c.ccase_throw(x, root)!
	}
	// Program: the references to global variables.
	if !o.ignore_globals {
		for v in tree.scopes[tree.global_scope()].variables {
			variable := unsafe { &tree.variables[v] }
			if variable.references.len == 0 || variable.identifiers.len > 0
				|| x.is_good_name(variable.name) {
				continue
			}
			for r in variable.references {
				id := c.cna_id(mut file, tree.references[r].identifier) or { continue }
				x.report_reference_id(c, id)
			}
		}
	}
	for r in tree.through {
		if x.is_good_name(tree.references[r].name) {
			continue
		}
		id := c.cna_id(mut file, tree.references[r].identifier) or { continue }
		x.report_reference_id(c, id)
	}
	// The declared variables, with their references.
	for variable in tree.variables {
		if variable.defs.len == 0 || variable.identifiers.len == 0
			|| x.is_good_name(variable.name) {
			continue
		}
		mut listeners := []estree.NodeType{}
		for definition in variable.defs {
			name := c.cna_id(mut file, definition.name) or { continue }
			listener := ccase_declaration(file.t, definition.kind, name) or { continue }
			if listener !in listeners {
				listeners << listener
			}
		}
		id := c.cna_id(mut file, variable.identifiers[0]) or { continue }
		for listener in listeners {
			stats.checked++
			is_import := listener == .import_declaration
			ignored := if is_import { o.ignore_imports } else { o.ignore_destructuring }
			if !(ignored && ccase_equals_to_original_name(file.t, id)) {
				x.report(c, id)
			}
			for r in variable.references {
				reference := tree.references[r]
				if reference.init && !is_import {
					continue
				}
				reference_id := c.cna_id(mut file, reference.identifier) or { continue }
				if reference.virtual && reference.write {
					// A prop's: svelte-eslint-parser gives it a copy of the name whose parent is the Program.
					x.report(c, reference_id)
				} else {
					x.report_reference_id(c, reference_id)
				}
			}
		}
	}
	for step in file.steps {
		if !step.leave && file.t.typ(step.node) in [.identifier, .private_identifier] {
			x.check_name(c, step.node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return x.findings
}
