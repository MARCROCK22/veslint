module rules

import estree
import json2
import time

// Port of the `prefer-promise-reject-errors` rule of ESLint 10.17.0, with its option; typescript-eslint's
// rule of the same name, which looks at the types, is in prefer_promise_reject_errors.v.

fn ceppre_options(options []json2.Any) !bool {
	return option_object(core_prefer_promise_reject_errors, options, ['allowEmptyReject'])!.bool_value('allowEmptyReject')!
}

fn (mut c Checker) lint_core_prefer_promise_reject_errors(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow_empty := ceppre_options(c.rule_options(core_prefer_promise_reject_errors))!
	mut findings := []Finding{}
	// Only a `\u` escape writes the name otherwise.
	if !c.src.contains('Promise') && !c.src.contains('\\u') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		node := step.node
		// Promise.reject(value)
		if !step.leave && t.typ(node) == .call_expression {
			stats.checked++
			callee := ceu_child(t, node, .callee)
			if es_tree_is_specific_member_access(t, callee, 'Promise', 'reject')
				&& c.ceppre_is_global(root, t, ceu_child(t, es_tree_skip_chain(t, callee), .object))
				&& c.ceppre_is_reported(root, t, node, allow_empty) {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'rejectAnError'
				}
			}
		}
		// new Promise((resolve, reject) => …)
		if step.leave && t.typ(node) == .new_expression {
			for call in c.ceppre_reject_calls(root, t, node) {
				if c.ceppre_is_reported(root, t, call, allow_empty) {
					findings << Finding{
						stmt:       c.es_tree_position(t, call)
						message_id: 'rejectAnError'
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ceppre_is_global ports isGlobalReference.
fn (mut c Checker) ceppre_is_global(root C.vt_node, t &estree.EsTree, node int) bool {
	return ceu_is_type(t, node, .identifier)
		&& c.es_is_global_reference(root, t.ts_node(node) or { return false })
}

// ceppre_is_reported ports checkRejectCall.
fn (mut c Checker) ceppre_is_reported(root C.vt_node, t &estree.EsTree, call int, allow_empty bool) bool {
	args := t.list(call, .arguments) or { []int{} }
	if args.len == 0 {
		return !allow_empty
	}
	return !es_could_be_error(t, args[0]) || (es_tree_is_specific_id(t, args[0], 'undefined')
		&& c.ceppre_is_global(root, t, args[0]))
}

// ceppre_reject_calls are the calls of the second parameter of the executor of a `new Promise`.
fn (mut c Checker) ceppre_reject_calls(root C.vt_node, t &estree.EsTree, node int) []int {
	mut calls := []int{}
	callee := ceu_child(t, node, .callee)
	args := t.list(node, .arguments) or { []int{} }
	if !es_tree_is_specific_id(t, callee, 'Promise') || args.len == 0
		|| t.typ(args[0]) !in [.arrow_function_expression, .function_expression]
		|| !c.ceppre_is_global(root, t, callee) {
		return calls
	}
	params := t.list(args[0], .params) or { []int{} }
	if params.len < 2 || t.typ(params[1]) != .identifier {
		return calls
	}
	name := ceu_name(t, params[1])
	executor := t.ts_node(args[0]) or { return calls }
	tree := c.scope_tree(root)
	// The first variable with the name: that of a function expression called as its parameter.
	for v in c.es_declared_variables(root, executor) {
		if tree.variables[v].name != name {
			continue
		}
		for r in tree.variables[v].references {
			if !tree.references[r].read {
				continue
			}
			identifier := c.es_index_of(t, tree.references[r].identifier) or { continue }
			parent := ceu_parent(t, identifier)
			if ceu_is_type(t, parent, .call_expression)
				&& ceu_child(t, parent, .callee) == identifier {
				calls << parent
			}
		}
		break
	}
	return calls
}
