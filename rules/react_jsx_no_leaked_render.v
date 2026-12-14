module rules

import estree
import time

// Port of the `react/jsx-no-leaked-render` rule of eslint-plugin-react 7.37.5: the left side of an `&&`
// that is rendered when it is falsy.

const rjlr_messages = {
	'noPotentialLeakedRender': 'Potential leaked value that might cause unintentionally rendered values or rendering crashes'
}

// rjlr_is_coerced is getIsCoerceValidNestedLogicalExpression.
fn rjlr_is_coerced(t &estree.EsTree, node int) bool {
	if t.typ(node) == .logical_expression {
		return rjlr_is_coerced(t, rh_child(t, node, .left))
			&& rjlr_is_coerced(t, rh_child(t, node, .right))
	}
	return t.typ(node) in [.unary_expression, .binary_expression, .call_expression]
}

// rjlr_operands is extractExpressionBetweenLogicalAnds.
fn rjlr_operands(t &estree.EsTree, node int) []int {
	if t.typ(node) != .logical_expression || t.string_of(node, .operator) or { '' } != '&&' {
		return [node]
	}
	mut out := rjlr_operands(t, rh_child(t, node, .left))
	out << rjlr_operands(t, rh_child(t, node, .right))
	return out
}

fn rjlr_is_false(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .literal) && !(t.flag(node, .value) or { true })
}

// rjlr_name_or_raw is `node.raw || node.name` in a text.
fn rjlr_name_or_raw(t &estree.EsTree, node int) string {
	return t.string_of(node, .raw) or { rea_name_or_undefined(t, node) }
}

// rjlr_fix is ruleFixer: '' for a problem without a fix, and an error where it throws.
fn (f &ReaFile) rjlr_fix(coerce bool, node int, left int, right int) !string {
	t := f.t
	right_text := f.text(right)
	if !coerce {
		mut trimmed := left
		for t.typ(trimmed) == .unary_expression
			&& rh_is(t, rh_child(t, trimmed, .argument), .unary_expression) {
			trimmed = rh_child(t, rh_child(t, trimmed, .argument), .argument)
		}
		text := f.text(trimmed)
		return if f.is_parenthesized(left) {
			'(${text}) ? ${right_text} : null'
		} else {
			'${text} ? ${right_text} : null'
		}
	}
	mut parts := []string{}
	for operand in rjlr_operands(t, left) {
		mut text := f.text(operand)
		if f.is_parenthesized(operand) {
			text = '(${text})'
		}
		parent := t.nodes[operand].parent
		negated := rh_is(t, parent, .conditional_expression)
			&& rjlr_is_false(t, rh_child(t, parent, .consequent))
		parts << if rjlr_is_coerced(t, operand) {
			text
		} else if negated {
			'!${text}'
		} else {
			'!!${text}'
		}
	}
	new_text := parts.join(' && ')
	parent := t.nodes[right].parent
	if rh_is(t, parent, .conditional_expression) {
		consequent := rh_child(t, parent, .consequent)
		if rjlr_is_false(t, consequent) {
			alternate := rjlr_name_or_raw(t, rh_child(t, parent, .alternate))
			if rh_is(t, rh_child(t, parent, .test), .logical_expression) {
				return '${new_text} ? ${rjlr_name_or_raw(t, consequent)} : ${alternate}'
			}
			return '${new_text} && ${alternate}'
		}
	}
	match t.typ(right) {
		.conditional_expression, .logical_expression {
			return '${new_text} && (${right_text})'
		}
		.jsx_element {
			if right_text.contains('\n') {
				indent := rea_leading_space(right_text.all_after_last('\n')).runes().len
				if indent < 2 {
					return error('Invalid count value: ${indent - 2}')
				}
				return '${new_text} && (\n${rea_spaces(indent)}${right_text}\n${rea_spaces(indent - 2)})'
			}
		}
		.literal {
			return ''
		}
		else {}
	}

	return '${new_text} && ${right_text}'
}

fn (mut c Checker) lint_react_jsx_no_leaked_render(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_jsx_no_leaked_render, c.rule_options(react_jsx_no_leaked_render))
	strategies := if 'validStrategies' in options.values {
		options.string_list('validStrategies')!
	} else {
		['ternary', 'coerce']
	}
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.logical_expression, .conditional_expression]
			|| !rh_is(t, t.nodes[node].parent, .jsx_expression_container) {
			continue
		}
		mut left := -1
		mut right := -1
		if t.typ(node) == .logical_expression {
			if t.string_of(node, .operator) or { '' } != '&&' {
				continue
			}
			stats.checked++
			left = rh_child(t, node, .left)
			right = rh_child(t, node, .right)
			if 'coerce' in strategies {
				if rjlr_is_coerced(t, left) {
					continue
				}
				init := rh_child(t, f.first_definition(node, rh_name(t, left)), .init)
				if _ := t.flag(init, .value) {
					continue
				}
			}
			if f.version_at_least(18, 0, 0) && rh_is(t, left, .literal)
				&& rea_string_value(t, left) or { 'text' } == '' {
				continue
			}
		} else {
			stats.checked++
			alternate := rh_child(t, node, .alternate)
			if 'ternary' in strategies || t.typ(alternate) == .jsx_element
				|| (t.typ(alternate) == .literal && !rea_is_null_literal(t, alternate)
					&& !rjlr_is_false(t, alternate)) {
				continue
			}
			left = rh_child(t, node, .test)
			right = rh_child(t, node, .consequent)
		}
		if strategies.len == 0 {
			// ESLint throws: there is no strategy for the fix.
			return []
		}
		fix := f.rjlr_fix(strategies[0] == 'coerce', node, left, right) or { return [] }
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noPotentialLeakedRender'
		}
		if fix != '' {
			findings << Finding{
				...finding
				has_fix: true
				fix:     Fix{
					start: t.nodes[node].start
					end:   t.nodes[node].end
					text:  fix
				}
			}
		} else {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
