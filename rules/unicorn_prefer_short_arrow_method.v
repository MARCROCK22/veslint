module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-short-arrow-method` rule of eslint-plugin-unicorn 81.0.2, with its
// option, the mode.

const upsam_messages = {
	'prefer-short-arrow-method': 'Prefer an arrow function property over a method with a single return.'
}

fn upsam_options(options []json2.Any) !string {
	if options.len == 0 {
		return 'always'
	}
	mode := options[0]
	if mode is string && mode in ['always', 'consistent-as-needed'] {
		return mode
	}
	return error('the option of `${unicorn_prefer_short_arrow_method}` must be one of: always, consistent-as-needed')
}

fn (mut c Checker) lint_unicorn_prefer_short_arrow_method(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	mode := upsam_options(c.rule_options(unicorn_prefer_short_arrow_method))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if mode == 'always' {
			if t.typ(node) != .property {
				continue
			}
			stats.checked++
			finding := c.upsam_property_problem(t, tokens, node) or { continue }
			if finding.has_fix && c.unb_would_remove_comments(tokens, unb_node_range(t, node), [], false) {
				findings << Finding{
					...finding
					has_fix: false
					fix:     Fix{}
				}
			} else {
				findings << finding
			}
			continue
		}
		if t.typ(node) != .object_expression {
			continue
		}
		stats.checked++
		findings << c.upsam_object_problems(t, tokens, node)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upsam_object_problems are the problems of an object in the consistent mode: all its methods have a
// replacement, or none is reported.
fn (mut c Checker) upsam_object_problems(t &estree.EsTree, tokens &SourceTokens, object int) []Finding {
	mut problems := []Finding{}
	mut can_fix_all := true
	for property in t.list(object, .properties) or { []int{} } {
		if !upsam_is_method(t, property) {
			continue
		}
		problem := c.upsam_property_problem(t, tokens, property) or { return [] }
		if !problem.has_fix {
			return []
		}
		// A comment in one method prevents the fixes of the whole object.
		if c.unb_would_remove_comments(tokens, unb_node_range(t, property), [], false) {
			can_fix_all = false
		}
		problems << problem
	}
	if can_fix_all {
		return problems
	}
	mut out := []Finding{}
	for problem in problems {
		out << Finding{
			...problem
			has_fix: false
			fix:     Fix{}
		}
	}
	return out
}

// upsam_is_method ports isShorthandInitMethod.
fn upsam_is_method(t &estree.EsTree, property int) bool {
	return un_is_type(t, property, .property) && (t.flag(property, .method) or { false })
		&& (t.string_of(property, .kind) or { '' }) == 'init'
}

// upsam_is_prototype ports isPrototypeProperty.
fn upsam_is_prototype(t &estree.EsTree, property int) bool {
	if t.flag(property, .computed) or { false } {
		return false
	}
	key := t.node(property, .key) or { return false }
	if t.typ(key) == .identifier {
		return (t.string_of(key, .name) or { '' }) == '__proto__'
	}
	return un_is_literal_string(t, key, '__proto__')
}

// upsam_property_problem ports getPropertyProblem.
fn (c &Checker) upsam_property_problem(t &estree.EsTree, tokens &SourceTokens, property int) ?Finding {
	if !upsam_is_method(t, property) {
		return none
	}
	function := t.node(property, .value)?
	if (t.flag(function, .generator) or { false }) || upsam_is_prototype(t, property)
		|| unfunctions_has_this_parameter(t, function)
		|| unc_has_unsafe_arrow_conversion_reference(t, function) {
		return none
	}
	expression := unb_function_return_expression(t, function)
	if expression < 0 {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-short-arrow-method'
	}
	if t.node(function, .type_parameters) != none {
		return finding
	}
	key := t.node(property, .key)?
	key_text := if t.flag(property, .computed) or { false } {
		'[${c.un_parenthesized_text(t, tokens, key)}]'
	} else {
		c.un_text(t, key)
	}
	head := '${unfunctions_async_text(t, function)}(${c.unfunctions_parameters_text(t, function)})'
	text := '${key_text}: ${head}${c.unfunctions_return_type_text(t, function)}'
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(t.nodes[property].start, t.nodes[property].end, '${text} => ${c.unc_concise_arrow_body_text(t, tokens, expression)}')
	}
}
