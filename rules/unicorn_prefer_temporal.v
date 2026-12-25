module rules

import estree
import json2
import math
import time
import treesitter { node_kind }

// Port of the `unicorn/prefer-temporal` rule of eslint-plugin-unicorn 81.0.2, with its options
// (`checkDateNow`, `checkReferences`, `checkMethods`), fix and suggestions.

const uptemp_messages = {
	'prefer-temporal':            'Prefer `Temporal` over `{{description}}`.'
	'prefer-temporal/parse':      'Prefer `Temporal` over `{{description}}`. Parsing date strings with `Date` is inconsistent across implementations.'
	'prefer-temporal/month':      'Prefer `Temporal` over `{{description}}`. The month argument of `Date` is zero-indexed, which is error-prone.'
	'prefer-temporal/suggestion': 'Replace with `{{replacement}}`.'
}

const uptemp_date_max_time = 8640000000000000.0

const uptemp_date_methods = ['getDate', 'getDay', 'getFullYear', 'getHours', 'getMilliseconds',
	'getMinutes', 'getMonth', 'getSeconds', 'getTime', 'getTimezoneOffset', 'getUTCDate', 'getUTCDay',
	'getUTCFullYear', 'getUTCHours', 'getUTCMilliseconds', 'getUTCMinutes', 'getUTCMonth',
	'getUTCSeconds', 'getYear', 'setDate', 'setFullYear', 'setHours', 'setMilliseconds', 'setMinutes',
	'setMonth', 'setSeconds', 'setTime', 'setUTCDate', 'setUTCFullYear', 'setUTCHours',
	'setUTCMilliseconds', 'setUTCMinutes', 'setUTCMonth', 'setUTCSeconds', 'setYear', 'toDateString',
	'toGMTString', 'toISOString', 'toJSON', 'toLocaleDateString', 'toLocaleString', 'toLocaleTimeString',
	'toString', 'toTimeString', 'toUTCString', 'valueOf']

struct UptempOptions {
	check_date_now   bool
	check_references bool
	check_methods    bool
}

fn uptemp_options(options []json2.Any) !UptempOptions {
	o := option_object(unicorn_prefer_temporal, options, ['checkDateNow', 'checkReferences',
		'checkMethods'])!
	return UptempOptions{
		check_date_now:   o.bool_value('checkDateNow')!
		check_references: o.bool_value('checkReferences')!
		check_methods:    o.bool_value('checkMethods')!
	}
}

fn (mut c Checker) lint_unicorn_prefer_temporal(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	options := uptemp_options(c.rule_options(unicorn_prefer_temporal))!
	// The listener of the calls runs before those of the trackers, on `Program:exit`.
	if options.check_methods && c.scope_setup.type_information {
		for node in 0 .. t.nodes.len {
			if t.typ(node) != .call_expression {
				continue
			}
			stats.checked++
			findings << c.uptemp_method_problem(t, node, abs_path, mut stats)!
		}
		findings = undom_outer_first(findings)
	}
	for traced in c.es_global_references(root, un_trace_map(['Date'], 'construct')) {
		stats.checked++
		node := c.unintl_traced_node(t, traced) or { continue }
		findings << c.uptemp_new_date_problem(root, t, tokens, node)!
	}
	for path in ['Date', 'Date.parse', 'Date.UTC', 'Date.now'] {
		if path == 'Date.now' && !options.check_date_now {
			continue
		}
		for traced in c.es_global_references(root, un_trace_map([path], 'call')) {
			stats.checked++
			node := c.unintl_traced_node(t, traced) or { continue }
			if path == 'Date.now' {
				findings << c.uptemp_date_now_problem(t, tokens, node)!
				continue
			}
			findings << match path {
				'Date' { c.uptemp_problem(t, node, 'prefer-temporal', 'Date()') }
				'Date.parse' {
					c.uptemp_problem(t, node, 'prefer-temporal/parse', 'Date.parse(…)')
				}
				else { c.uptemp_problem(t, node, 'prefer-temporal/month', 'Date.UTC(…)') }
			}
		}
	}
	if options.check_references {
		for traced in c.es_global_references(root, un_trace_map(['Date'], 'read')) {
			stats.checked++
			node := c.uptemp_read_node(t, traced) or { continue }
			if !uptemp_is_handled_reference(t, node) {
				findings << c.uptemp_problem(t, node, 'prefer-temporal', 'Date')
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) uptemp_problem(t &estree.EsTree, node int, message_id string, description string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: message_id
		data:       {
			'description': description
		}
	}
}

// uptemp_read_node is the node of a read of `Date`: in a destructuring (`const {Date} = globalThis`) the
// Property.
fn (mut c Checker) uptemp_read_node(t &estree.EsTree, traced EsTraced) ?int {
	mut node := c.unintl_traced_node(t, traced)?
	if node_kind(traced.node) in ['shorthand_property_identifier_pattern', 'object_assignment_pattern'] {
		// The property has the range of its name (or of the name and its default).
		for node >= 0 && t.typ(node) in [.identifier, .assignment_pattern] {
			node = t.nodes[node].parent
		}
	}
	return if node >= 0 { node } else { none }
}

// uptemp_is_handled_reference: the reference is what is called or constructed, or the object of a
// member (`Date.now`), which the other trackers handle.
fn uptemp_is_handled_reference(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return (t.typ(parent) in [.new_expression, .call_expression]
		&& unternary_node(t, parent, .callee) == node)
		|| (t.typ(parent) == .member_expression && unternary_node(t, parent, .object) == node)
}

// uptemp_suggestions ports replacementSuggestions.
fn (c &Checker) uptemp_suggestions(t &estree.EsTree, tokens &SourceTokens, node int, replacements []string) ![]Suggestion {
	arguments := unternary_arguments(t, node)
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), arguments.map(c.unb_parenthesized_range(t,
		tokens, it)), false) {
		return []
	}
	needs_parentheses := c.unb_is_in_unparenthesized_new_callee(t, tokens, node)
	mut suggestions := []Suggestion{}
	for replacement in replacements {
		text := if needs_parentheses { '(${replacement})' } else { replacement }
		_, suggestion := c.suggestion('prefer-temporal/suggestion', {
			'replacement': replacement
		}, [fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)])!
		suggestions << suggestion
	}
	return suggestions
}

