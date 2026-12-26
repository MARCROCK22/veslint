module rules

import estree
import time

// Port of the `unicorn/prefer-string-starts-ends-with` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes and suggestions.

const upssew_messages = {
	'prefer-starts-with':                              'Prefer `String#startsWith()` over a regex with `^`.'
	'prefer-ends-with':                                'Prefer `String#endsWith()` over a regex with `$`.'
	'prefer-starts-with-indexOf':                      'Prefer `String#startsWith()` over `String#indexOf() === 0`.'
	'prefer-starts-with-slice':                        'Prefer `String#startsWith()` over comparing a string slice.'
	'prefer-ends-with-slice':                          'Prefer `String#endsWith()` over comparing a string slice.'
	'prefer-string-starts-ends-with/slice-suggestion': 'Replace with `String#{{method}}()`.'
	'useStringCasting':                                'Convert to string `String(…).{{method}}()`.'
	'useOptionalChaining':                             'Use optional chaining `…?.{{method}}()`.'
	'useNullishCoalescing':                            "Use nullish coalescing `(… ?? '').{{method}}()`."
}

// upssew_number ports getNumericLiteralValue: a number, or `-` and a number.
fn upssew_number(t &estree.EsTree, node int) ?f64 {
	is_negative := un_is_type(t, node, .unary_expression)
		&& (t.string_of(node, .operator) or { '' }) == '-'
	literal := if is_negative { t.node(node, .argument)? } else { node }
	if !un_is_type(t, literal, .literal) {
		return none
	}
	value := t.get(literal, .value)
	if value is f64 {
		return if is_negative { -value } else { value }
	}
	return none
}

// upssew_is_length_of ports isMatchingLengthProperty: the length of the searched string.
fn (mut c Checker) upssew_is_length_of(t &estree.EsTree, node int, search int) bool {
	return un_is_member(t, node, properties: ['length'])
		&& c.unb_is_same_reference(t, t.node(node, .object) or { return false }, search)
}

// upssew_slice_method ports getSliceComparison: 'startsWith' or 'endsWith'.
fn (mut c Checker) upssew_slice_method(mut ctx UnCtx, call int, search int) ?string {
	t := ctx.t
	arguments := t.list(call, .arguments)?
	mut length := f64(-1)
	if value := c.un_static_value_if_no_side_effects(mut ctx, search) {
		if value.value.kind == .string_ {
			length = f64(js_string_length(value.value))
		}
	}
	if arguments.len == 2 {
		is_prefix := unb_is_number_literal_of(t, arguments[0], 0)
			&& ((length >= 0 && upssew_number(t, arguments[1]) or { -1 } == length)
				|| c.upssew_is_length_of(t, arguments[1], search))
		return if is_prefix { 'startsWith' } else { none }
	}
	if length <= 0 {
		return none
	}
	is_negative := un_is_type(t, arguments[0], .unary_expression)
		&& t.string_of(arguments[0], .operator)? == '-'
	is_suffix := upssew_number(t, arguments[0]) or { 0 } == -length
		|| (is_negative && c.upssew_is_length_of(t, t.node(arguments[0], .argument)?, search))
	return if is_suffix { 'endsWith' } else { none }
}

// upssew_regexp ports getRegexProblem: the method, and the text the regular expression looks for.
fn upssew_regexp(info estree.RegexInfo) ?(string, string) {
	pattern := info.pattern
	if info.flags.contains('i') || info.flags.contains('m') {
		return none
	}
	if pattern.starts_with('^') && !pattern[1..].contains_any('^$+[{(\\.?*|') {
		return 'startsWith', pattern[1..]
	}
	// A new sticky regular expression only matches at the start.
	if !pattern.ends_with('$') || info.flags.contains('y') {
		return none
	}
	text := pattern[..pattern.len - 1]
	if text.contains_any('^$+[{(\\.?*|') {
		return none
	}
	return 'endsWith', text
}

// upssew_test_fixes ports the fixer of the `test` calls, for a type of fix ('' for the default).
fn (c &Checker) upssew_test_fixes(t &estree.EsTree, tokens &SourceTokens, node int, fix_type string, method string, text string) ?[]Fix {
	callee := t.node(node, .callee)?
	property := t.node(callee, .property)?
	regexp := t.node(callee, .object)?
	target := un_argument_at(t, node, 0)
	mut target_text := c.un_parenthesized_text(t, tokens, target)
	is_regexp_parenthesized := c.un_is_parenthesized(t, tokens, regexp)
	is_target_parenthesized := c.un_is_parenthesized(t, tokens, target)
	mut fixes := []Fix{}
	if fix_type == 'useNullishCoalescing' {
		if !is_target_parenthesized && un_logical_child_needs_parens(t, target, '??') {
			target_text = '(${target_text})'
		}
		target_text += " ?? ''"
		if !is_regexp_parenthesized {
			target_text = '(${target_text})'
		}
	} else if fix_type == 'useStringCasting' {
		target_text = 'String(${target_text})'
	} else {
		if fix_type == 'useOptionalChaining' {
			dot := tokens.before(t.nodes[property].start, false)?
			fixes << fix_replace_range(dot.start, dot.end, '?.')
		}
		if !is_regexp_parenthesized && !is_target_parenthesized
			&& c.unb_member_object_needs_parens(t, tokens, target, regexp) {
			target_text = '(${target_text})'
		}
	}
	fixes << unarrays2_replace(t, regexp, target_text)
	fixes << c.unb_fix_space_around_keyword(t, tokens, regexp)
	fixes << unarrays2_replace(t, property, method)
	fixes << c.unc_replace_argument(t, tokens, target, unb_escape_string(text, "'"))
	return fixes
}

