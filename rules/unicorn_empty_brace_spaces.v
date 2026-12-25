module rules

import time

// Port of the `unicorn/empty-brace-spaces` rule of eslint-plugin-unicorn 81.0.2, with its fix, for
// JavaScript and for CSS (the listeners for JSON, TOML, SOML and YAML have no use here).

const unebs_messages = {
	'empty-brace-spaces': 'Do not add spaces between braces.'
}

fn (mut c Checker) lint_unicorn_empty_brace_spaces(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	tree := c.es_tree(root, abs_path) or { return findings }
	t, tokens := c.file_view(tree)
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.block_statement, .class_body, .static_block, .object_expression] {
			continue
		}
		children := if typ == .object_expression {
			t.list(node, .properties)
		} else {
			t.list(node, .body)
		}
		if (children or { []int{} }).len > 0 || t.nodes[node].start < 0
			|| c.svelte_wrapper_es_statement(tree, node) {
			continue
		}
		stats.checked++
		opening := c.un_token_after_punctuator(tokens, t.nodes[node].start, '{') or { continue }
		start := opening.end
		end := t.nodes[node].end - 1
		if start >= end || !c.src[start..end].runes().all(is_js_space(it)) {
			continue
		}
		findings << c.uncss_brace_finding(start, end)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) uncss_brace_finding(start int, end int) Finding {
	return Finding{
		stmt:       c.position_range(start, end)
		message_id: 'empty-brace-spaces'
		text_loc:   true
		has_fix:    true
		fix:        fix_remove_range(start, end)
	}
}

// uncss_empty_brace_spaces is the rule on a .css file.
fn (mut f CssFile) uncss_empty_brace_spaces() {
	for i, step in f.steps {
		if step.leaves || step.node.kind != .block || step.node.children.len > 0 {
			continue
		}
		start := step.node.start + 1
		end := step.node.end - 1
		if start < end && f.src[start..end].runes().all(is_js_space(it)) {
			f.at(i, '01Block')
			f.uncss_add(f.checker.uncss_brace_finding(start, end))
		}
	}
}
