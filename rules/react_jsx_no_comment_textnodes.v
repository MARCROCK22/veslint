module rules

import time

// Port of the `react/jsx-no-comment-textnodes` rule of eslint-plugin-react 7.37.5 (no options): the
// text of an element has no line that starts as a comment.

const rjct_messages = {
	'putCommentInBraces': 'Comments inside children section of tag should be placed inside braces'
}

fn (mut c Checker) lint_react_jsx_no_comment_textnodes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	comment := c.cached_js_regex(r'^\s*\/(\/|\*)', 'm')!
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_text(t, node) {
			continue
		}
		stats.checked++
		parent := t.typ(t.nodes[node].parent)
		if parent in [.jsx_attribute, .jsx_expression_container]
			|| !parent.type_name().contains('JSX') {
			continue
		}
		text := rh_text(t, node)
		if !text.contains('/') || !(comment.test(utf16_units(text)) or { false }) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'putCommentInBraces'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
