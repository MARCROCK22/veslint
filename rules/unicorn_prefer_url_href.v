module rules

import time

// Port of the `unicorn/prefer-url-href` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its fix. Like unicorn's, it reads types when the parser has a program.

const upurlh_messages = {
	'prefer-url-href': 'Prefer `URL#href` over stringifying a `URL`.'
}

fn (mut c Checker) lint_unicorn_prefer_url_href(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		range := unb_node_range(t, node)
		mut reported := callee
		mut fixes := []Fix{}
		if un_is_method_call(t, node,
			methods:          ['toString']
			arguments_length: 0
			optional_call:    false
			optional_member:  false
			computed:         false
		) && c.unweb_is_url(mut ctx, t.node(callee, .object) or { continue }) {
			reported = t.node(callee, .property) or { continue }
			start := t.nodes[reported].start
			if !c.unb_would_remove_comments(tokens, UnbRange{start, range.end}, [], false)
				&& !c.un_is_parenthesized(t, tokens, callee)
				&& c.unweb_is_fresh_url(ctx, t.node(callee, .object) or { continue }) {
				fixes << fix_replace_range(start, range.end, 'href')
				fixes << c.unb_fix_space_around_keyword(t, tokens, node)
			}
		} else {
			if !un_is_call(t, node, names: ['String'], arguments_length: 1, optional: false)
				|| !c.unb_is_global_identifier(root, t, callee) {
				continue
			}
			argument := (t.list(node, .arguments) or { continue })[0]
			if !c.unweb_is_url(mut ctx, argument) {
				continue
			}
			start, end := c.un_parenthesized_range(t, tokens, argument)
			if !c.unb_would_remove_comments(tokens, range, [UnbRange{start, end}], false)
				&& c.unweb_is_fresh_url(ctx, argument) {
				mut text := '${c.unb_member_object_text(t, tokens, argument, -1)}.href'
				if c.unb_needs_semicolon(t, tokens, tokens.before(range.start, false), text) {
					text = ';' + text
				}
				fixes << c.unb_fix_space_around_keyword(t, tokens, node)
				fixes << fix_replace_range(range.start, range.end, text)
			}
		}
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			stmt:       c.es_tree_position(t, reported)
			message_id: 'prefer-url-href'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
