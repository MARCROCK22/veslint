module rules

import time

// Port of the `unicorn/require-spread-parentheses` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix. It also runs on the expressions of Vue templates (checkVueTemplate).

const unrsp_messages = {
	'require-spread-parentheses': 'Wrap the spread argument in parentheses.'
}

fn (mut c Checker) lint_unicorn_require_spread_parentheses(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut findings := c.vue_wrap_template(unicorn_require_spread_parentheses, abs_path, mut stats)!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.spread_element, .jsx_spread_attribute] || !t.visits(node) {
			continue
		}
		argument := t.node(node, .argument) or { continue }
		stats.checked++
		is_loose := t.typ(argument) in [.assignment_expression, .binary_expression,
			.conditional_expression, .logical_expression, .sequence_expression, .ts_as_expression,
			.ts_satisfies_expression, .ts_type_assertion]
			|| (typ == .spread_element && t.typ(argument) in [.await_expression, .yield_expression])
		if !is_loose || c.un_is_parenthesized(t, tokens, argument) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, argument)
			message_id: 'require-spread-parentheses'
		}
		start, end := t.nodes[argument].start, t.nodes[argument].end
		comments := tokens.comments_before(start)
		// The parenthesis could change the line where TypeScript reports the error.
		if comments.any(c.unb_comment_value(it).contains('@ts-expect-error')
			|| c.unb_comment_value(it).contains('@ts-ignore')) {
			findings << finding
			continue
		}
		// The comments stay inside, so that a JSDoc type is not one of the parentheses.
		opening := if comments.len > 0 { comments[0].start } else { start }
		findings << c.unarrays2_with_fixes(finding, [
			fix_insert_at(opening, '('),
			fix_insert_at(end, ')'),
		])
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
