module rules

import estree
import time

// Port of the `unicorn/prefer-type-literal-last` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const uptll_messages = {
	'prefer-type-literal-last': 'Move type literals to the end of this union.'
}

// uptll_is_nullish ports isNullishType: `null` and `undefined` stay at the very end.
fn uptll_is_nullish(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.ts_undefined_keyword, .ts_null_keyword]
}

// uptll_first_literal ports getFirstTypeLiteralBeforeOtherType: -1 for none.
fn uptll_first_literal(t &estree.EsTree, types []int) int {
	mut literal := -1
	for node in types {
		if t.typ(node) == .ts_type_literal {
			if literal < 0 {
				literal = node
			}
			continue
		}
		if literal >= 0 && !uptll_is_nullish(t, node)
			&& t.typ(node) !in [.ts_union_type, .ts_intersection_type] {
			return literal
		}
	}
	return -1
}

fn (mut c Checker) lint_unicorn_prefer_type_literal_last(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .ts_union_type {
			continue
		}
		stats.checked++
		types := t.list(node, .types) or { continue }
		literal := uptll_first_literal(t, types)
		if literal < 0 {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, literal)
			message_id: 'prefer-type-literal-last'
		}
		// A comment that is not in a type would tell about another one (hasUnsafeComment).
		start, end := t.nodes[node].start, t.nodes[node].end
		region_start := if before := tokens.before(start, false) { before.end } else { 0 }
		region_end := if after := tokens.after(end, false) { after.start } else { c.src.len }
		if c.unb_would_remove_comments(tokens, UnbRange{region_start, region_end}, types.map(c.unb_parenthesized_range(t,
			tokens, it)), false) {
			findings << finding
			continue
		}
		mut ordered := types.filter(t.typ(it) != .ts_type_literal && !uptll_is_nullish(t, it))
		ordered << types.filter(t.typ(it) == .ts_type_literal)
		ordered << types.filter(uptll_is_nullish(t, it))
		findings << Finding{
			...finding
			has_fix: true
			fix:     fix_replace_range(start, end, ordered.map(c.un_parenthesized_text(t, tokens, it)).join(' | '))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
