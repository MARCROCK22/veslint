module rules

import estree
import time
import x.json2

// Port of the `unicorn/iteration-fallback-style` rule of eslint-plugin-unicorn 81.0.2, with its option
// (`guard` or `fallback`) and its fixes.

const uifs_messages = {
	'preferGuard':    'Prefer an `if` guard over the empty {{type}} fallback.'
	'preferFallback': 'Prefer an empty {{type}} fallback over the `if` guard.'
}

fn uifs_options(options []json2.Any) !string {
	if options.len == 0 {
		return 'guard'
	}
	value := options[0]
	if value is string && value in ['guard', 'fallback'] {
		return value
	}
	return error('the option of `${unicorn_iteration_fallback_style}` must be one of: guard, fallback')
}

struct UifsFallback {
	logical  int // the LogicalExpression
	fallback int
}

struct UifsGuard {
	loop        int
	source      int
	source_node int
	operator    string
}

// uifs_object_method_argument is the argument of `Object.keys(…)`, `Object.values(…)` or
// `Object.entries(…)` on the right of a `for…of`, -1 for none.
fn uifs_object_method_argument(t &estree.EsTree, loop int) int {
	if t.typ(loop) == .for_in_statement {
		return -1
	}
	right := un_unwrap_ts_expression(t, t.node(loop, .right) or { return -1 })
	return if un_is_method_call(t, right,
		objects:          ['Object']
		methods:          ['keys', 'values', 'entries']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	) {
		upsp_arguments(t, right)[0]
	} else {
		-1
	}
}

// uifs_loop_source_node ports getLoopSourceNode.
fn uifs_loop_source_node(t &estree.EsTree, loop int) int {
	argument := uifs_object_method_argument(t, loop)
	return if argument >= 0 { argument } else { t.node(loop, .right) or { -1 } }
}

fn uifs_is_object_iteration(t &estree.EsTree, loop int) bool {
	return t.typ(loop) == .for_in_statement || uifs_object_method_argument(t, loop) >= 0
}

// uifs_loop_fallback ports getLoopFallbackInfo: `source ?? []` or `source ?? {}` (or `||`).
fn uifs_loop_fallback(t &estree.EsTree, loop int) ?UifsFallback {
	logical := un_unwrap_ts_expression(t, uifs_loop_source_node(t, loop))
	if t.typ(logical) != .logical_expression
		|| (t.string_of(logical, .operator) or { '' }) !in ['??', '||'] {
		return none
	}
	fallback := un_unwrap_ts_expression(t, t.node(logical, .right)?)
	is_fallback := if uifs_is_object_iteration(t, loop) {
		un_is_empty_object(t, fallback)
	} else {
		un_is_empty_array(t, fallback)
	}
	return if is_fallback {
		UifsFallback{
			logical:  logical
			fallback: fallback
		}
	} else {
		none
	}
}

// uifs_guard ports getGuardInfo: `if (source) for (… of source) …`.
fn (mut c Checker) uifs_guard(t &estree.EsTree, node int) ?UifsGuard {
	if t.node(node, .alternate) != none {
		return none
	}
	loop := un_single_statement(t, t.node(node, .consequent)?)
	if loop < 0 || t.typ(loop) !in [.for_in_statement, .for_of_statement] {
		return none
	}
	mut test := un_unwrap_ts_expression(t, t.node(node, .test)?)
	mut operator := '||'
	if !unarrays2_is_reference(t, test) {
		if t.typ(test) != .binary_expression || (t.string_of(test, .operator) or { '' }) != '!=' {
			return none
		}
		left := t.node(test, .left)?
		right := t.node(test, .right)?
		is_left_null := c.unb_is_null_literal(t, left)
		source := if is_left_null { right } else { left }
		other := if is_left_null { left } else { right }
		if !c.unb_is_null_literal(t, other) || !unarrays2_is_reference(t, source) {
			return none
		}
		test = source
		operator = '??'
	}
	source_node := uifs_loop_source_node(t, loop)
	source := un_unwrap_ts_expression(t, source_node)
	if unuu_contains_optional_chain(t, test) || unuu_contains_optional_chain(t, source)
		|| !unarrays2_is_reference(t, source) || !c.un_is_same_reference(t, test, source) {
		return none
	}
	return UifsGuard{
		loop:        loop
		source:      source
		source_node: source_node
		operator:    operator
	}
}

fn uifs_parent_type(t &estree.EsTree, node int) estree.NodeType {
	parent := t.nodes[node].parent
	return if parent >= 0 { t.typ(parent) } else { estree.NodeType.program }
}

