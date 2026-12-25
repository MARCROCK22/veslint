module rules

import json2
import time

// Port of the `@stylistic/jsx-newline` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`prevent` and `allowMultilines`) and its fixes: the empty lines between the elements and
// expressions of an element. How it reads and changes a text is that of eslint-plugin-react's rule
// (rjnl_*).

const sjnl_messages = {
	'require':         'JSX element should start in a new line'
	'prevent':         'JSX element should not start in a new line'
	'allowMultilines': 'Multiline JSX elements should start in a new line'
}

struct SjnlOptions {
	prevent          bool
	allow_multilines bool
}

fn sjnl_options(options []json2.Any) !SjnlOptions {
	given := sty_option_object(options, 0)
	return SjnlOptions{
		prevent:          rea_flag(given, 'prevent', false)
		allow_multilines: rea_flag(given, 'allowMultilines', false)
	}
}

fn (mut c Checker) lint_stylistic_jsx_newline(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjnl_options(c.rule_options(stylistic_jsx_newline))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		children := rea_children(t, node)
		for i, element in children {
			if i + 2 >= children.len || !rjnl_is_element(t, element)
				|| !rea_is_text(t, children[i + 1]) || rjnl_is_block_comment(t, element) {
				continue
			}
			stats.checked++
			space := children[i + 1]
			without := !rjnl_has_empty_line(rea_child_value(t, space))
			mut is_multiline := false
			if options.allow_multilines {
				// The next element or expression that is no comment.
				next := children[i + 2..].filter(rjnl_is_element(t, it)
					&& !rjnl_is_block_comment(t, it))
				is_multiline = rea_is_multiline(t, element)
					|| (next.len > 0 && rea_is_multiline(t, next[0]))
			}
			is_right := if is_multiline { !without } else { without == options.prevent }
			if is_right {
				continue
			}
			prevent := options.prevent && !is_multiline
			findings << Finding{
				stmt:       c.es_tree_position(t, children[i + 2])
				message_id: if is_multiline {
					'allowMultilines'
				} else if prevent {
					'prevent'
				} else {
					'require'
				}
				has_fix:    true
				fix:        fix_replace_range(t.nodes[space].start, t.nodes[space].end, if prevent {
					rjnl_replace(rh_text(t, space), '\n\n', '\n')
				} else {
					rjnl_replace(rh_text(t, space), '\n', '\n\n')
				})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