// upssew_test_problem is the listener of CallExpression: `/^foo/.test(text)`.
fn (mut c Checker) upssew_test_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	if !un_is_method_call(t, node,
		methods:          ['test']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	regexp := t.node(t.node(node, .callee)?, .object)?
	if !un_is_regex_literal(t, regexp) {
		return none
	}
	method, text := upssew_regexp(t.get(regexp, .regex) as estree.RegexInfo)?
	target := un_argument_at(t, node, 0)
	if c.un_is_known_non_string(mut ctx, target) {
		return none
	}
	// The type can disagree with the value.
	is_string := if value := c.un_static_value_if_no_side_effects(mut ctx, target) {
		value.value.kind == .string_
	} else {
		c.un_is_string(mut ctx, target)
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: if method == 'startsWith' { 'prefer-starts-with' } else { 'prefer-ends-with' }
	}
	if is_string {
		// test() makes a string of the `undefined` of an optional chain.
		if unb_has_optional_chain_element(t, target) {
			return finding
		}
		return c.unarrays2_with_fixes(finding, c.upssew_test_fixes(t, tokens, node, '', method,
			text)?)
	}
	parent := t.nodes[node].parent
	is_template_tag := un_is_type(t, parent, .tagged_template_expression)
		&& t.node(parent, .tag)? == node && !c.un_is_parenthesized(t, tokens, node)
	mut suggestions := []Suggestion{}
	for fix_type in ['useStringCasting', 'useOptionalChaining', 'useNullishCoalescing'] {
		if is_template_tag && fix_type == 'useOptionalChaining' {
			continue
		}
		fixes := c.upssew_test_fixes(t, tokens, node, fix_type, method, text) or { continue }
		has_fix, fix := c.merge_fixes(fixes) or { continue }
		if has_fix {
			suggestions << Suggestion{
				message_id: fix_type
				data:       {
					'method': method
				}
				fix:        fix
			}
		}
	}
	return Finding{
		...finding
		suggestions: suggestions
	}
}

// upssew_comparison_fixes are the fixes of a comparison: `text.startsWith(search)`; none when they
// would lose a comment.
fn (c &Checker) upssew_comparison_fixes(t &estree.EsTree, tokens &SourceTokens, node int, target int, search int, method string) []Fix {
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, tokens, target),
		c.unb_parenthesized_range(t, tokens, search),
	], false) {
		return []
	}
	is_negated := (t.string_of(node, .operator) or { '' }) in ['!==', '!=']
	target_text := c.unb_member_object_text(t, tokens, target, if is_negated {
		target
	} else {
		node
	})
	search_text := c.un_parenthesized_text(t, tokens, search)
	bang := if is_negated { '!' } else { '' }
	mut replacement := '${bang}${target_text}.${method}(${search_text})'
	if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), replacement) {
		replacement = ';${replacement}'
	}
	mut fixes := [unarrays2_replace(t, node, replacement)]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	return fixes
}

fn upssew_is_index_of(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:          ['indexOf']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

fn upssew_is_slice(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:           ['slice']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	)
}

// upssew_index_problem is the first listener of BinaryExpression: `text.indexOf(search) === 0`.
fn (mut c Checker) upssew_index_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	call := if upssew_is_index_of(t, left) && unb_is_number_literal_of(t, right, 0) {
		left
	} else if upssew_is_index_of(t, right) && unb_is_number_literal_of(t, left, 0) {
		right
	} else {
		return none
	}
	target := t.node(t.node(call, .callee)?, .object)?
	if !c.un_is_string(mut ctx, target) {
		return none
	}
	search := un_argument_at(t, call, 0)
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-starts-with-indexOf'
	}
	if !c.un_is_string(mut ctx, search) {
		return finding
	}
	return c.unarrays2_with_fixes(finding, c.upssew_comparison_fixes(t, ctx.tokens, node, target,
		search, 'startsWith'))
}

// upssew_slice_problem is the second listener of BinaryExpression: `text.slice(0, 3) === 'foo'`.
fn (mut c Checker) upssew_slice_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	is_left := upssew_is_slice(t, left)
	if !is_left && !upssew_is_slice(t, right) {
		return none
	}
	call, search := if is_left { left, right } else { right, left }
	target := t.node(t.node(call, .callee)?, .object)?
	if !c.un_is_string(mut ctx, target) || !c.un_is_string(mut ctx, search) {
		return none
	}
	method := c.upssew_slice_method(mut ctx, call, search)?
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: if method == 'startsWith' {
			'prefer-starts-with-slice'
		} else {
			'prefer-ends-with-slice'
		}
	}
	fixes := c.upssew_comparison_fixes(t, ctx.tokens, node, target, search, method)
	// The fix evaluates the string before what it is compared with.
	if !is_left && unb_has_possible_side_effect(t, target) {
		return c.unarrays2_with_suggestion(finding, 'prefer-string-starts-ends-with/slice-suggestion', {
			'method': method
		}, fixes)
	}
	return c.unarrays2_with_fixes(finding, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_string_starts_ends_with(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.call_expression {
				stats.checked++
				if finding := c.upssew_test_problem(mut ctx, node) {
					findings << finding
				}
			}
			.binary_expression {
				if (t.string_of(node, .operator) or { '' }) !in ['===', '!==', '==', '!='] {
					continue
				}
				stats.checked++
				if finding := c.upssew_index_problem(mut ctx, node) {
					findings << finding
				}
				if finding := c.upssew_slice_problem(mut ctx, node) {
					findings << finding
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
