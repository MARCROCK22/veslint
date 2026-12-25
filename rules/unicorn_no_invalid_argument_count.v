module rules

import estree
import json2
import math
import time

// Port of the `unicorn/no-invalid-argument-count` rule of eslint-plugin-unicorn 81.0.2, with its
// option, more patterns of calls and constructors.

const uniac_messages = {
	'no-invalid-argument-count': 'Expected {{expected}}, but got {{actual}}.'
}

const uniac_global_objects = ['globalThis', 'global', 'self', 'window']

// UniacCount is what normalizeArgumentCount gives: `allowed` are the only counts, if not empty, and
// `maximum` is -1 without a limit.
struct UniacCount {
	allowed []int
	minimum int
	maximum int = -1
}

// UniacPattern is a pattern of the option.
struct UniacPattern {
	is_new       bool
	path         []string
	wildcard     bool
	check_global bool // the pattern is also one of the rule, so it only names a global
	count        UniacCount
}

fn uniac_options(options []json2.Any) ![]UniacPattern {
	mut patterns := []UniacPattern{}
	if options.len == 0 {
		return patterns
	}
	given := options[0]
	if given !is map[string]json2.Any {
		return error('the options of `${unicorn_no_invalid_argument_count}` must be an object')
	}
	for pattern, value in given.as_map() {
		is_new := pattern.starts_with('new ')
		path := if is_new { pattern[4..] } else { pattern }
		parts := path.split('.')
		if !parts.all(it == '*' || uniac_is_identifier(it)) {
			return error('`${pattern}` is not a pattern for `${unicorn_no_invalid_argument_count}`')
		}
		patterns << UniacPattern{
			is_new:       is_new
			path:         parts
			wildcard:     path.contains('*')
			check_global: pattern in uniac_default_counts
			count:        uniac_option_count(pattern, value)!
		}
	}
	return patterns
}

// uniac_is_identifier is `[A-Za-z_$][\w$]*`.
fn uniac_is_identifier(text string) bool {
	return text != '' && !text[0].is_digit()
		&& text.bytes().all(it.is_alnum() || it in [`_`, `$`])
}

// uniac_option_count reads the count of a pattern of the option.
fn uniac_option_count(pattern string, value json2.Any) !UniacCount {
	wrong := 'the count of `${pattern}` for `${unicorn_no_invalid_argument_count}`'
	integer := fn [wrong] (item json2.Any) !int {
		number := json_number(item)
		if json_kind(item) != .number || number < 0 || number != math.floor(number) {
			return error('${wrong} must be made of integers, 0 or more')
		}
		// No call has that many arguments.
		return if number > 0x3fffffff { 0x3fffffff } else { int(number) }
	}
	if value is []json2.Any {
		mut counts := []int{}
		for item in value {
			count := integer(item)!
			if count in counts {
				return error('${wrong} has ${count} twice')
			}
			counts << count
		}
		if counts.len == 0 {
			return error('${wrong} is an empty list')
		}
		return uniac_allowed(counts)
	}
	if value is map[string]json2.Any {
		if value.len == 0 || value.keys().any(it !in ['min', 'max']) {
			return error('${wrong} can only have `min` and `max`')
		}
		minimum := integer(value['min'] or { json2.Any(0) })!
		maximum := if written := value['max'] { integer(written)! } else { -1 }
		if maximum >= 0 && minimum > maximum {
			return error('${wrong}: `min` must be less than or equal to `max`.')
		}
		return UniacCount{
			minimum: minimum
			maximum: maximum
		}
	}
	return uniac_allowed([integer(value)!])
}

fn uniac_allowed(counts []int) UniacCount {
	mut sorted := counts.clone()
	sorted.sort()
	return UniacCount{
		allowed: sorted
		minimum: sorted[0]
		maximum: sorted.last()
	}
}

// uniac_table_count reads a count of uniac_default_counts.
fn uniac_table_count(text string) UniacCount {
	if text.contains('-') {
		return UniacCount{
			minimum: text.all_before('-').int()
			maximum: if text.ends_with('-') { -1 } else { text.all_after('-').int() }
		}
	}
	return uniac_allowed(text.split(',').map(it.int()))
}