// uptemp_new_date_problem ports getNewDateProblem.
fn (mut c Checker) uptemp_new_date_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) !Finding {
	arguments := unternary_arguments(t, node)
	if arguments.len == 0 {
		return Finding{
			...c.uptemp_problem(t, node, 'prefer-temporal', 'new Date()')
			suggestions: c.uptemp_suggestions(t, tokens, node, [
				'Temporal.Now.instant()',
				'Temporal.Now.zonedDateTimeISO()',
				'Temporal.Now.plainDateTimeISO()',
			])!
		}
	}
	if arguments.len > 1 {
		return c.uptemp_problem(t, node, 'prefer-temporal/month', 'new Date(…)')
	}
	problem := c.uptemp_problem(t, node, 'prefer-temporal', 'new Date(…)')
	if t.typ(arguments[0]) == .spread_element {
		return problem
	}
	static_value := c.unb_static_value_if_no_side_effects(root, t, arguments[0]) or { return problem }
	if un_is_safe_integer(static_value.value)
		&& math.abs(static_value.value.number) <= uptemp_date_max_time {
		return Finding{
			...problem
			suggestions: c.uptemp_suggestions(t, tokens, node, [
				'Temporal.Instant.fromEpochMilliseconds(${c.un_parenthesized_text(t, tokens, arguments[0])})',
			])!
		}
	}
	if static_value.value.kind == .string_ {
		return c.uptemp_problem(t, node, 'prefer-temporal/parse', 'new Date(…)')
	}
	return problem
}

// uptemp_date_now_problem ports getDateNowProblem.
fn (c &Checker) uptemp_date_now_problem(t &estree.EsTree, tokens &SourceTokens, node int) !Finding {
	problem := c.uptemp_problem(t, node, 'prefer-temporal', 'Date.now()')
	start, end := t.nodes[node].start, t.nodes[node].end
	if tokens.comments_inside(start, end).len > 0 {
		return problem
	}
	has_fix, fix := c.merge_fixes([
		fix_replace_range(start, end, 'Temporal.Now.instant().epochMilliseconds'),
	])!
	return Finding{
		...problem
		has_fix: has_fix
		fix:     fix
	}
}

// uptemp_method_problem ports getDateMethodCallProblem: a method of a value of type `Date` (one problem
// or none).
fn (mut c Checker) uptemp_method_problem(t &estree.EsTree, node int, abs_path string, mut stats Stats) ![]Finding {
	callee := unternary_node(t, node, .callee)
	if !un_is_type(t, callee, .member_expression) {
		return []
	}
	method := c.un_property_name_in(t, callee) or { return [] }
	if method !in uptemp_date_methods {
		return []
	}
	typ := c.unb_type_of(t, unternary_node(t, callee, .object), abs_path, mut stats) or { return [] }
	// isDateType
	parts := if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		c.members_of(typ)!
	} else {
		[typ]
	}
	for part in parts {
		if c.unb_type_symbol(part)!.name == 'Date' {
			return [c.uptemp_problem(t, callee, 'prefer-temporal', 'Date#${method}()')]
		}
	}
	return []
}
