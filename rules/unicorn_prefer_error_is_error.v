module rules

import estree
import time

// Port of the `unicorn/prefer-error-is-error` rule of eslint-plugin-unicorn 81.0.2.

const unpeie_messages = {
	'prefer-error-is-error': 'Prefer `Error.isError(…)`.'
}

fn (mut c Checker) lint_unicorn_prefer_error_is_error(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		stats.checked++
		operator := unclasses_text(t, node, .operator)
		right := unclasses_child(t, node, .right)
		argument := if operator == 'instanceof' && un_is_type(t, right, .identifier)
			&& unclasses_text(t, right, .name) == 'Error' {
			unclasses_child(t, node, .left)
		} else {
			c.unpeie_tag_comparison(root, t, node, operator)
		}
		if argument < 0 || !c.unc_is_global_name_available(root, t, 'Error', node) {
			continue
		}
		mut fixes := []Fix{}
		if !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [], false) {
			negation := if operator in ['!==', '!='] { '!' } else { '' }
			text := c.unb_call_argument_text(t, tokens, argument)
			fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${negation}Error.isError(${text})')
			fixes << c.unb_fix_space_around_keyword(t, tokens, node)
		}
		has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-error-is-error'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpeie_tag_comparison ports getErrorTagComparison: the value whose tag is compared with
// `[object Error]`, -1 for another comparison.
fn (mut c Checker) unpeie_tag_comparison(root C.vt_node, t &estree.EsTree, node int, operator string) int {
	if operator !in ['===', '!==', '==', '!='] {
		return -1
	}
	left := unclasses_child(t, node, .left)
	right := unclasses_child(t, node, .right)
	for side in [[right, left], [left, right]] {
		if un_static_string_value(t, side[0]) or { '' } == '[object Error]' {
			argument := c.unpeie_to_string_argument(root, t, side[1])
			if argument >= 0 {
				return argument
			}
		}
	}
	return -1
}

// unpeie_to_string_argument ports getToStringCallArgument: `Object.prototype.toString.call(value)` or
// `({}).toString.call(value)`.
fn (mut c Checker) unpeie_to_string_argument(root C.vt_node, t &estree.EsTree, node int) int {
	if !un_is_method_call(t, node,
		methods:          ['call']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return -1
	}
	method := unclasses_child(t, unclasses_child(t, node, .callee), .object)
	if !un_is_member(t, method, properties: ['toString'], optional: false) {
		return -1
	}
	object := unclasses_child(t, method, .object)
	is_empty_object := un_is_type(t, object, .object_expression)
		&& unclasses_list(t, object, .properties).len == 0
	if !is_empty_object {
		if !un_is_member(t, object, properties: ['prototype'], optional: false) {
			return -1
		}
		global := unclasses_child(t, object, .object)
		if !un_is_type(t, global, .identifier) || unclasses_text(t, global, .name) != 'Object'
			|| !c.unc_is_global_name_available(root, t, 'Object', global) {
			return -1
		}
	}
	return unclasses_list(t, node, .arguments)[0]
}
