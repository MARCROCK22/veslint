module rules

import time
import x.json2

// Port of the `@stylistic/no-confusing-arrow` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`allowParens`, true by default, and `onlyOneSimpleParam`) and its fixes.

const snca_messages = {
	'confusing': 'Arrow function used ambiguously with a conditional expression.'
}

struct SncaOptions {
	allow_parens          bool
	only_one_simple_param bool
}

fn snca_options(given []json2.Any) !SncaOptions {
	object := sty_option_object(sty_options(given, decoded_default_options(stylistic_no_confusing_arrow)),
		0)
	return SncaOptions{
		allow_parens:          sty_option_bool(object, 'allowParens') or { false }
		only_one_simple_param: sty_option_bool(object, 'onlyOneSimpleParam') or { false }
	}
}

fn (mut c Checker) lint_stylistic_no_confusing_arrow(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := snca_options(c.rule_options(stylistic_no_confusing_arrow))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .arrow_function_expression {
			continue
		}
		stats.checked++
		body := t.node(node, .body) or { continue }
		if t.typ(body) != .conditional_expression
			|| (options.allow_parens && c.slay_is_parenthesised(t, tokens, body)) {
			continue
		}
		if options.only_one_simple_param {
			params := t.list(node, .params) or { []int{} }
			if params.len != 1 || t.typ(params[0]) != .identifier {
				continue
			}
		}
		start := t.nodes[body].start
		end := t.nodes[body].end
		// Without `allowParens` parentheses do not help.
		mut fix := ?Fix(none)
		if options.allow_parens {
			fix = fix_replace_range(start, end, '(' + c.src[start..end] + ')')
		}
		findings << c.slay_finding(t.nodes[node].start, t.nodes[node].end, 'confusing', fix)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
