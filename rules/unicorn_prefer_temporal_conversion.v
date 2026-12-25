module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-temporal-conversion` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and suggestion.

const uptconv_messages = {
	'prefer-temporal-conversion':            'Prefer `.{{method}}()` when converting to `Temporal.{{target}}`.'
	'prefer-temporal-conversion/suggestion': 'Replace with `.{{method}}()`.'
}

const uptconv_date_fields = ['year', 'month', 'day']
const uptconv_time_fields = ['hour', 'minute', 'second', 'millisecond', 'microsecond', 'nanosecond']

// uptconv_fields are the fields each target is made of (conversions).
fn uptconv_fields(target string) ?[]string {
	match target {
		'Instant' {
			return []string{}
		}
		'PlainDateTime' {
			mut fields := uptconv_date_fields.clone()
			fields << uptconv_time_fields
			return fields
		}
		'PlainDate' {
			return uptconv_date_fields
		}
		'PlainTime' {
			return uptconv_time_fields
		}
		else {
			return none
		}
	}
}

// uptconv_is_property ports isProperty: `x.<property>`.
fn uptconv_is_property(t &estree.EsTree, node int, property string) bool {
	return un_is_member(t, unb_unwrap_ts(t, node),
		properties: [property]
		computed:   false
		optional:   false
	)
}

// uptconv_is_source ports isTemporalSource: the node makes a `Temporal.<name>`.
fn uptconv_is_source(t &estree.EsTree, node int, name string) bool {
	callee := unternary_node(t, node, .callee)
	if t.typ(node) == .new_expression {
		return unintl_is_temporal_member(t, callee, name)
	}
	if un_is_method_call(t, node,
		methods:           ['from']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	) {
		return unintl_is_temporal_member(t, unternary_node(t, callee, .object), name)
	}
	now := if name == 'ZonedDateTime' { 'zonedDateTimeISO' } else { 'plainDateTimeISO' }
	return un_is_method_call(t, node,
		methods:           [now]
		maximum_arguments: 1
		optional_call:     false
		optional_member:   false
	) && unintl_is_temporal_member(t, unternary_node(t, callee, .object), 'Now')
}

// uptconv_source_hook is the isTargetNode of the checkers of the sources, which are the type names it
// looks for.
fn uptconv_source_hook(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return o.target_type_names.any(uptconv_is_source(t, node, it.all_after('.')))
}

fn uptconv_zoned_type_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['ZonedDateTime'])
}

fn uptconv_date_time_type_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['ZonedDateTime', 'PlainDateTime'])
}

// uptconv_source_options are the options of the checker of what converts to the target.
fn uptconv_source_options(target string) UnbTypeOptions {
	if target in ['PlainDate', 'PlainTime'] {
		return UnbTypeOptions{
			family:               .builtin
			check_class_heritage: false
			target_type_names:    ['Temporal.ZonedDateTime', 'Temporal.PlainDateTime']
			target_node_hook:     uptconv_source_hook
			target_type_hook:     uptconv_date_time_type_hook
		}
	}
	return UnbTypeOptions{
		family:               .builtin
		check_class_heritage: false
		target_type_names:    ['Temporal.ZonedDateTime']
		target_node_hook:     uptconv_source_hook
		target_type_hook:     uptconv_zoned_type_hook
	}
}

// UptconvField is an entry of getFieldEntries: a field of the target and what it is given.
struct UptconvField {
	name  string
	value int
}

// uptconv_field_entries ports getFieldEntries.
fn uptconv_field_entries(t &estree.EsTree, node int, fields []string) ?[]UptconvField {
	arguments := unternary_arguments(t, node)
	mut entries := []UptconvField{}
	if t.typ(node) == .new_expression {
		for i, value in arguments {
			entries << UptconvField{
				name:  if i < fields.len { fields[i] } else { 'calendar' }
				value: value
			}
		}
		return entries
	}
	object := unb_unwrap_ts(t, arguments[0])
	for property in t.list(object, .properties) or { []int{} } {
		if t.typ(property) != .property || unternary_flag(t, property, .computed)
			|| unternary_flag(t, property, .method)
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return none
		}
		key := unternary_node(t, property, .key)
		entries << UptconvField{
			name:  t.string_of(key, .name) or { un_static_string_value(t, key) or { '' } }
			value: unternary_node(t, property, .value)
		}
	}
	return entries
}

// UptconvMatch is what a conversion converts, and whether the fix is safe.
struct UptconvMatch {
	source       int
	can_auto_fix bool
}

// uptconv_field_reconstruction ports getFieldReconstruction: every field of the target is the one of a
// single value.
fn (mut c Checker) uptconv_field_reconstruction(t &estree.EsTree, node int, fields []string) ?UptconvMatch {
	entries := uptconv_field_entries(t, node, fields)?
	has_date := 'year' in fields
	has_calendar := entries.any(it.name == 'calendar')
	mut remaining := fields.clone()
	if has_date && has_calendar {
		remaining << 'calendar'
	}
	mut source := -1
	for entry in entries {
		index := remaining.index(if entry.name == 'monthCode' { 'month' } else { entry.name })
		if index < 0 {
			return none
		}
		remaining.delete(index)
		if !uptconv_is_property(t, entry.value, if entry.name == 'calendar' {
			'calendarId'
		} else {
			entry.name
		}) {
			return none
		}
		receiver := unternary_node(t, unb_unwrap_ts(t, entry.value), .object)
		if unb_has_side_effect(t, receiver, false)
			|| (source >= 0 && !c.un_is_same_reference(t, source, receiver)) {
			return none
		}
		if source < 0 {
			source = receiver
		}
	}
	if remaining.len > 0 || source < 0 {
		return none
	}
	return UptconvMatch{
		source:       source
		can_auto_fix: !has_date || (t.typ(node) != .new_expression && has_calendar)
	}
}

// uptconv_match ports getConversionMatch.
fn (mut c Checker) uptconv_match(t &estree.EsTree, node int, target string, fields []string) ?UptconvMatch {
	argument := unternary_arguments(t, node)[0]
	unwrapped := unb_unwrap_ts(t, argument)
	method := if t.typ(node) == .call_expression {
		unternary_name(t, unternary_node(t, unternary_node(t, node, .callee), .property))
	} else {
		''
	}
	if method == 'from' && un_is_method_call(t, unwrapped,
		methods:          ['toString', 'toJSON']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) {
		return UptconvMatch{
			source:       unternary_node(t, unternary_node(t, unwrapped, .callee), .object)
			can_auto_fix: target != 'Instant'
		}
	}
	if method == 'from' && t.typ(unwrapped) != .object_expression {
		return UptconvMatch{
			source:       argument
			can_auto_fix: true
		}
	}
	if target != 'Instant' {
		return c.uptconv_field_reconstruction(t, node, fields)
	}
	is_milliseconds := method == 'fromEpochMilliseconds'
	if !uptconv_is_property(t, argument, if is_milliseconds {
		'epochMilliseconds'
	} else {
		'epochNanoseconds'
	}) {
		return none
	}
	return UptconvMatch{
		source:       unternary_node(t, unwrapped, .object)
		can_auto_fix: !is_milliseconds
	}
}

fn (mut c Checker) lint_unicorn_prefer_temporal_conversion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.call_expression, .new_expression] {
			continue
		}
		stats.checked++
		callee := unternary_node(t, node, .callee)
		mut constructor := callee
		if t.typ(node) == .call_expression {
			if !un_is_method_call(t, node,
				methods:          ['from', 'fromEpochMilliseconds', 'fromEpochNanoseconds']
				arguments_length: 1
				optional_call:    false
				optional_member:  false
			) {
				continue
			}
			constructor = unternary_node(t, callee, .object)
		}
		if !un_is_member(t, constructor, objects: ['Temporal'], computed: false, optional: false) {
			continue
		}
		target := unternary_name(t, unternary_node(t, constructor, .property))
		fields := uptconv_fields(target) or { continue }
		arguments := unternary_arguments(t, node)
		if arguments.len == 0 || arguments.any(t.typ(it) == .spread_element)
			|| (target == 'Instant' && arguments.len != 1)
			|| (target != 'Instant' && t.typ(node) == .call_expression
				&& unternary_name(t, unternary_node(t, callee, .property)) != 'from') {
			continue
		}
		conversion := c.uptconv_match(t, node, target, fields) or { continue }
		if !c.unb_is_target(t, conversion.source, uptconv_source_options(target), mut types) {
			continue
		}
		findings << c.uptconv_problem(t, tokens, node, target, conversion)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

fn (mut c Checker) uptconv_problem(t &estree.EsTree, tokens &SourceTokens, node int, target string, conversion UptconvMatch) !Finding {
	method := 'to${target}'
	problem := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-temporal-conversion'
		data:       {
			'method': method
			'target': target
		}
	}
	start, end := t.nodes[node].start, t.nodes[node].end
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, tokens, conversion.source),
	], false) {
		return problem
	}
	mut text := '${c.unb_member_object_text(t, tokens, conversion.source, node)}.${method}()'
	if c.unb_is_in_unparenthesized_new_callee(t, tokens, node) {
		text = '(${text})'
	}
	if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), text) {
		text = ';${text}'
	}
	mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
	fixes << fix_replace_range(start, end, text)
	if conversion.can_auto_fix {
		has_fix, fix := c.merge_fixes(fixes)!
		return Finding{
			...problem
			has_fix: has_fix
			fix:     fix
		}
	}
	_, suggestion := c.suggestion('prefer-temporal-conversion/suggestion', {
		'method': method
	}, fixes)!
	return Finding{
		...problem
		suggestions: [suggestion]
	}
}
