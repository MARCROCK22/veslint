module rules

import css { Node }
import estree
import math
import time

// Port of the `unicorn/no-conflicting-constraints` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options) for JSX and for CSS: its listener of HTML files has no use here.

const uncco_messages = {
	'no-conflicting-constraints/css':  'Conflicting constraints for `{{feature}}`: `{{lower}}` and `{{upper}}` cannot both be satisfied.'
	'no-conflicting-constraints/html': '`{{minimum}}` must not be greater than `{{maximum}}`.'
}

const uncco_text_input_types = ['text', 'search', 'url', 'tel', 'email', 'password']

// UnccoAttribute is an attribute of the element: its last expression, and its value if it is static.
struct UnccoAttribute {
	node  int = -1 // -1: the attribute is repeated
	value ?JsAny
}

fn (mut c Checker) lint_unicorn_no_conflicting_constraints(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		tag := unweb_jsx_name(t, t.node(node, .name) or { continue })
		if tag !in ['input', 'textarea']
			|| (t.list(node, .attributes) or { continue }).any(t.typ(it) == .jsx_spread_attribute) {
			continue
		}
		attributes := c.uncco_attributes(mut ctx, node)
		mut is_length := true
		if tag == 'input' {
			mut typ := ''
			if attribute := attributes['type'] {
				value := attribute.value or { continue }
				if value.kind != .string_ {
					continue
				}
				typ = unweb_js_lower(stv_units_string(value.units))
			}
			is_length = typ == '' || typ in uncco_text_input_types
			if !is_length && typ !in ['number', 'range'] {
				continue
			}
		}
		minimum_name := if is_length { 'minLength' } else { 'min' }
		maximum_name := if is_length { 'maxLength' } else { 'max' }
		minimum := uncco_number(attributes[minimum_name] or { continue }, is_length) or { continue }
		maximum := uncco_number(attributes[maximum_name] or { continue }, is_length) or { continue }
		if minimum <= maximum {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, attributes[maximum_name].node)
			message_id: 'no-conflicting-constraints/html'
			data:       {
				'minimum': minimum_name
				'maximum': maximum_name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncco_attributes ports getJsxAttributes.
fn (mut c Checker) uncco_attributes(mut ctx UnCtx, element int) map[string]UnccoAttribute {
	t := ctx.t
	mut out := map[string]UnccoAttribute{}
	for attribute in t.list(element, .attributes) or { []int{} } {
		name := unweb_jsx_attribute_name(t, attribute)
		if name !in ['type', 'min', 'max', 'minLength', 'maxLength'] {
			continue
		}
		if name in out {
			out[name] = UnccoAttribute{}
			continue
		}
		value := t.node(attribute, .value) or {
			out[name] = UnccoAttribute{
				node: attribute
			}
			continue
		}
		if t.typ(value) != .jsx_expression_container {
			out[name] = UnccoAttribute{
				node:  value
				value: uncco_literal(t, value)
			}
			continue
		}
		expression := t.node(value, .expression) or { value }
		out[name] = if result := c.un_static_value_for_control_flow(mut ctx, expression) {
			UnccoAttribute{
				node:  expression
				value: result.value
			}
		} else {
			UnccoAttribute{
				node: expression
			}
		}
	}
	return out
}

fn uncco_literal(t &estree.EsTree, node int) ?JsAny {
	return js_any_string(utf16_units(un_static_string_value(t, node)?))
}

// uncco_number ports getHtmlNumber: `^\d+$` for a length, and
// `^-?(?:\d+(?:\.\d+)?|\.\d+)(?:e[+\-]?\d+)?$` for another number.
fn uncco_number(attribute UnccoAttribute, is_length bool) ?f64 {
	value := attribute.value?
	if value.kind !in [.string_, .number_] {
		return none
	}
	text := js_any_string_value(value)?
	if (is_length && (text == '' || uncco_digits(text, 0) != text.len))
		|| (!is_length && !uncco_is_number(text)) {
		return none
	}
	number := js_string_to_number(text)
	if math.is_inf(number, 0) || math.is_nan(number)
		|| (is_length && number > 9007199254740991.0) {
		return none
	}
	return number
}

// uncco_digits is the end of the digits at `from`.
fn uncco_digits(s string, from int) int {
	mut i := from
	for i < s.len && s[i].is_digit() {
		i++
	}
	return i
}

fn uncco_is_number(s string) bool {
	mut i := if s.starts_with('-') { 1 } else { 0 }
	integer := uncco_digits(s, i)
	has_integer := integer > i
	i = integer
	if i < s.len && s[i] == `.` {
		fraction := uncco_digits(s, i + 1)
		if fraction == i + 1 {
			return false
		}
		i = fraction
	} else if !has_integer {
		return false
	}
	if i < s.len && s[i] in [`e`, `E`] {
		i++
		if i < s.len && s[i] in [`+`, `-`] {
			i++
		}
		exponent := uncco_digits(s, i)
		if exponent == i {
			return false
		}
		i = exponent
	}
	return i == s.len
}

// ---- CSS

const uncss_media_feature_syntaxes = {
	'width':                        '<length>'
	'height':                       '<length>'
	'device-width':                 '<length>'
	'device-height':                '<length>'
	'resolution':                   '<resolution>'
	'color':                        '<integer>'
	'color-index':                  '<integer>'
	'monochrome':                   '<integer>'
	'horizontal-viewport-segments': '<integer>'
	'vertical-viewport-segments':   '<integer>'
}
const uncss_container_feature_syntaxes = {
	'width':       '<length>'
	'height':      '<length>'
	'inline-size': '<length>'
	'block-size':  '<length>'
}
const uncss_reverse_comparison = {
	'<':  '>'
	'<=': '>='
	'>':  '<'
	'>=': '<='
	'=':  '='
}

// UncssConstraint is a bound a condition puts to a feature.
struct UncssConstraint {
	feature    string
	value      f64
	unit       string
	comparison string
	node       &Node
}

fn (constraint &UncssConstraint) inclusive() bool {
	return constraint.comparison.contains('=')
}

// UncssBounds are the strongest bounds of a feature, with a unit.
struct UncssBounds {
mut:
	lower ?UncssConstraint
	upper ?UncssConstraint
}

// UncssComparison is a value a feature is compared with, the feature on the left.
struct UncssComparison {
	value    &Node
	operator string
}

// uncss_constraints ports getCssConstraints.
fn (mut f CssFile) uncss_constraints(node &Node, syntaxes map[string]string) ![]UncssConstraint {
	mut feature := ''
	mut comparisons := []UncssComparison{}
	if node.kind == .feature && node.first != unsafe { nil } {
		name := uncss_normalized_ident(node.name)
		// /^(?:(min|max)-)?(.+)$/sv
		feature = if name.len > 4 && (name.starts_with('min-') || name.starts_with('max-')) {
			name[4..]
		} else {
			name
		}
		operator := if feature == name {
			'='
		} else if name.starts_with('min-') {
			'>='
		} else {
			'<='
		}
		comparisons << UncssComparison{node.first, operator}
	} else if node.kind == .feature_range {
		has_right := node.third != unsafe { nil }
		if css_is(node.first, .identifier) && !has_right {
			feature = uncss_normalized_ident(node.first.name)
			comparisons << UncssComparison{node.second, node.name}
		} else if css_is(node.second, .identifier) {
			if has_right && (node.name == '' || node.name[0] !in [`<`, `>`] || node.value == ''
				|| node.name[0] != node.value[0]) {
				return []
			}
			feature = uncss_normalized_ident(node.second.name)
			comparisons << UncssComparison{node.first, uncss_reverse_comparison[node.name]}
			if has_right {
				comparisons << UncssComparison{node.third, node.value}
			}
		}
	}
	syntax := syntaxes[feature] or { return [] }
	mut constraints := []UncssConstraint{}
	for comparison in comparisons {
		valued := comparison.value
		if !(css_is(valued, .number) || css_is(valued, .dimension))
			|| comparison.operator !in uncss_reverse_comparison {
			continue
		}
		value := js_atof64(valued.value) or { continue }
		unit := if valued.kind == .dimension { uncss_normalized_ident(valued.extra) } else { '' }
		// Decoded units must not be reinterpreted as part of the numeric token.
		if math.is_inf(value, 0) || math.is_nan(value) || unit.bytes().any(it < `a` || it > `z`)
			|| !f.lexer.uncss_matches(syntax, valued.value + unit)! {
			continue
		}
		constraints << UncssConstraint{
			feature:    feature
			value:      value
			unit:       unit
			comparison: comparison.operator
			node:       unsafe { node }
		}
	}
	return constraints
}

// uncss_stronger_bound ports isStrongerBound.
fn uncss_stronger_bound(constraint UncssConstraint, bound ?UncssConstraint, is_lower bool) bool {
	previous := bound or { return true }
	return (is_lower && constraint.value > previous.value)
		|| (!is_lower && constraint.value < previous.value)
		|| (constraint.value == previous.value && previous.inclusive() && !constraint.inclusive())
}

// uncss_constraint_problems ports getCssProblems.
fn (mut f CssFile) uncss_constraint_problems(condition &Node, syntaxes map[string]string) ! {
	if condition == unsafe { nil } || condition.children.any(it.kind == .condition
		|| (it.kind == .identifier && uncss_normalized_ident(it.name) != 'and')) {
		return
	}
	mut groups := map[string]UncssBounds{}
	for child in condition.children {
		for constraint in f.uncss_constraints(child, syntaxes)! {
			key := constraint.feature + ':' + constraint.unit
			mut group := groups[key] or { UncssBounds{} }
			if !constraint.comparison.starts_with('<')
				&& uncss_stronger_bound(constraint, group.lower, true) {
				group.lower = constraint
			}
			if !constraint.comparison.starts_with('>')
				&& uncss_stronger_bound(constraint, group.upper, false) {
				group.upper = constraint
			}
			groups[key] = group
		}
	}
	for _, group in groups {
		lower := group.lower or { continue }
		upper := group.upper or { continue }
		if lower.value < upper.value
			|| (lower.value == upper.value && lower.inclusive() && upper.inclusive()) {
			continue
		}
		f.report_node(if lower.node.start > upper.node.start { lower.node } else { upper.node },
			Finding{
				message_id: 'no-conflicting-constraints/css'
				data:       {
					'feature': lower.feature
					'lower':   f.text(lower.node)
					'upper':   f.text(upper.node)
				}
			})
	}
}

// uncss_no_conflicting_constraints is the rule on a .css file.
fn (mut f CssFile) uncss_no_conflicting_constraints() ! {
	for i, step in f.steps {
		if step.leaves {
			continue
		}
		node := step.node
		if node.kind == .media_query {
			mut owner := node.parent
			for owner != unsafe { nil } && owner.kind != .atrule {
				owner = owner.parent
			}
			if owner == unsafe { nil } || node.name == 'not'
				|| uncss_normalized_ident(owner.name) !in ['media', 'import'] {
				continue
			}
			f.at(i, '01MediaQuery')
			f.uncss_constraint_problems(node.first, uncss_media_feature_syntaxes)!
		} else if node.kind == .atrule && css_is(node.first, .atrule_prelude)
			&& uncss_normalized_ident(node.name) == 'container' {
			conditions := node.first.children.filter(it.kind == .condition)
			if conditions.len == 0
				|| conditions[0].children.any(it.kind !in [.identifier, .feature, .feature_range]) {
				continue
			}
			f.at(i, '01Atrule')
			f.uncss_constraint_problems(conditions[0], uncss_container_feature_syntaxes)!
		}
	}
}
