module rules

import estree
import time

// Port of the `unicorn/prefer-math-constants` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const upmc_messages = {
	'prefer-math-constants/error':      'Prefer `{{constant}}` over the approximate value `{{value}}`.'
	'prefer-math-constants/suggestion': 'Replace `{{value}}` with `{{constant}}`.'
}

// UpmcConstant is a constant of `Math`: String(value), and how many decimals a literal needs to be an
// approximation of it.
struct UpmcConstant {
	name     string
	exact    string
	decimals int
}

const upmc_constants = [
	UpmcConstant{'PI', '3.141592653589793', 2},
	UpmcConstant{'E', '2.718281828459045', 3},
	UpmcConstant{'LN2', '0.6931471805599453', 4},
	UpmcConstant{'LN10', '2.302585092994046', 4},
	UpmcConstant{'LOG2E', '1.4426950408889634', 4},
	UpmcConstant{'LOG10E', '0.4342944819032518', 4},
	UpmcConstant{'SQRT2', '1.4142135623730951', 4},
	UpmcConstant{'SQRT1_2', '0.7071067811865476', 4},
]

fn (mut c Checker) lint_unicorn_prefer_math_constants(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !unc_is_numeric_literal(t, node) {
			continue
		}
		stats.checked++
		raw := un_raw(t, node)
		constant := upmc_constant(raw)
		if constant == '' || upmc_is_not_replaceable(t, node)
			|| upmc_requires_typescript_constant(t, node) {
			continue
		}
		data := {
			'constant': constant
			'value':    raw
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, constant)
		_, suggestion := c.suggestion('prefer-math-constants/suggestion', data, fixes)!
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'prefer-math-constants/error'
			data:        data
			suggestions: [suggestion]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upmc_constant is the constant (`Math.PI`) a literal approximates, '' for none.
fn upmc_constant(raw string) string {
	text := raw.replace('_', '')
	// `/^\d*\.\d+$/`
	dot := text.index('.') or { return '' }
	fraction := text[dot + 1..]
	if fraction == '' || !text[..dot].bytes().all(it.is_digit())
		|| !fraction.bytes().all(it.is_digit()) {
		return ''
	}
	value := '${if dot == 0 { '0' } else { text[..dot] }}.${fraction}'
	for constant in upmc_constants {
		if fraction.len < constant.decimals {
			continue
		}
		// It is the constant cut, or rounded to the decimals the author wrote.
		if constant.exact.starts_with(value) || (value.len < constant.exact.len
			&& upmc_to_fixed(constant.exact, fraction.len) == value) {
			return 'Math.${constant.name}'
		}
	}
	return ''
}

// upmc_to_fixed is Number#toFixed for a constant written with more decimals than `decimals`. Only the
// last digit of E is a 5, and the number is over what its digits say, so half rounds up.
fn upmc_to_fixed(exact string, decimals int) string {
	dot := exact.index('.') or { return exact }
	end := dot + 1 + decimals
	if end >= exact.len {
		return exact
	}
	mut digits := exact[..end].bytes()
	mut carry := exact[end] >= `5`
	for i := digits.len - 1; i >= 0 && carry; i-- {
		if digits[i] == `.` {
			continue
		}
		carry = digits[i] == `9`
		digits[i] = if carry { `0` } else { digits[i] + 1 }
	}
	return digits.bytestr()
}

// upmc_is_not_replaceable ports isNonReplaceable: a key or a literal type.
fn upmc_is_not_replaceable(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	if unternary_node(t, parent, .key) == node && !unternary_flag(t, parent, .computed) {
		return true
	}
	return t.typ(parent) == .ts_literal_type || (t.typ(parent) == .unary_expression
		&& unternary_operator(t, parent) == '-'
		&& un_is_type(t, t.nodes[parent].parent, .ts_literal_type))
}

// upmc_requires_typescript_constant ports requiresTypeScriptConstant: where a literal type can be
// needed, or in an enum, whose other members can depend on a constant initializer.
fn upmc_requires_typescript_constant(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	is_signed := un_is_type(t, parent, .unary_expression)
		&& unternary_operator(t, parent) in ['-', '+']
	return unb_is_in_literal_context(t, if is_signed { parent } else { node })
		|| unc_ancestor(t, node, [.ts_enum_member]) >= 0
}
