module rules

import estree
import json2
import time

// Port of the `no-eval` rule of ESLint 10.17.0.

const neval_messages = {
	'unexpected': '`eval` can be harmful.'
}

const neval_global_objects = ['global', 'window', 'globalThis']

fn neval_options(options []json2.Any) !bool {
	o := option_object(no_eval, options, ['allowIndirect'])!
	return o.bool_value('allowIndirect')!
}

// NevalThis is a `this` scope (funcInfo): the program, a function that is not an arrow, a static block or
// the value of a class field.
struct NevalThis {
	node                   int
	strict                 bool
	is_top_level_of_script bool
mut:
	default_this bool
	initialized  bool
}

fn (mut c Checker) lint_no_eval(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow_indirect := neval_options(c.rule_options(no_eval))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	// The direct calls. An optional one (`eval?.('a')`) is not a direct eval.
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		if es_tree_is_specific_id(t, callee, 'eval')
			&& !(allow_indirect && (t.flag(node, .optional) or { false })) {
			findings << c.neval_finding(t, callee)
		}
	}
	if !allow_indirect {
		c.neval_this_accesses(root, t, mut findings)
		c.neval_global_accesses(root, t, mut findings)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// neval_finding ports report: always on the name `eval` (the property of a member expression).
fn (c &Checker) neval_finding(t &estree.EsTree, node int) Finding {
	location := if t.typ(node) == .member_expression {
		t.node(node, .property) or { node }
	} else {
		node
	}
	return Finding{
		stmt:       c.es_tree_position(t, location)
		message_id: 'unexpected'
	}
}

// neval_this_accesses reports `this.eval` where `this` may be the global object.
fn (mut c Checker) neval_this_accesses(root C.vt_node, t &estree.EsTree, mut findings []Finding) {
	tree := c.scope_tree(root)
	mut stack := []NevalThis{}
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		// `PropertyDefinition > *.value`, whatever the value is: a function pushes its own one too.
		parent := t.nodes[node].parent
		is_field_value := cmi_is_type(t, parent, .property_definition)
			&& t.node(parent, .value) or { -1 } == node
		is_function := typ in [.function_declaration, .function_expression] && node !in t.foreign
		if step.leave {
			if is_field_value {
				stack.pop()
			}
			if is_function || typ in [.static_block, .program] {
				stack.pop()
			}
			continue
		}
		if typ == .program {
			// The features are the ones of the configuration: `commonjs` does not set globalReturn.
			global_return := c.scope_setup.global_return
			is_module := !c.scope_setup.script
			stack << NevalThis{
				node:                   node
				strict:                 tree.is_strict(0) || is_module || (global_return
					&& tree.scopes[0].children.len > 0 && tree.is_strict(tree.scopes[0].children[0]))
				is_top_level_of_script: !is_module && !global_return
				default_this:           true
				initialized:            true
			}
		}
		if is_function || typ == .static_block {
			scope := if ts := t.ts_node(node) { tree.function_scope_of(ts) } else { -1 }
			// The code of a class is always strict.
			strict := typ == .static_block || tree.is_strict(scope)
			stack << NevalThis{
				node:        node
				strict:      strict
				initialized: strict
			}
		}
		if is_field_value {
			stack << NevalThis{
				node:        node
				strict:      true
				initialized: true
			}
		}
		if typ != .this_expression || stack.len == 0
			|| !es_tree_is_specific_member_access(t, parent, '', 'eval') {
			continue
		}
		mut info := stack.last()
		if !info.initialized {
			info.initialized = true
			if ts := t.ts_node(info.node) {
				info.default_this = c.nith_is_default_this_binding(root, ts, true)
			}
			stack[stack.len - 1] = info
		}
		if info.is_top_level_of_script || (!info.strict && info.default_this) {
			findings << c.neval_finding(t, parent)
		}
	}
}

// neval_global_accesses ports reportAccessingEval and reportAccessingEvalViaGlobalObject: `eval` where it
// is not called, and `window.eval`, `window.window.eval`…
fn (mut c Checker) neval_global_accesses(root C.vt_node, t &estree.EsTree, mut findings []Finding) {
	tree := c.scope_tree(root)
	for identifier in neval_references(tree, 'eval') {
		id := c.un_reference_node(t, identifier) or { continue }
		parent := t.nodes[id].parent
		if cmi_is_type(t, parent, .call_expression) && t.node(parent, .callee) or { -1 } == id {
			continue
		}
		findings << c.neval_finding(t, id)
	}
	for name in neval_global_objects {
		for identifier in neval_references(tree, name) {
			id := c.un_reference_node(t, identifier) or { continue }
			mut node := t.nodes[id].parent
			for es_tree_is_specific_member_access(t, node, '', name) {
				node = t.nodes[node].parent
			}
			if es_tree_is_specific_member_access(t, node, '', 'eval') {
				findings << c.neval_finding(t, node)
			}
		}
	}
}

// neval_references are the identifiers of the references of a variable of the global scope, declared in
// the file or not.
fn neval_references(tree &ScopeTree, name string) []C.vt_node {
	v := tree.own_variable(0, name)
	if v < 0 {
		return []C.vt_node{}
	}
	return tree.variables[v].references.filter(!tree.references[it].virtual).map(tree.references[it].identifier)
}
