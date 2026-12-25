module rules

import json2
import time

// Port of the `default-case` rule of ESLint 10.17.0.

const dfc_messages = {
	'missingDefaultCase': 'Expected a default case.'
}

// dfc_options reads commentPattern ('' for the default one, /^no default$/iu).
fn dfc_options(options []json2.Any) !string {
	o := option_object(core_default_case, options, ['commentPattern'])!
	pattern := o.values['commentPattern'] or { return '' }
	if pattern !is string {
		return error('the option `commentPattern` of `${core_default_case}` must be a string')
	}
	return pattern as string
}

fn (mut c Checker) lint_core_default_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	pattern := dfc_options(c.rule_options(core_default_case))!
	mut comment_pattern := if pattern != '' {
		c.unc_regexp(pattern, 'u')!
	} else {
		c.unc_regexp('^no default$', 'iu')!
	}
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave || t.typ(step.node) != .switch_statement {
			continue
		}
		node := step.node
		cases := t.list(node, .cases) or { continue }
		if cases.len == 0 {
			continue
		}
		stats.checked++
		if cases.any(t.node(it, .test) == none) {
			continue
		}
		tokens := c.un_tokens(t)
		// The last comment after the last case may say that there is none.
		comments := tokens.comments_after(t.nodes[cases.last()].end)
		if comments.len > 0
			&& unc_regexp_test(mut comment_pattern, js_trim(c.unb_comment_value(comments.last()))) {
			continue
		}
		// To the `)` before the first case.
		mut end := t.nodes[node].end
		mut at := t.nodes[cases[0]].start
		for {
			token := tokens.before(at, false) or { break }
			if c.token_is(token, ')') {
				end = token.end
				break
			}
			at = token.start
		}
		findings << Finding{
			stmt:       c.position_range(t.nodes[node].start, end)
			message_id: 'missingDefaultCase'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
