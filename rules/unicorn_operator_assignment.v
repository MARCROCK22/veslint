module rules

import estree
import time

// Port of the `unicorn/operator-assignment` rule of eslint-plugin-unicorn 81.0.2: ESLint core's
// (operator_assignment.v), with its option, which also reports a template literal that starts with the
// target (a = `${a}b`).

const unoa_messages = {
	'replaced':                       'Assignment (=) can be replaced with operator assignment ({{operator}}).'
	'unexpected':                     'Unexpected operator assignment ({{operator}}) shorthand.'
	'operator-assignment/suggestion': 'Use `+=` assignment.'
}

fn (mut c Checker) lint_unicorn_operator_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(unicorn_operator_assignment)
	saved := c.unc_lend_options(operator_assignment, options)
	defer {
		c.unc_return_options(operator_assignment, saved)
	}
	mut findings := c.lint_operator_assignment(root, abs_path, mut stats)!
	if oa_never(options)! {
		return findings
	}
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .assignment_expression {
			findings << c.unoa_template_problem(t, tokens, node) or { continue }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unoa_template_problem ports getTemplateLiteralProblem.
fn (c &Checker) unoa_template_problem(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	if unternary_operator(t, node) != '=' || t.typ(left) != .identifier
		|| t.typ(right) != .template_literal {
		return none
	}
	quasis := t.list(right, .quasis)?
	expressions := t.list(right, .expressions)?
	if quasis.len < 2 || expressions.len == 0 || t.typ(expressions[0]) != .identifier
		|| unternary_name(t, expressions[0]) != unternary_name(t, left) {
		return none
	}
	// `quasis[0].value.raw !== ''`: a `\` and a line break are not empty.
	template_start, template_end := t.nodes[right].start, t.nodes[right].end
	if c.src[template_start + 1..template_start + 3] != '\${' {
		return none
	}
	// After the `}` of the first expression.
	tail := UnbRange{t.nodes[quasis[1]].start + 1, template_end}
	tail_text := '`${c.src[tail.start..tail.end]}'
	if tail_text == '``' {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'replaced'
		data:       {
			'operator': '+='
		}
	}
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [tail], false) {
		return finding
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'operator-assignment/suggestion'
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${c.un_text(t, left)} += ${tail_text}')
			},
		]
	}
}
