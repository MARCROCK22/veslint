module rules

import estree
import time

// Port of the `unicorn/prefer-dom-node-text-content` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const updnt_messages = {
	'error':      'Prefer `.textContent` over `.innerText`.'
	'suggestion': 'Switch to `.textContent`.'
}

fn (mut c Checker) lint_unicorn_prefer_dom_node_text_content(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for current in 0 .. t.nodes.len {
		mut node := current
		mut text := 'textContent'
		if un_is_member(t, current, properties: ['innerText']) {
			stats.checked++
			if c.undom_is_known_non_dom_node(mut ctx, t.node(current, .object) or { continue }) {
				continue
			}
			node = t.node(current, .property) or { continue }
		} else if updnt_is_pattern_key(t, current) {
			stats.checked++
			property := t.nodes[current].parent
			if c.updnt_is_known_non_dom_pattern(mut ctx, t.nodes[property].parent) {
				continue
			}
			if t.flag(property, .shorthand) or { false } {
				text = 'textContent: innerText'
			}
		} else {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'error'
			suggestions: [
				Suggestion{
					message_id: 'suggestion'
					fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// updnt_is_pattern_key: the key `innerText` of a property of an object pattern.
fn updnt_is_pattern_key(t &estree.EsTree, node int) bool {
	if t.typ(node) != .identifier || t.string_of(node, .name) or { '' } != 'innerText' {
		return false
	}
	property := t.nodes[node].parent
	if !un_is_type(t, property, .property) || t.node(property, .key) or { -1 } != node
		|| t.flag(property, .computed) or { false }
		|| t.string_of(property, .kind) or { '' } != 'init' {
		return false
	}
	pattern := t.nodes[property].parent
	return un_is_type(t, pattern, .object_pattern)
		&& property in t.list(pattern, .properties) or { []int{} }
}

// updnt_is_known_non_dom_pattern ports isKnownNonDomObjectPattern.
fn (mut c Checker) updnt_is_known_non_dom_pattern(mut ctx UnCtx, pattern int) bool {
	if c.undom_is_known_non_dom_node(mut ctx, pattern) {
		return true
	}
	t := ctx.t
	parent := t.nodes[pattern].parent
	if un_is_type(t, parent, .variable_declarator) {
		if t.node(parent, .id) or { -1 } != pattern {
			return false
		}
		return c.undom_is_known_non_dom_node(mut ctx, t.node(parent, .init) or { return false })
	}
	return un_is_type(t, parent, .assignment_expression)
		&& t.node(parent, .left) or { -1 } == pattern
		&& c.undom_is_known_non_dom_node(mut ctx, t.node(parent, .right) or { return false })
}