// uifs_can_fix_for_of ports canFixForOf.
fn uifs_can_fix_for_of(t &estree.EsTree, tokens &SourceTokens, node int, info UifsFallback) bool {
	source := t.node(info.logical, .left) or { return false }
	return !(t.flag(node, .await_) or { false })
		&& tokens.comments_inside(t.nodes[info.logical].start, t.nodes[info.logical].end).len == 0
		&& !un_has_multiline_token(t, tokens, node)
		&& !un_is_ts_expression_wrapper(t, t.node(info.logical, .right) or { return false })
		&& unarrays2_is_reference(t, source) && !un_has_side_effect(t, source)
		&& uifs_parent_type(t, node) !in [.labeled_statement, .if_statement]
}

// uifs_can_fix_fallback ports canFixFallback.
fn (c &Checker) uifs_can_fix_fallback(t &estree.EsTree, tokens &SourceTokens, node int, info UifsGuard) bool {
	start := t.nodes[node].start
	is_first := c.un_indent_string(t, node).len == start - un_line_start(c.src, start)
	return !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		unb_node_range(t, info.loop),
	], false)
		&& !un_has_multiline_token(t, tokens, node) && unarrays2_is_reference(t, info.source)
		&& info.source == info.source_node && !un_has_side_effect(t, info.source)
		&& !(t.flag(info.loop, .await_) or { false })
		&& uifs_parent_type(t, node) != .labeled_statement && is_first
}

fn (c &Checker) uifs_for_of_fix(t &estree.EsTree, tokens &SourceTokens, node int, info UifsFallback) ?Fix {
	source := c.un_text(t, t.node(info.logical, .left)?)
	without_fallback := c.src[t.nodes[node].start..t.nodes[info.logical].start] + source +
		c.src[t.nodes[info.logical].end..t.nodes[node].end]
	indent := c.un_indent_string(t, node)
	body_indent := indent + c.un_indent_unit(t, tokens)
	condition := if (t.string_of(info.logical, .operator) or { '' }) == '??' {
		'(${source}) != null'
	} else {
		source
	}
	linebreak := c.unb_linebreak()
	return unarrays2_replace(t, node, 'if (${condition}) {${linebreak}${body_indent}${un_reindent_text(without_fallback, indent, body_indent)}${linebreak}${indent}}')
}

fn (c &Checker) uifs_fallback_fix(t &estree.EsTree, tokens &SourceTokens, node int, info UifsGuard) Fix {
	fallback := if uifs_is_object_iteration(t, info.loop) { '{}' } else { '[]' }
	source := info.source_node
	mut with_fallback := c.src[t.nodes[info.loop].start..t.nodes[source].end] +
		' ${info.operator} ${fallback}' + c.src[t.nodes[source].end..t.nodes[info.loop].end]
	if c.unb_needs_semicolon(t, tokens, un_last_token(t, tokens, info.loop), none) {
		with_fallback += ';'
	}
	return unarrays2_replace(t, node, un_reindent_text(with_fallback, c.un_indent_string(t, info.loop),
		c.un_indent_string(t, node)))
}

fn (mut c Checker) lint_unicorn_iteration_fallback_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	style := uifs_options(c.rule_options(unicorn_iteration_fallback_style))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if style == 'fallback' {
			if typ != .if_statement {
				continue
			}
			stats.checked++
			info := c.uifs_guard(t, node) or { continue }
			mut fixes := []Fix{}
			if t.typ(info.loop) == .for_of_statement
				&& c.uifs_can_fix_fallback(t, tokens, node, info) {
				fixes << c.uifs_fallback_fix(t, tokens, node, info)
			}
			findings << c.unarrays2_with_fixes(Finding{
				stmt:       c.es_tree_position(t, t.node(node, .test) or { continue })
				message_id: 'preferFallback'
				data:       {
					'type': if uifs_is_object_iteration(t, info.loop) { 'object' } else { 'array' }
				}
			}, fixes)
			continue
		}
		if typ !in [.for_in_statement, .for_of_statement] {
			continue
		}
		stats.checked++
		info := uifs_loop_fallback(t, node) or { continue }
		mut fixes := []Fix{}
		if typ == .for_of_statement && uifs_can_fix_for_of(t, tokens, node, info) {
			if fix := c.uifs_for_of_fix(t, tokens, node, info) {
				fixes << fix
			}
		}
		findings << c.unarrays2_with_fixes(Finding{
			stmt:       c.es_tree_position(t, info.fallback)
			message_id: 'preferGuard'
			data:       {
				'type': if t.typ(info.fallback) == .array_expression { 'array' } else { 'object' }
			}
		}, fixes)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
