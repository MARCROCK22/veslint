module rules

import estree
import time

// Port of the `unicorn/no-invalid-character-comparison` rule of eslint-plugin-unicorn 81.0.2.

const untxic_messages = {
	'no-invalid-character-comparison': 'A single character can never equal the multi-character string `{{string}}`, so this comparison is always {{result}}.'
}

// untxic_is_string_index ports isStaticStringIndex: a number, or a string that is the canonical text
// of a safe integer (`'0'`, `'12'`).
fn untxic_is_string_index(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if unc_is_numeric_literal(t, node) {
		return true
	}
	text := un_static_string_value(t, node) or { return false }
	if text == '' || text.len > 16 || (text.len > 1 && text[0] == `0`) {
		return false
	}
	for digit in text {
		if !digit.is_digit() {
			return false
		}
	}
	return text.u64() <= u64(9007199254740991)
}

// untxic_is_character ports isSingleCharacterAccess: `text.charAt(i)`, `text.at(i)` or `text[0]` of a
// value that is surely a string.
fn (mut c Checker) untxic_is_character(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if un_is_method_call(t, node,
		methods:           ['charAt', 'at']
		maximum_arguments: 1
		optional_call:     false
		optional_member:   false
	) {
		callee := t.node(node, .callee) or { return false }
		return c.unb_is_string(t, t.node(callee, .object) or { return false }, mut ctx)
	}
	return un_is_member(t, node, computed: true, optional: false)
		&& untxic_is_string_index(t, t.node(node, .property) or { return false })
		&& c.unb_is_string(t, t.node(node, .object) or { return false }, mut ctx)
}

fn (mut c Checker) lint_unicorn_no_invalid_character_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		stats.checked++
		operator := t.string_of(node, .operator) or { continue }
		if operator !in ['==', '===', '!=', '!=='] {
			continue
		}
		left := un_unwrap_ts_expression(t, t.node(node, .left) or { continue })
		right := un_unwrap_ts_expression(t, t.node(node, .right) or { continue })
		for sides in [[left, right], [right, left]] {
			text := un_static_string_value(t, sides[1]) or { continue }
			if utf16_units(text).len < 2 || !c.untxic_is_character(t, sides[0], mut ctx) {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'no-invalid-character-comparison'
				data:       {
					'string': text
					'result': if operator.starts_with('!') { 'true' } else { 'false' }
				}
			}
			break
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
