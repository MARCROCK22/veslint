module rules

import estree
import json2
import time

// Port of the `unicorn/require-css-escape` rule of eslint-plugin-unicorn 81.0.2, with its option
// (checkAllSelectors) and fix.

const udce_messages = {
	'require-css-escape': 'Use `CSS.escape()` for interpolated values in CSS selectors.'
}

struct UdceOptions {
	check_all_selectors bool
}

fn udce_options(options []json2.Any) !UdceOptions {
	o := option_object(unicorn_require_css_escape, options, ['checkAllSelectors'])!
	return UdceOptions{
		check_all_selectors: o.bool_value('checkAllSelectors')!
	}
}

fn (mut c Checker) lint_unicorn_require_css_escape(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := udce_options(c.rule_options(unicorn_require_css_escape))!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:           ['closest', 'matches', 'querySelector', 'querySelectorAll']
			minimum_arguments: 1
		) {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		template := (t.list(node, .arguments) or { continue })[0]
		if t.typ(template) != .template_literal
			|| unc_is_node_value_not_dom_node(t, t.node(callee, .object) or { continue }) {
			continue
		}
		for i, expression in t.list(template, .expressions) or { continue } {
			if un_is_method_call(t, expression,
				objects:          ['CSS']
				methods:          ['escape']
				arguments_length: 1
				optional_call:    false
				optional_member:  false
			) || (!opts.check_all_selectors && !udce_is_in_attribute(t, template, i)) {
				continue
			}
			open, close := if t.typ(expression) == .sequence_expression {
				'((', '))'
			} else {
				'(', ')'
			}
			has_fix, fix := c.merge_fixes([
				fix_insert_at(t.nodes[expression].start, 'CSS.escape${open}'),
				fix_insert_at(t.nodes[expression].end, close),
			])!
			findings << Finding{
				stmt:       c.es_tree_position(t, expression)
				message_id: 'require-css-escape'
				has_fix:    has_fix
				fix:        fix
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// udce_is_in_attribute ports isAttributeSelectorInterpolation: a `[` is open before the expression,
// and a `]` comes after it.
fn udce_is_in_attribute(t &estree.EsTree, template int, index int) bool {
	texts := (t.list(template, .quasis) or { return false }).map(undom_cooked(t, it))
	before := texts[..index + 1].join('')
	return (before.last_index('[') or { -1 }) > (before.last_index(']') or { -1 })
		&& texts[index + 1..].any(it.contains(']'))
}
