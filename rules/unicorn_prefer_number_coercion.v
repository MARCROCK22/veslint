module rules

import estree
import time

// Port of the `unicorn/prefer-number-coercion` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const upnc_messages = {
	'parse-float':       'Prefer `Number()` over `{{method}}()`.'
	'parse-int':         'Prefer `Number()` with explicit integer conversion over `{{method}}()` with radix `10`.'
	'suggestion-number': 'Use `Number()` when the whole value should be numeric.'
	'suggestion-trunc':  'Replace `{{method}}()` with `Math.trunc(Number())`.'
}

fn (mut c Checker) lint_unicorn_prefer_number_coercion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	trace := un_trace_map(['parseFloat', 'Number.parseFloat', 'parseInt', 'Number.parseInt'], 'call')
	for traced in c.es_global_references(root, trace) {
		stats.checked++
		node := c.un_reference_node(t, traced.node) or { continue }
		callee := unternary_node(t, node, .callee)
		if callee < 0 || (t.typ(callee) == .member_expression && unternary_flag(t, callee, .computed)) {
			continue
		}
		method := traced.path.join('.')
		if traced.path[traced.path.len - 1] == 'parseFloat' {
			if unternary_arguments(t, node).len > 0 {
				findings << c.upnc_parse_float_problem(t, tokens, node, method)!
			}
		} else if c.upnc_is_decimal_parse_int(root, t, node) {
			findings << c.upnc_parse_int_problem(t, tokens, node, method)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

fn upnc_is_optional_call(t &estree.EsTree, node int) bool {
	callee := unternary_node(t, node, .callee)
	return unternary_flag(t, node, .optional)
		|| (un_is_type(t, callee, .member_expression) && unternary_flag(t, callee, .optional))
}

// upnc_parse_float_problem ports getParseFloatProblem.
fn (c &Checker) upnc_parse_float_problem(t &estree.EsTree, tokens &SourceTokens, node int, method string) !Finding {
	callee := unternary_node(t, node, .callee)
	start, end := t.nodes[callee].start, t.nodes[callee].end
	data := {
		'method': method
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, callee)
		message_id: 'parse-float'
		data:       data
	}
	if upnc_is_optional_call(t, node)
		|| unternary_arguments(t, node).all(t.typ(it) == .spread_element)
		|| tokens.comments_inside(start, end).len > 0 {
		return finding
	}
	mut fixes := [fix_replace_range(start, end, 'Number')]
	fixes << c.unb_fix_space_around_keyword(t, tokens, callee)
	_, suggestion := c.suggestion('suggestion-number', data, fixes)!
	return Finding{
		...finding
		suggestions: [suggestion]
	}
}

// upnc_is_decimal_parse_int: the radix of the call is the number 10.
fn (mut c Checker) upnc_is_decimal_parse_int(root C.vt_node, t &estree.EsTree, node int) bool {
	arguments := unternary_arguments(t, node)
	if arguments.len < 2 || t.typ(arguments[0]) == .spread_element
		|| t.typ(arguments[1]) == .spread_element {
		return false
	}
	// getStaticNumberValue
	mut radix := arguments[1]
	if t.typ(radix) == .assignment_expression && unternary_operator(t, radix) == '=' {
		radix = unternary_node(t, radix, .right)
	}
	value := c.unb_static_value_for_control_flow(root, t, radix) or { return false }
	return value.value.kind == .number_ && value.value.number == 10
}

// upnc_parse_int_problem ports getParseIntProblem, for a call upnc_is_decimal_parse_int is true of.
fn (c &Checker) upnc_parse_int_problem(t &estree.EsTree, tokens &SourceTokens, node int, method string) !Finding {
	arguments := unternary_arguments(t, node)
	data := {
		'method': method
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, unternary_node(t, node, .callee))
		message_id: 'parse-int'
		data:       data
	}
	if arguments.len != 2 || unb_has_side_effect(t, arguments[1], false)
		|| upnc_is_optional_call(t, node)
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, tokens, arguments[0]),
		], false) {
		return finding
	}
	mut fixes := [
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'Math.trunc(Number(${c.unb_call_argument_text(t, tokens, arguments[0])}))'),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	_, suggestion := c.suggestion('suggestion-trunc', data, fixes)!
	return Finding{
		...finding
		suggestions: [suggestion]
	}
}
