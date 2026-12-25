module rules

import estree
import time

// Port of the `unicorn/prefer-string-pad-start-end` rule of eslint-plugin-unicorn 81.0.2, with its fix
// and its suggestion.

const untxpd_messages = {
	'prefer-string-pad-start-end': 'Prefer `String#{{method}}()` over manual string padding.'
	'suggest-padding-method':      'Replace with `String#{{method}}()`.'
}

// UntxpdRepeat is `padding.repeat(width)`: the padding is a static string of one UTF-16 unit.
// `target_length` and `target` are those of a width `target_length - target.length`, -1 without it.
struct UntxpdRepeat {
	padding        int
	padding_string string
	width          int
	target_length  int = -1
	target         int = -1
}

// UntxpdFile is what the checks of a node need of its file.
struct UntxpdFile {
	root   C.vt_node
	t      &estree.EsTree
	tokens &SourceTokens
}

// untxpd_value_node ports getIdentifierValueNode: the function, class or initializer of a `const`
// that an identifier names, if nothing writes it later.
fn (mut c Checker) untxpd_value_node(f &UntxpdFile, node int) ?int {
	if f.t.typ(node) != .identifier {
		return none
	}
	v := c.unb_find_variable(f.root, f.t, node)
	def := c.unb_single_definition(f.root, v)?
	if unb_has_write_after_initialization(c.scope_tree(f.root), v) {
		return none
	}
	if def.kind in [.function_name, .class_name] {
		return c.es_index_of(f.t, def.node)
	}
	return c.unb_definition_initializer_of(f.t, def, 'const')
}

// untxpd_static_value ports getStaticValueResult.
fn (mut c Checker) untxpd_static_value(f &UntxpdFile, node int) ?StaticValue {
	t := f.t
	value_node := c.untxpd_value_node(f, node) or { node }
	mut visited := map[int]bool{}
	if c.unb_has_side_effectful_const_initializer(f.root, t, node, mut visited) {
		return none
	}
	if t.typ(value_node) == .sequence_expression {
		for expression in t.list(value_node, .expressions) or { []int{} } {
			mut visited_variables := map[int]bool{}
			if c.unb_has_potentially_mutable_member_access(f.root, t, expression, mut visited_variables) {
				return none
			}
		}
		if value := c.unb_static_value_if_no_side_effects(f.root, t, value_node) {
			return value
		}
		return unb_found(c.un_static_value(t, value_node))
	}
	if unb_is_branch_expression(t, value_node) {
		return c.unb_static_value_for_control_flow(f.root, t, value_node)
	}
	return c.unb_static_value_if_no_side_effects(f.root, t, value_node)
}

// untxpd_is_static_non_string ports isStaticNonString.
fn (mut c Checker) untxpd_is_static_non_string(f &UntxpdFile, node int) bool {
	t := f.t
	value_node := c.untxpd_value_node(f, node) or { node }
	if t.typ(value_node) == .sequence_expression {
		mut visited := map[int]bool{}
		if c.unb_has_potentially_mutable_member_access(f.root, t, value_node, mut visited) {
			expressions := t.list(value_node, .expressions) or { return true }
			last_value := c.unb_static_value_if_no_side_effects(f.root, t, expressions.last()) or {
				return true
			}
			return last_value.value.kind != .string_
		}
	}
	value := c.untxpd_static_value(f, value_node) or {
		return unb_is_branch_expression(t, value_node)
	}
	return value.value.kind != .string_
}

// untxpd_is_clearly_not_string ports isClearlyNonStringTarget.
fn (mut c Checker) untxpd_is_clearly_not_string(f &UntxpdFile, node int, mut ctx UnbTypeContext) !bool {
	t := f.t
	value_node := c.untxpd_value_node(f, node) or { node }
	for item in [node, value_node] {
		if t.typ(item) in [.array_expression, .arrow_function_expression, .class_declaration,
			.class_expression, .function_declaration, .function_expression, .object_expression] {
			return true
		}
	}
	return c.untxpd_is_static_non_string(f, node) || c.unb_is_number(t, value_node, mut ctx)
		|| c.unb_is_boolean(t, value_node, mut ctx)! || c.unb_is_known_non_string(t, node, mut ctx)
}

// untxpd_is_safe_padding ports isSafePaddingNode: a string, or a template without expressions.
fn untxpd_is_safe_padding(t &estree.EsTree, node int) bool {
	return un_is_string_literal(t, node) || (t.typ(node) == .template_literal
		&& (t.list(node, .expressions) or { []int{} }).len == 0)
}