fn (mut c Checker) lint_unicorn_no_invalid_argument_count(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	patterns := uniac_options(c.rule_options(unicorn_no_invalid_argument_count))!
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave || !unfunctions_is_call_or_new(t, step.node) {
			continue
		}
		stats.checked++
		node := step.node
		callee := t.node(node, .callee) or { continue }
		arguments := t.list(node, .arguments) or { []int{} }
		plain := arguments.filter(t.typ(it) != .spread_element).len
		spread := plain != arguments.len
		if count := c.uniac_configured(root, t, node, callee, patterns, plain, spread) {
			actual := uniac_format(plain)
			findings << Finding{
				stmt:       c.es_tree_position(t, callee)
				message_id: 'no-invalid-argument-count'
				data:       {
					'expected': uniac_expected(count)
					'actual':   if spread { 'at least ${actual}' } else { actual }
				}
			}
			continue
		}
		if spread || t.typ(node) != .call_expression {
			continue
		}
		parameters := c.uniac_function_parameters(root, t, callee) or { continue }
		if parameters.len > 0 && t.typ(parameters.last()) == .rest_element {
			continue
		}
		maximum := parameters.len - if parameters.len > 0
			&& upsp_is_identifier_named(t, parameters[0], 'this') {
			1
		} else {
			0
		}
		// Only the arguments past the known maximum: a function of the user has no known minimum.
		if plain <= maximum {
			continue
		}
		expected := uniac_format(maximum)
		findings << Finding{
			stmt:       c.es_tree_position(t, callee)
			message_id: 'no-invalid-argument-count'
			data:       {
				'expected': if maximum == 0 { expected } else { 'at most ${expected}' }
				'actual':   uniac_format(plain)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uniac_format ports formatArgumentCount.
fn uniac_format(count int) string {
	return if count == 1 { '1 argument' } else { '${count} arguments' }
}

// uniac_expected ports getConfiguredExpectedText.
fn uniac_expected(count UniacCount) string {
	if count.allowed.len > 0 {
		counts := count.allowed.map(uniac_format(it))
		return match counts.len {
			1 { counts[0] }
			2 { '${counts[0]} or ${counts[1]}' }
			else { '${counts[..counts.len - 1].join(', ')}, or ${counts.last()}' }
		}
	}
	if count.minimum == count.maximum {
		return uniac_format(count.minimum)
	}
	if count.minimum == 0 {
		// `{min: 0}` alone allows any count, so nothing reports it.
		return 'at most ${uniac_format(count.maximum)}'
	}
	return if count.maximum < 0 {
		'at least ${uniac_format(count.minimum)}'
	} else {
		'between ${count.minimum} and ${uniac_format(count.maximum)}'
	}
}

// uniac_is_invalid ports isConfiguredArgumentCountInvalid.
fn uniac_is_invalid(count UniacCount, plain int, spread bool) bool {
	above := count.maximum >= 0 && plain > count.maximum
	if spread {
		return above
	}
	return if count.allowed.len > 0 {
		plain !in count.allowed
	} else {
		plain < count.minimum || above
	}
}

// uniac_callee_path ports getCalleeRawPath: the names of `a.b.c` and the node of the first one.
fn uniac_callee_path(t &estree.EsTree, callee int) ?([]string, int) {
	mut parts := []string{}
	mut node := un_unwrap_chain_and_ts_expression(t, callee)
	for un_is_type(t, node, .member_expression) && !(t.flag(node, .computed) or { false }) {
		property := t.node(node, .property)?
		if t.typ(property) != .identifier {
			return none
		}
		parts << t.string_of(property, .name)?
		node = un_unwrap_chain_and_ts_expression(t, t.node(node, .object)?)
	}
	if un_is_type(t, node, .identifier) {
		parts << t.string_of(node, .name)?
	} else if un_is_type(t, node, .this_expression) {
		parts << 'this'
	} else {
		return none
	}
	return parts.reverse(), node
}

// uniac_configured ports getConfiguredArgumentCountProblem: the count of the first pattern the call
// matches and breaks.
fn (mut c Checker) uniac_configured(root C.vt_node, t &estree.EsTree, node int, callee int, patterns []UniacPattern, plain int, spread bool) ?UniacCount {
	parts, first := uniac_callee_path(t, callee)?
	is_new := t.typ(node) == .new_expression
	mut start := 0
	for start < parts.len - 1 && parts[start] in uniac_global_objects {
		start++
	}
	global_parts := parts[start..]
	is_identifier := t.typ(first) == .identifier
	// The patterns of the rule are before those of the option, which replace the ones they repeat.
	if is_identifier {
		name := if is_new { 'new ${global_parts.join('.')}' } else { global_parts.join('.') }
		if text := uniac_default_counts[name] {
			count := uniac_table_count(text)
			if uniac_is_invalid(count, plain, spread)
				&& !patterns.any(it.is_new == is_new && it.path == global_parts)
				&& c.unb_is_global_identifier(root, t, first) {
				return count
			}
		}
	}
	for pattern in patterns {
		if pattern.is_new != is_new || !uniac_is_invalid(pattern.count, plain, spread) {
			continue
		}
		matches := if pattern.wildcard {
			parts.len == pattern.path.len && uniac_matches(parts, pattern.path)
		} else if pattern.check_global {
			is_identifier && global_parts == pattern.path && c.unb_is_global_identifier(root, t, first)
		} else {
			parts == pattern.path
		}
		if matches {
			return pattern.count
		}
	}
	return none
}

fn uniac_matches(parts []string, pattern []string) bool {
	for i, part in pattern {
		if part != '*' && part != parts[i] {
			return false
		}
	}
	return true
}

// uniac_asserted_type ports getAssertedType: the type a type assertion around the node gives it.
fn uniac_asserted_type(t &estree.EsTree, node int, callee int) int {
	assertion := unb_type_assertion(t, node, true)
	if assertion < 0 {
		return -1
	}
	annotation := t.node(assertion, .type_annotation) or { return -1 }
	// `typeof callee` is the type of the function before the assertion.
	if t.typ(annotation) == .ts_type_query && un_is_type(t, callee, .identifier) {
		name := t.node(annotation, .expr_name) or { return annotation }
		if upsp_is_identifier_named(t, name, t.string_of(callee, .name) or { '' }) {
			return -1
		}
	}
	return annotation
}

// uniac_function_parameters ports getFunctionParameters: the parameters of the function of the file
// that a call names, or those of the type it is given.
fn (mut c Checker) uniac_function_parameters(root C.vt_node, t &estree.EsTree, original int) ?[]int {
	callee := un_unwrap_chain_and_ts_expression(t, original)
	tree := c.scope_tree(root)
	mut function := -1
	mut annotation := -1
	mut initializer := -1
	if un_is_type(t, callee, .identifier) {
		r := unc_identifier_reference(tree, t.ts_node(callee)?, c.unb_scope_of(root, t, callee))
		if r < 0 {
			return none
		}
		v := tree.references[r].resolved
		// The overloads of a function can take more arguments than its implementation declares.
		if v < 0 || tree.variables[v].defs.len != 1 || unb_has_write_after_initialization(tree, v) {
			return none
		}
		def := tree.variables[v].defs[0]
		function = c.unc_function_of_definition(t, def)
		if function >= 0 && def.kind == .variable {
			if id := t.node(c.es_index_of(t, def.node)?, .id) {
				if written := t.node(id, .type_annotation) {
					annotation = t.node(written, .type_annotation) or { -1 }
				}
			}
			initializer = t.node(c.es_index_of(t, def.node)?, .init) or { -1 }
		}
	} else if unb_is_function(t, callee) {
		function = callee
	}
	if function < 0 {
		return none
	}
	asserted := uniac_asserted_type(t, original, callee)
	typ := if asserted >= 0 {
		asserted
	} else if annotation >= 0 {
		annotation
	} else if initializer >= 0 {
		uniac_asserted_type(t, initializer, -1)
	} else {
		-1
	}
	if typ >= 0 {
		return if t.typ(typ) == .ts_function_type { t.list(typ, .params) } else { none }
	}
	if c.unfunctions_uses_arguments(root, t, function, false) {
		return none
	}
	return t.list(function, .params)
}
