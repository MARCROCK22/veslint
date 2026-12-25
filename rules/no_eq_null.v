module rules

import time
import treesitter { node_field, node_kind, position_of }

// Port of the `no-eq-null` rule of ESLint 10.17.0 (it has no options), with its
// suggestions.

const neqn_messages = {
	'unexpected':             "Use '{{expectedOperator}}' to compare with null."
	'replaceOperator':        "Use '{{expectedOperator}}' to compare with null only."
	'addUndefinedComparison': esfx_add_undefined_comparison
}

fn (mut c Checker) lint_no_eq_null(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for node in c.nodes_of_kinds(root, ['binary_expression'], []) {
		stats.checked++
		operator := operator_of(node)
		if operator !in ['==', '!='] {
			continue
		}
		left := unwrap_parens(node_field(node, 'left') or { continue })
		right := unwrap_parens(node_field(node, 'right') or { continue })
		if node_kind(left) != 'null' && node_kind(right) != 'null' {
			continue
		}
		token := c.esfx_operator_token(root, node) or { continue }
		data := {
			'expectedOperator': '${operator}='
		}
		_, replace := c.suggestion('replaceOperator', data, [
			fix_replace_range(token.start, token.end, '${operator}='),
		])!
		mut suggestions := [replace]
		added, with_undefined := c.suggestion('addUndefinedComparison', data, c.esfx_add_undefined_comparison_fixes(root,
			node, token))!
		if added {
			suggestions << with_undefined
		}
		findings << Finding{
			stmt:        position_of(node)
			message_id:  'unexpected'
			data:        data
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
