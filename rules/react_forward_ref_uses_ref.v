module rules

import estree
import time

// Port of the `react/forward-ref-uses-ref` rule of eslint-plugin-react 7.37.5: the component of
// `forwardRef` has a parameter for the ref.

const rfru_messages = {
	'missingRefParameter': 'forwardRef is used with this component but no ref parameter is set'
	'addRefParameter':     'Add a ref parameter'
	'removeForwardRef':    'Remove forwardRef wrapper'
}

// rfru_is_forward_ref is isForwardRefCall.
fn rfru_is_forward_ref(t &estree.EsTree, call int) bool {
	if rea_typ(t, call) != .call_expression {
		return false
	}
	mut callee := rh_child(t, call, .callee)
	if rea_typ(t, callee) == .member_expression {
		callee = rh_child(t, callee, .property)
	}
	return rea_typ(t, callee) == .identifier && rh_name(t, callee) == 'forwardRef'
}

fn (mut c Checker) lint_react_forward_ref_uses_ref(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		typ := rea_typ(t, node)
		if step.leave || typ !in [.function_expression, .arrow_function_expression] {
			continue
		}
		stats.checked++
		call := t.nodes[node].parent
		params := t.list(node, .params) or { []int{} }
		if params.len != 1 || !rfru_is_forward_ref(t, call) {
			continue
		}
		start, end := t.nodes[params[0]].start, t.nodes[params[0]].end
		mut add := typ == .arrow_function_expression
		if add {
			before := f.tokens.before(start, false) or { SourceToken{} }
			after := f.tokens.after(end, false) or { SourceToken{} }
			add = t.src[before.start..before.end] != '(' || t.src[after.start..after.end] != ')'
		}
		mut fixes := []Fix{}
		if add {
			fixes << Fix{
				start: start
				end:   start
				text:  '('
			}
		}
		fixes << Fix{
			start: end
			end:   end
			text:  if add { ', ref)' } else { ', ref' }
		}
		_, fix := c.merge_fixes(fixes)!
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'missingRefParameter'
			suggestions: [
				Suggestion{
					message_id: 'addRefParameter'
					fix:        fix
				},
				Suggestion{
					message_id: 'removeForwardRef'
					fix:        Fix{
						start: t.nodes[call].start
						end:   t.nodes[call].end
						text:  f.text(node)
					}
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