// untxpd_repeat ports getRepeatCall.
fn (mut c Checker) untxpd_repeat(f &UntxpdFile, node int) ?UntxpdRepeat {
	t := f.t
	if !un_is_method_call(t, node,
		methods:          ['repeat']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	padding := t.node(t.node(node, .callee)?, .object)?
	value := c.untxpd_static_value(f, padding)?
	if value.value.kind != .string_ || js_string_length(value.value) != 1 {
		return none
	}
	arguments := t.list(node, .arguments)?
	return UntxpdRepeat{
		padding:        padding
		padding_string: js_any_string_value(value.value)?
		width:          arguments[0]
	}
}

// untxpd_length_repeat ports getRepeatLengthCall: `padding.repeat(length - target.length)`.
fn (mut c Checker) untxpd_length_repeat(f &UntxpdFile, node int) ?UntxpdRepeat {
	t := f.t
	repeat := c.untxpd_repeat(f, node)?
	if t.typ(repeat.width) != .binary_expression || t.string_of(repeat.width, .operator)? != '-' {
		return none
	}
	length := t.node(repeat.width, .right)?
	if !un_is_member(t, length, properties: ['length'], computed: false) {
		return none
	}
	return UntxpdRepeat{
		...repeat
		target_length: t.node(repeat.width, .left)?
		target:        t.node(length, .object)?
	}
}

// untxpd_replacement ports getReplacement: `target.padStart(length, padding)`, without the padding
// that is the default, a space.
fn (c &Checker) untxpd_replacement(f &UntxpdFile, method string, target int, length int, repeat UntxpdRepeat) string {
	padding := if repeat.padding_string == ' ' {
		''
	} else {
		', ${c.un_parenthesized_text(f.t, f.tokens, repeat.padding)}'
	}
	return '${c.un_parenthesized_text(f.t, f.tokens, target)}.${method}(${c.un_parenthesized_text(f.t, f.tokens, length)}${padding})'
}

// untxpd_has_comments: a comment inside the node.
fn untxpd_has_comments(f &UntxpdFile, node int) bool {
	return f.tokens.comments_inside(f.t.nodes[node].start, f.t.nodes[node].end).len > 0
}

// untxpd_concatenation ports getPaddingMethodProblem: `'0'.repeat(5 - text.length) + text`, or the
// padding at the right.
fn (mut c Checker) untxpd_concatenation(f &UntxpdFile, node int, mut ctx UnbTypeContext) ![]Finding {
	t := f.t
	if (t.string_of(node, .operator) or { '' }) != '+' {
		return []
	}
	left := t.node(node, .left) or { return [] }
	right := t.node(node, .right) or { return [] }
	for method in ['padStart', 'padEnd'] {
		call, target := if method == 'padStart' { left, right } else { right, left }
		repeat := c.untxpd_length_repeat(f, call) or { continue }
		if !c.un_is_same_reference(t, target, repeat.target)
			|| c.untxpd_is_clearly_not_string(f, target, mut ctx)! {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-string-pad-start-end'
			data:       {
				'method': method
			}
		}
		if t.typ(target) == .identifier && unc_is_numeric_literal(t, repeat.target_length)
			&& untxpd_is_safe_padding(t, repeat.padding) && !untxpd_has_comments(f, node) {
			start := t.nodes[node].start
			// The text is that of the target in the width: `text`, not `(text)` or `text!` outside it.
			replacement := c.untxpd_replacement(f, method, repeat.target, repeat.target_length, repeat)
			semicolon := if c.unb_needs_semicolon(t, f.tokens, f.tokens.before(start, false),
				replacement)
			{
				';'
			} else {
				''
			}
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix_replace_range(start, t.nodes[node].end, semicolon + replacement)
			}
		}
		return [finding]
	}
	return []
}

// untxpd_slice ports getSlicePaddingSuggestion: `('0'.repeat(5) + text).slice(-5)` and
// `(text + '0'.repeat(5)).slice(0, 5)`.
fn (mut c Checker) untxpd_slice(f &UntxpdFile, node int, mut ctx UnbTypeContext) ![]Finding {
	t := f.t
	if !un_is_method_call(t, node,
		methods:           ['slice']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	) {
		return []
	}
	object := t.node(t.node(node, .callee) or { return [] }, .object) or { return [] }
	if t.typ(object) != .binary_expression || (t.string_of(object, .operator) or { '' }) != '+' {
		return []
	}
	left := t.node(object, .left) or { return [] }
	right := t.node(object, .right) or { return [] }
	arguments := t.list(node, .arguments) or { return [] }
	is_start := arguments.len == 1
	call, target := if is_start { left, right } else { right, left }
	repeat := c.untxpd_repeat(f, call) or { return [] }
	mut width := -1
	if is_start {
		// `-5`
		if t.typ(arguments[0]) == .unary_expression
			&& (t.string_of(arguments[0], .operator) or { '' }) == '-' {
			width = t.node(arguments[0], .argument) or { -1 }
		}
	} else if unb_is_number_literal_of(t, arguments[0], 0) {
		width = arguments[1]
	}
	if width < 0 || !unc_is_numeric_literal(t, repeat.width)
		|| !c.un_is_same_reference(t, repeat.width, width) || t.typ(target) != .identifier
		|| c.untxpd_is_clearly_not_string(f, target, mut ctx)! {
		return []
	}
	method := if is_start { 'padStart' } else { 'padEnd' }
	mut suggestions := []Suggestion{}
	if untxpd_is_safe_padding(t, repeat.padding) && !untxpd_has_comments(f, node) {
		suggestions << Suggestion{
			message_id: 'suggest-padding-method'
			data:       {
				'method': method
			}
			fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.untxpd_replacement(f,
				method, target, repeat.width, repeat))
		}
	}
	return [
		Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'prefer-string-pad-start-end'
			data:        {
				'method': method
			}
			suggestions: suggestions
		},
	]
}

fn (mut c Checker) lint_unicorn_prefer_string_pad_start_end(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	f := UntxpdFile{
		root:   root
		t:      t
		tokens: c.un_tokens(t)
	}
	mut ctx := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.binary_expression, .call_expression] {
			continue
		}
		stats.checked++
		if typ == .binary_expression {
			findings << c.untxpd_concatenation(&f, node, mut ctx)!
		} else {
			findings << c.untxpd_slice(&f, node, mut ctx)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
