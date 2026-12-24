module rules

import estree
import time

// Port of the `unicorn/no-caught-error-message-rewrite` rule of eslint-plugin-unicorn 81.0.2:
// `error.message = …` before `throw error` in the catch clause of that error.

const uncem_messages = {
	'no-caught-error-message-rewrite': 'Avoid rewriting the message of a caught error before rethrowing it.'
}

fn (mut c Checker) lint_unicorn_no_caught_error_message_rewrite(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .throw_statement {
			continue
		}
		stats.checked++
		argument := un_unwrap_ts_expression(t, unclasses_child(t, node, .argument))
		v := c.uncem_variable(root, t, argument)
		if v < 0 || !c.uncem_is_caught_error(root, t, v, argument) {
			continue
		}
		for target in c.uncem_previous_targets(root, t, node, v) {
			findings << Finding{
				stmt:       c.es_tree_position(t, target)
				message_id: 'no-caught-error-message-rewrite'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncem_variable is `getIdentifierReference(identifier, scope)?.resolved`, -1 for none.
fn (mut c Checker) uncem_variable(root C.vt_node, t &estree.EsTree, node int) int {
	if !un_is_type(t, node, .identifier) {
		return -1
	}
	tree := c.scope_tree(root)
	reference := unc_identifier_reference(tree, t.ts_node(node) or { return -1 }, c.unb_scope_of(root,
		t, node))
	return if reference < 0 { -1 } else { tree.references[reference].resolved }
}

// uncem_is_caught_error: the variable is the parameter of a catch clause of the function of the
// `throw`, and nothing writes it.
fn (mut c Checker) uncem_is_caught_error(root C.vt_node, t &estree.EsTree, v int, argument int) bool {
	tree := c.scope_tree(root)
	if tree.variables[v].defs.len == 0 || tree.variables[v].defs[0].kind != .catch_clause {
		return false
	}
	name := c.es_index_of(t, tree.variables[v].defs[0].name) or { return false }
	clause := t.nodes[name].parent
	if !un_is_type(t, clause, .catch_clause) || unclasses_child(t, clause, .param) != name
		|| tree.scopes[tree.variables[v].scope].variable_scope != tree.scopes[c.unb_scope_of(root, t, argument)].variable_scope {
		return false
	}
	for index in tree.variables[v].references {
		reference := tree.references[index]
		if reference.write {
			return false
		}
		identifier := c.un_reference_node(t, reference.identifier) or { continue }
		if unb_is_left_hand_side(t, identifier) {
			return false
		}
	}
	return true
}

// uncem_target ports getMessageAssignmentTarget: the `error.message` an expression assigns, -1 for
// none.
fn (mut c Checker) uncem_target(root C.vt_node, t &estree.EsTree, expression int, v int) int {
	assignment := un_unwrap_ts_expression(t, expression)
	if !un_is_type(t, assignment, .assignment_expression) {
		return -1
	}
	target := un_unwrap_ts_expression(t, unclasses_child(t, assignment, .left))
	if !un_is_type(t, target, .member_expression) {
		return -1
	}
	receiver := un_unwrap_ts_expression(t, unclasses_child(t, target, .object))
	if !un_is_type(t, receiver, .identifier)
		|| c.unclasses_static_property_name(t, target) or { '' } != 'message'
		|| c.uncem_variable(root, t, receiver) != v {
		return -1
	}
	return target
}

// uncem_previous_targets ports getPreviousMessageAssignmentTargets.
fn (mut c Checker) uncem_previous_targets(root C.vt_node, t &estree.EsTree, node int, v int) []int {
	parent := t.nodes[node].parent
	statements := if t.typ(parent) == .switch_case {
		unclasses_list(t, parent, .consequent)
	} else {
		unclasses_list(t, parent, .body)
	}
	index := statements.index(node)
	if index <= 0 {
		return []
	}
	mut last := -1
	for statement in statements[..index] {
		if t.typ(statement) in [.break_statement, .continue_statement, .return_statement,
			.throw_statement] {
			return []
		}
		if t.typ(statement) != .expression_statement {
			continue
		}
		target := c.uncem_target(root, t, unclasses_child(t, statement, .expression), v)
		if target >= 0 {
			last = target
		}
	}
	if last >= 0 {
		return [last]
	}
	previous := statements[index - 1]
	if t.typ(previous) != .if_statement {
		return []
	}
	mut targets := []int{}
	for branch in [unclasses_child(t, previous, .consequent), unclasses_child(t, previous, .alternate)] {
		target := c.uncem_target(root, t, unim_only_expression(t, branch), v)
		if target >= 0 {
			targets << target
		}
	}
	return targets
}
