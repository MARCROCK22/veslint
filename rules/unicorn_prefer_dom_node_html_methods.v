module rules

import estree
import time
import json2

// Port of the `unicorn/prefer-dom-node-html-methods` rule of eslint-plugin-unicorn 81.0.2, with its
// options (checkGetHTML, checkSetHTML), fix and suggestion.

const updnh_messages = {
	'prefer-dom-node-html-methods/read':             'Prefer `.getHTML()` over `.innerHTML`.'
	'prefer-dom-node-html-methods/write':            'Prefer `.setHTML()` over assigning to `.innerHTML`.'
	'prefer-dom-node-html-methods/write-suggestion': 'Switch to `.setHTML()`.'
}

struct UpdnhOptions {
	check_get_html bool
	check_set_html bool
}

fn updnh_options(options []json2.Any) !UpdnhOptions {
	o := option_object(unicorn_prefer_dom_node_html_methods, options, ['checkGetHTML', 'checkSetHTML'])!
	return UpdnhOptions{
		check_get_html: o.bool_value('checkGetHTML')!
		check_set_html: o.bool_value('checkSetHTML')!
	}
}

fn (mut c Checker) lint_unicorn_prefer_dom_node_html_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := updnh_options(c.rule_options(unicorn_prefer_dom_node_html_methods))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if opts.check_get_html && updnh_is_inner_html(t, node) && !unb_is_left_hand_side(t, node) {
			stats.checked++
			findings << c.updnh_read(t, tokens, node) or { continue }
		} else if opts.check_set_html && t.typ(node) == .assignment_expression
			&& updnh_is_inner_html(t, t.node(node, .left) or { -1 }) {
			stats.checked++
			findings << c.updnh_write(t, tokens, node) or { continue }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn updnh_is_inner_html(t &estree.EsTree, node int) bool {
	return un_is_member(t, node, properties: ['innerHTML'], computed: false)
}

// updnh_is_callee_or_tag ports isCalleeOrTag.
fn updnh_is_callee_or_tag(t &estree.EsTree, node int) bool {
	expression := unb_outermost_chain_and_ts(t, node)
	parent := t.nodes[expression].parent
	if parent < 0 {
		return false
	}
	return (t.typ(parent) in [.call_expression, .new_expression]
		&& t.node(parent, .callee) or { -1 } == expression)
		|| (t.typ(parent) == .tagged_template_expression
			&& t.node(parent, .tag) or { -1 } == expression)
}

fn (c &Checker) updnh_read(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	property := t.node(node, .property)?
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-dom-node-html-methods/read'
	}
	if updnh_is_callee_or_tag(t, node) {
		return finding
	}
	needs_parens := c.unb_is_in_unparenthesized_new_callee(t, tokens, node)
	mut fixes := [
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'getHTML'),
		fix_insert_at(t.nodes[node].end, if needs_parens { '())' } else { '()' }),
	]
	if needs_parens {
		fixes << fix_insert_at(t.nodes[node].start, '(')
	}
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}
}

fn (c &Checker) updnh_write(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	object := t.node(left, .object)?
	finding := Finding{
		stmt:       c.es_tree_position(t, t.node(left, .property)?)
		message_id: 'prefer-dom-node-html-methods/write'
	}
	if t.string_of(node, .operator)? != '=' || !unc_is_value_not_usable(t, node)
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, tokens, object),
			c.unb_parenthesized_range(t, tokens, right),
		], false) {
		return finding
	}
	object_text := c.unb_member_object_text(t, tokens, object, node)
	value := c.un_parenthesized_text(t, tokens, right)
	mut fixes := [
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${object_text}.setHTML(${value})'),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	if !has_fix {
		return finding
	}
	return Finding{
		...finding
		suggestions: [Suggestion{
			message_id: 'prefer-dom-node-html-methods/write-suggestion'
			fix:        fix
		}]
	}
}
