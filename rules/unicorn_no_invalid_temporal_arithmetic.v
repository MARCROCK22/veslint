module rules

import estree
import math
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-invalid-temporal-arithmetic` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const unitar_messages = {
	'instant-calendar-unit':  '`Temporal.Instant.{{method}}()` does not support nonzero years, months, weeks, or days. Use elapsed time units or calendar arithmetic on a `Temporal.ZonedDateTime`.'
	'duration-calendar-unit': '`Temporal.Duration.{{method}}()` does not support nonzero years, months, or weeks. Use date arithmetic relative to a starting point.'
	'year-month-unit':        '`Temporal.PlainYearMonth.{{method}}()` does not support nonzero weeks, days, or time units. Use years or months, or date arithmetic on a `Temporal.PlainDate`.'
	'relative-to':            '`Temporal.Duration.{{method}}()` requires `relativeTo` for calendar units.'
	'invalid-option':         'Invalid `{{option}}` for `Temporal.{{type}}.{{method}}()`.'
	'missing-unit':           '`Temporal.{{type}}.{{method}}()` requires {{required}}.'
	'unit-order':             '`largestUnit` must be at least as large as `smallestUnit`.'
	'invalid-increment':      'Invalid `roundingIncrement` for `Temporal.{{type}}.{{method}}()` and the selected units.'
	'correct-unit-key':       'Use `{{expected}}` instead of `{{actual}}`.'
	'elapsed-days':           'Treat each day as 24 elapsed hours.'
}

const unitar_units = ['year', 'month', 'week', 'day', 'hour', 'minute', 'second', 'millisecond',
	'microsecond', 'nanosecond']
const unitar_duration_fields = ['years', 'months', 'weeks', 'days', 'hours', 'minutes', 'seconds',
	'milliseconds', 'microseconds', 'nanoseconds']
const unitar_rounding_modes = ['ceil', 'floor', 'expand', 'trunc', 'halfCeil', 'halfFloor', 'halfExpand',
	'halfTrunc', 'halfEven']
const unitar_maximum_increments = {
	'hour':        24.0
	'minute':      60.0
	'second':      60.0
	'millisecond': 1000.0
	'microsecond': 1000.0
	'nanosecond':  1000.0
}
const unitar_instant_increments = {
	'hour':        24.0
	'minute':      1440.0
	'second':      86400.0
	'millisecond': 86400000.0
	'microsecond': 86400000000.0
	'nanosecond':  86400000000000.0
}

// The types in the order their checkers run, with their methods and the one of `Temporal.Now` that
// gives one.
const unitar_type_names = ['Instant', 'Duration', 'PlainTime', 'PlainDate', 'PlainYearMonth',
	'PlainDateTime', 'ZonedDateTime']
const unitar_now_methods = {
	'Instant':       'instant'
	'PlainTime':     'plainTimeISO'
	'PlainDate':     'plainDateISO'
	'PlainDateTime': 'plainDateTimeISO'
	'ZonedDateTime': 'zonedDateTimeISO'
}
const unitar_difference_defaults = {
	'Instant':        ['second', 'nanosecond']
	'PlainTime':      ['hour', 'nanosecond']
	'PlainDate':      ['day', 'day']
	'PlainYearMonth': ['year', 'month']
	'PlainDateTime':  ['day', 'nanosecond']
	'ZonedDateTime':  ['hour', 'nanosecond']
}

// The names of units that stand for no name: an unknown value and `undefined`.
const unitar_unknown_unit = '?unknown'
const unitar_no_unit = '?undefined'

fn unitar_has_method(typ string, method string) bool {
	return match method {
		'add', 'subtract' { true }
		'total' { typ == 'Duration' }
		'since', 'until' { typ != 'Duration' }
		'round' { typ !in ['PlainDate', 'PlainYearMonth'] }
		else { false }
	}
}

// unitar_is_source ports isTemporalSource: the node makes a `Temporal.<typ>`.
fn unitar_is_source(t &estree.EsTree, node int, typ string) bool {
	callee := unternary_node(t, node, .callee)
	if t.typ(node) == .new_expression {
		return unintl_is_temporal_member(t, callee, typ)
	}
	object := unternary_node(t, callee, .object)
	mut factories := ['from']
	if typ == 'Instant' {
		factories << ['fromEpochMilliseconds', 'fromEpochNanoseconds']
	}
	if un_is_method_call(t, node,
		methods:           factories
		minimum_arguments: 1
		maximum_arguments: if typ in ['Duration', 'Instant'] { 1 } else { 2 }
		optional_call:     false
		optional_member:   false
	) {
		return unintl_is_temporal_member(t, object, typ)
	}
	now := unitar_now_methods[typ] or { return false }
	return un_is_method_call(t, node,
		methods:           [now]
		maximum_arguments: if typ == 'Instant' { 0 } else { 1 }
		optional_call:     false
		optional_member:   false
	) && unintl_is_temporal_member(t, object, 'Now')
}

// unitar_source_hook is the isTargetNode of the checkers of the receivers.
fn unitar_source_hook(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return o.target_type_names.any(unitar_is_source(t, node, it.all_after('.')))
}

fn unitar_instant_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['Instant'])
}

fn unitar_duration_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['Duration'])
}

fn unitar_plain_time_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['PlainTime'])
}

fn unitar_plain_date_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['PlainDate'])
}

fn unitar_plain_year_month_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['PlainYearMonth'])
}

fn unitar_plain_date_time_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['PlainDateTime'])
}

fn unitar_zoned_date_time_hook(mut c Checker, typ TypeResponse) !bool {
	return c.unintl_is_temporal_type(typ, ['ZonedDateTime'])
}

fn unitar_type_hook(typ string) UnbTsTypeHook {
	match typ {
		'Instant' { return unitar_instant_hook }
		'Duration' { return unitar_duration_hook }
		'PlainTime' { return unitar_plain_time_hook }
		'PlainDate' { return unitar_plain_date_hook }
		'PlainYearMonth' { return unitar_plain_year_month_hook }
		'PlainDateTime' { return unitar_plain_date_time_hook }
		else { return unitar_zoned_date_time_hook }
	}
}

// unitar_receiver_options are the options of the checker of the receivers of the type
// (receiverCheckers).
fn unitar_receiver_options(typ string) UnbTypeOptions {
	return UnbTypeOptions{
		family:               .builtin
		check_class_heritage: false
		target_type_names:    ['Temporal.${typ}']
		target_node_hook:     unitar_source_hook
		target_type_hook:     unitar_type_hook(typ)
	}
}

// UnitarOption is an entry of getOptions: a value, its node and its property (-1 for none).
struct UnitarOption {
	value    UnintlPrimitive
	node     int
	property int = -1
}

// UnitarInteger is what getInteger gives: a safe integer or unknown.
struct UnitarInteger {
	unknown bool
	value   f64
}

fn (i UnitarInteger) is_nonzero() bool {
	return !i.unknown && i.value != 0
}

// UnitarOperation is the `operation` of getOptionsProblem; `fields` is empty for an unknown duration.
struct UnitarOperation {
	typ     string
	method  string
	options map[string]UnitarOption
	fields  []UnitarInteger
}

// UnitarProblem is a problem and its suggestion, before their fixes are merged. Without a message there is
// none.
struct UnitarProblem {
	node       int = -1
	message_id string
	data       map[string]string
mut:
	suggestion_id   string
	suggestion_data map[string]string
	fixes           []Fix
}

// UnitarFile is the file the functions of the rule look at.
struct UnitarFile {
	root   C.vt_node
	t      &estree.EsTree
	tokens &SourceTokens
}

fn (mut c Checker) lint_unicorn_no_invalid_temporal_arithmetic(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	file := UnitarFile{
		root:   root
		t:      t
		tokens: c.un_tokens(t)
	}
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		callee := unternary_node(t, node, .callee)
		if t.typ(callee) != .member_expression
			|| unternary_arguments(t, node).any(t.typ(it) == .spread_element) {
			continue
		}
		method := c.unitar_member_name(t, callee) or { continue }
		receiver := unternary_node(t, callee, .object)
		mut problem := UnitarProblem{}
		if method == 'compare' && unintl_is_temporal_member(t, receiver, 'Duration') {
			problem = c.unitar_compare_problem(file, node)
		} else {
			for typ in unitar_type_names {
				if unitar_has_method(typ, method)
					&& c.unb_is_target(t, receiver, unitar_receiver_options(typ), mut types) {
					problem = c.unitar_arithmetic_problem(file, node, typ, method)
					break
				}
			}
		}
		if problem.message_id == '' {
			continue
		}
		mut suggestions := []Suggestion{}
		if problem.suggestion_id != '' {
			_, suggestion := c.suggestion(problem.suggestion_id, problem.suggestion_data, problem.fixes)!
			suggestions << suggestion
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, problem.node)
			message_id:  problem.message_id
			data:        problem.data
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// unitar_member_name ports getPropertyName(node) of a member expression, without a scope.
fn (mut c Checker) unitar_member_name(t &estree.EsTree, member int) ?string {
	property := t.node(member, .property)?
	if unternary_flag(t, member, .computed) {
		return c.un_string_if_constant(t, property)
	}
	if t.typ(property) == .private_identifier {
		return none
	}
	return t.string_of(property, .name)
}

// unitar_properties ports getProperties: the properties of an object literal by name; none when it is not
// one, or has something else.
fn (mut c Checker) unitar_properties(t &estree.EsTree, node int) ?map[string]int {
	object := unb_unwrap_ts(t, node)
	if !un_is_type(t, object, .object_expression) {
		return none
	}
	mut properties := map[string]int{}
	for property in t.list(object, .properties) or { []int{} } {
		if t.typ(property) != .property || unternary_flag(t, property, .computed)
			|| unternary_flag(t, property, .method)
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return none
		}
		name := c.un_property_name(t, property)?
		if name == '__proto__' {
			return none
		}
		properties[name] = property
	}
	return properties
}

// unitar_options ports getOptions; none for options nothing is known of. `shorthand` is the option a
// string stands for, '' for none.
fn (mut c Checker) unitar_options(file &UnitarFile, node int, shorthand string) ?map[string]UnitarOption {
	t := file.t
	mut options := map[string]UnitarOption{}
	if properties := c.unitar_properties(t, node) {
		for name, property in properties {
			value := unternary_node(t, property, .value)
			options[name] = UnitarOption{
				value:    c.unintl_primitive(file.root, t, value)
				node:     value
				property: property
			}
		}
		return options
	}
	value := c.unintl_primitive(file.root, t, node)
	if value.is_undefined() {
		return options
	}
	if shorthand != '' && !value.unknown && value.value.kind == .string_ {
		options[shorthand] = UnitarOption{
			value: value
			node:  node
		}
		return options
	}
	return none
}

// unitar_integer ports getInteger.
fn unitar_integer(p UnintlPrimitive) UnitarInteger {
	if p.unknown || p.value.kind in [.bigint_, .symbol_] {
		return UnitarInteger{
			unknown: true
		}
	}
	if p.value.kind == .undefined_ {
		return UnitarInteger{}
	}
	return unitar_safe_integer(stv_to_number(p.value) or { math.nan() })
}

fn unitar_safe_integer(number f64) UnitarInteger {
	return if un_is_safe_integer(js_any_number(number)) {
		UnitarInteger{
			value: number
		}
	} else {
		UnitarInteger{
			unknown: true
		}
	}
}

// unitar_string_duration ports getStringDuration: the fields of an ISO 8601 duration of the usual kind,
// `/^([+\-]?)P(?:(\d+)Y)?(?:(\d+)M)?(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)(?:\.(\d{1,9}))?S)?)?$/`,
// empty for another string.
fn unitar_string_duration(text string) []UnitarInteger {
	mut i := 0
	mut sign := 1.0
	if text.len > 0 && text[0] in [`+`, `-`] {
		if text[0] == `-` {
			sign = -1.0
		}
		i++
	}
	if i >= text.len || text[i] != `P` {
		return []
	}
	i++
	mut components := []string{len: 7}
	mut fraction := ''
	mut has_time := false
	for index, designator in 'YMWDHMS' {
		if index == 4 {
			if i >= text.len || text[i] != `T` {
				break
			}
			has_time = true
			i++
		}
		mut end := i
		for end < text.len && text[end].is_digit() {
			end++
		}
		if end == i || end >= text.len {
			continue
		}
		digits := text[i..end]
		mut decimals := ''
		if designator == `S` && text[end] == `.` {
			mut last := end + 1
			for last < text.len && text[last].is_digit() {
				last++
			}
			decimals = text[end + 1..last]
			if decimals.len == 0 || decimals.len > 9 {
				continue
			}
			end = last
		}
		if end >= text.len || text[end] != designator {
			continue
		}
		components[index] = digits
		fraction = decimals
		i = end + 1
	}
	if i != text.len || components.all(it == '')
		|| (has_time && components[4..].all(it == '')) {
		return []
	}
	mut fields := []UnitarInteger{}
	for component in components {
		number := if component == '' { 0.0 } else { js_string_to_number(component) }
		field := unitar_safe_integer(number)
		if field.unknown {
			return []
		}
		fields << UnitarInteger{
			value: field.value * sign
		}
	}
	padded := fraction + '0'.repeat(9 - fraction.len)
	for start in [0, 3, 6] {
		fields << UnitarInteger{
			value: js_string_to_number(padded[start..start + 3]) * sign
		}
	}
	return fields
}

// unitar_duration ports getDuration: the fields of a duration, empty for one nothing is known of.
fn (mut c Checker) unitar_duration(file &UnitarFile, from int, mut visited map[int]bool) []UnitarInteger {
	t := file.t
	node := unb_unwrap_ts(t, from)
	if node < 0 || node in visited {
		return []
	}
	visited[node] = true
	if t.typ(node) == .identifier {
		initializer := c.un_const_initializer(file.root, t, node) or { return [] }
		// Object bindings may have been mutated: only immutable durations and strings are followed.
		if t.typ(unb_unwrap_ts(t, initializer)) == .object_expression {
			return []
		}
		return c.unitar_duration(file, initializer, mut visited)
	}
	callee := unternary_node(t, node, .callee)
	if t.typ(node) == .new_expression && unintl_is_temporal_member(t, callee, 'Duration') {
		arguments := unternary_arguments(t, node)
		if arguments.any(t.typ(it) == .spread_element) {
			return []
		}
		mut fields := []UnitarInteger{}
		for i in 0 .. unitar_duration_fields.len {
			argument := if i < arguments.len { arguments[i] } else { -1 }
			fields << unitar_integer(c.unintl_primitive(file.root, t, argument))
		}
		return fields
	}
	if un_is_method_call(t, node,
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) && unintl_is_temporal_member(t, unternary_node(t, callee, .object), 'Duration') {
		return c.unitar_duration(file, unternary_arguments(t, node)[0], mut visited)
	}
	if properties := c.unitar_properties(t, node) {
		mut fields := []UnitarInteger{}
		for name in unitar_duration_fields {
			property := properties[name] or { -1 }
			fields << unitar_integer(c.unintl_primitive(file.root, t, unternary_node(t, property, .value)))
		}
		return fields
	}
	value := c.unintl_primitive(file.root, t, node)
	return if !value.unknown && value.value.kind == .string_ {
		unitar_string_duration(stv_units_string(value.value.units))
	} else {
		[]UnitarInteger{}
	}
}

// unitar_duration_of is getDuration(node, context).
fn (mut c Checker) unitar_duration_of(file &UnitarFile, node int) []UnitarInteger {
	mut visited := map[int]bool{}
	return c.unitar_duration(file, node, mut visited)
}

// unitar_has_calendar_units ports hasCalendarUnits.
fn unitar_has_calendar_units(fields []UnitarInteger) bool {
	return fields.len > 0 && fields[..3].any(it.is_nonzero())
}

// unitar_largest_duration_unit ports getLargestDurationUnit.
fn unitar_largest_duration_unit(fields []UnitarInteger) string {
	if fields.len == 0 {
		return unitar_unknown_unit
	}
	for i, field in fields {
		if field.unknown {
			return unitar_unknown_unit
		}
		if field.value != 0 {
			return unitar_units[i]
		}
	}
	return 'nanosecond'
}

// unitar_option is `getOption(options, name)`: `undefined` for a missing one.
fn unitar_option(options map[string]UnitarOption, name string) UnintlPrimitive {
	option := options[name] or { return UnintlPrimitive{} }
	return option.value
}

// unitar_unit is `normalizeUnit(getOption(options, name))`.
fn unitar_unit(options map[string]UnitarOption, name string) string {
	value := unitar_option(options, name)
	if value.unknown {
		return unitar_unknown_unit
	}
	if value.is_undefined() {
		return unitar_no_unit
	}
	text := js_any_string_value(value.value) or { '' }
	return if text in unitar_duration_fields { text[..text.len - 1] } else { text }
}

// unitar_is_calendar_unit ports isCalendarUnit.
fn unitar_is_calendar_unit(unit string) bool {
	return unit in ['year', 'month', 'week']
}

// unitar_larger_unit ports largerUnit.
fn unitar_larger_unit(first string, second string) string {
	if first == unitar_unknown_unit || second == unitar_unknown_unit {
		return unitar_unknown_unit
	}
	return if unitar_units.index(first) < unitar_units.index(second) { first } else { second }
}

// unitar_allowed_units ports getAllowedUnits.
fn unitar_allowed_units(typ string, method string) []string {
	if typ == 'Duration' {
		return unitar_units
	}
	if typ in ['Instant', 'PlainTime'] {
		return unitar_units[4..]
	}
	if method == 'round' {
		return unitar_units[3..]
	}
	if typ == 'PlainDate' {
		return unitar_units[..4]
	}
	return if typ == 'PlainYearMonth' { unitar_units[..2] } else { unitar_units }
}

// unitar_rounding_increment ports getRoundingIncrement, none for an unknown one.
fn unitar_rounding_increment(options map[string]UnitarOption) ?f64 {
	value := unitar_option(options, 'roundingIncrement')
	if value.unknown {
		return none
	}
	if value.is_undefined() {
		return 1.0
	}
	return math.trunc(stv_to_number(value.value) or { math.nan() })
}

// unitar_individual_problem ports getIndividualOptionProblem: the message and the option, empty for no
// problem.
fn unitar_individual_problem(typ string, method string, options map[string]UnitarOption) (string, string) {
	mut keys := ['smallestUnit']
	if method == 'total' {
		keys = ['unit']
	} else if typ == 'Duration' || method != 'round' {
		keys = ['largestUnit', 'smallestUnit']
	}
	allowed := unitar_allowed_units(typ, method)
	for key in keys {
		unit := unitar_unit(options, key)
		if unit !in [unitar_no_unit, unitar_unknown_unit]
			&& !(key == 'largestUnit' && unit == 'auto') && unit !in allowed {
			return 'invalid-option', key
		}
	}
	if method == 'total' {
		return '', ''
	}
	mode := unitar_option(options, 'roundingMode')
	if !mode.is_undefined() && !mode.unknown
		&& (js_any_string_value(mode.value) or { '' }) !in unitar_rounding_modes {
		return 'invalid-option', 'roundingMode'
	}
	if increment := unitar_rounding_increment(options) {
		if math.is_nan(increment) || increment < 1 || increment > 1000000000 {
			return 'invalid-increment', 'roundingIncrement'
		}
	}
	return '', ''
}

// unitar_rounding_units ports getRoundingUnits: the smallest and the largest unit.
fn unitar_rounding_units(operation &UnitarOperation) (string, string) {
	method := operation.method
	smallest_name := if method == 'total' { 'unit' } else { 'smallestUnit' }
	mut smallest := unitar_unit(operation.options, smallest_name)
	mut largest := unitar_unit(operation.options, 'largestUnit')
	if method in ['since', 'until'] {
		defaults := unitar_difference_defaults[operation.typ] or { return smallest, largest }
		if smallest == unitar_no_unit {
			smallest = defaults[1]
		}
		if largest in [unitar_no_unit, 'auto'] {
			largest = unitar_larger_unit(defaults[0], smallest)
		}
	} else if operation.typ == 'Duration' && method == 'round' {
		if smallest == unitar_no_unit {
			smallest = 'nanosecond'
		}
		if largest in [unitar_no_unit, 'auto'] {
			largest = unitar_larger_unit(unitar_largest_duration_unit(operation.fields), smallest)
		}
	}
	return smallest, largest
}

// unitar_is_invalid_increment ports isInvalidRoundingIncrement.
fn unitar_is_invalid_increment(typ string, method string, options map[string]UnitarOption, smallest string, largest string) bool {
	increment := unitar_rounding_increment(options) or { return false }
	if method == 'total' || smallest == unitar_unknown_unit {
		return false
	}
	mut maximum := unitar_maximum_increments[smallest] or { 0.0 }
	mut inclusive := false
	if typ == 'Instant' && method == 'round' {
		maximum = unitar_instant_increments[smallest] or { 0.0 }
		inclusive = true
	} else if method == 'round' && typ != 'Duration' && smallest == 'day' {
		maximum = 1
		inclusive = true
	}
	if maximum != 0 && (increment > maximum || (!inclusive && increment == maximum)
		|| math.fmod(maximum, increment) != 0) {
		return true
	}
	return typ == 'Duration' && method == 'round' && smallest in unitar_units[..4] && increment > 1
		&& largest != unitar_unknown_unit && largest != smallest
}

// unitar_required_unit ports getRequiredUnit, '' for none.
fn unitar_required_unit(typ string, method string, options map[string]UnitarOption) string {
	if method == 'total' && unitar_option(options, 'unit').is_undefined() {
		return '`unit`'
	}
	if method == 'round' && unitar_option(options, 'smallestUnit').is_undefined() {
		if typ != 'Duration' {
			return '`smallestUnit`'
		}
		if unitar_option(options, 'largestUnit').is_undefined() {
			return '`smallestUnit` or `largestUnit`'
		}
	}
	return ''
}

// unitar_options_problem ports getOptionsProblem.
fn unitar_options_problem(t &estree.EsTree, node int, operation &UnitarOperation) UnitarProblem {
	typ, method := operation.typ, operation.method
	options := operation.options.clone()
	property := unternary_node(t, unternary_node(t, node, .callee), .property)
	data := {
		'type':   typ
		'method': method
	}
	message_id, option := unitar_individual_problem(typ, method, options)
	if message_id != '' {
		return unitar_option_problem(options, option, property, message_id, data)
	}
	required := unitar_required_unit(typ, method, options)
	if required != '' {
		return UnitarProblem{
			node:       property
			message_id: 'missing-unit'
			data:       {
				'type':     typ
				'method':   method
				'required': required
			}
		}
	}
	smallest, largest := unitar_rounding_units(operation)
	is_duration_round := typ == 'Duration' && method == 'round'
	if (method in ['since', 'until'] || is_duration_round) && largest != unitar_unknown_unit
		&& smallest != unitar_unknown_unit
		&& unitar_units.index(largest) > unitar_units.index(smallest) {
		return unitar_option_problem(options, 'largestUnit', property, 'unit-order', data)
	}
	if unitar_is_invalid_increment(typ, method, options, smallest, largest) {
		return unitar_option_problem(options, 'roundingIncrement', property, 'invalid-increment', data)
	}
	if typ == 'Duration' && unitar_option(options, 'relativeTo').is_undefined()
		&& (unitar_has_calendar_units(operation.fields) || unitar_is_calendar_unit(smallest)
			|| (is_duration_round && unitar_is_calendar_unit(largest))) {
		return unitar_option_problem(options, 'relativeTo', property, 'relative-to', data)
	}
	return UnitarProblem{}
}

// unitar_option_problem is a problem of an option, at its value or, without one, at the method.
fn unitar_option_problem(options map[string]UnitarOption, option string, property int, message_id string, data map[string]string) UnitarProblem {
	given := options[option] or {
		UnitarOption{
			node: property
		}
	}
	mut all := data.clone()
	all['option'] = option
	return UnitarProblem{
		node:       given.node
		message_id: message_id
		data:       all
	}
}

// unitar_suggest_unit_key ports getUnitKeySuggestion, for a problem of a missing unit.
fn unitar_suggest_unit_key(t &estree.EsTree, node int, operation &UnitarOperation, mut problem UnitarProblem) {
	expected, actual := if operation.method == 'total' {
		'unit', 'smallestUnit'
	} else {
		'smallestUnit', 'unit'
	}
	option := operation.options[actual] or { return }
	if option.property < 0 || expected in operation.options || option.value.unknown
		|| option.value.is_undefined() {
		return
	}
	mut corrected := operation.options.clone()
	corrected[expected] = option
	other := unitar_options_problem(t, node, UnitarOperation{
		typ:     operation.typ
		method:  operation.method
		options: corrected
		fields:  operation.fields
	})
	if other.message_id != '' {
		return
	}
	key := unternary_node(t, option.property, .key)
	text := if unternary_flag(t, option.property, .shorthand) {
		'${expected}: ${actual}'
	} else {
		expected
	}
	problem.suggestion_id = 'correct-unit-key'
	problem.suggestion_data = {
		'expected': expected
		'actual':   actual
	}
	problem.fixes = [fix_replace_range(t.nodes[key].start, t.nodes[key].end, text)]
}

// unitar_suggest_elapsed_days ports getElapsedDaysSuggestion.
fn (mut c Checker) unitar_suggest_elapsed_days(file &UnitarFile, from int, mut problem UnitarProblem) {
	t := file.t
	argument := unb_unwrap_ts(t, from)
	properties := c.unitar_properties(t, argument) or { return }
	property := properties['days'] or { return }
	value := unternary_node(t, property, .value)
	days := unitar_integer(c.unintl_primitive(file.root, t, value))
	if (t.list(argument, .properties) or { []int{} }).len != 1 || !days.is_nonzero()
		|| unitar_safe_integer(days.value * 24).unknown
		|| file.tokens.comments_inside(t.nodes[value].start, t.nodes[value].end).len > 0 {
		return
	}
	hours := js_number_to_string(days.value * 24)
	problem.suggestion_id = 'elapsed-days'
	if unternary_flag(t, property, .shorthand) {
		problem.fixes = [
			fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'hours: ${hours}'),
		]
		return
	}
	key := unternary_node(t, property, .key)
	problem.fixes = [
		fix_replace_range(t.nodes[key].start, t.nodes[key].end, 'hours'),
		fix_replace_range(t.nodes[value].start, t.nodes[value].end, hours),
	]
}

// unitar_field_node is the value of a field of the duration given as an object literal, or the argument
// (`getProperties(argument)?.get(field)?.value ?? argument`).
fn (mut c Checker) unitar_field_node(t &estree.EsTree, argument int, index int) int {
	if index < 0 {
		return argument
	}
	properties := c.unitar_properties(t, argument) or { return argument }
	property := properties[unitar_duration_fields[index]] or { return argument }
	return unternary_node(t, property, .value)
}

// unitar_calendar_addition_problem ports getCalendarAdditionProblem.
fn (mut c Checker) unitar_calendar_addition_problem(file &UnitarFile, node int, typ string, method string) UnitarProblem {
	if typ == 'PlainTime' {
		return UnitarProblem{}
	}
	t := file.t
	arguments := unternary_arguments(t, node)
	options_node := if arguments.len > 1 { arguments[1] } else { -1 }
	if options := c.unitar_options(file, options_node, '') {
		overflow := unitar_option(options, 'overflow')
		if !overflow.is_undefined() && !overflow.unknown
			&& (js_any_string_value(overflow.value) or { '' }) !in ['constrain', 'reject'] {
			return unitar_option_problem(options, 'overflow', -1, 'invalid-option', {
				'type':   typ
				'method': method
			})
		}
	}
	if typ != 'PlainYearMonth' {
		return UnitarProblem{}
	}
	for i, field in c.unitar_duration_of(file, arguments[0]) {
		if i >= 2 && field.is_nonzero() {
			return UnitarProblem{
				node:       c.unitar_field_node(t, arguments[0], i)
				message_id: 'year-month-unit'
				data:       {
					'method': method
				}
			}
		}
	}
	return UnitarProblem{}
}

// unitar_addition_problem ports getAdditionProblem.
fn (mut c Checker) unitar_addition_problem(file &UnitarFile, node int, typ string, method string) UnitarProblem {
	t := file.t
	arguments := unternary_arguments(t, node)
	if arguments.len == 0 {
		return UnitarProblem{}
	}
	if typ !in ['Instant', 'Duration'] {
		return c.unitar_calendar_addition_problem(file, node, typ, method)
	}
	callee := unternary_node(t, node, .callee)
	mut forbidden := -1
	forbidden_fields := if typ == 'Instant' { 4 } else { 3 }
	for i, field in c.unitar_duration_of(file, arguments[0]) {
		if i < forbidden_fields && field.is_nonzero() {
			forbidden = i
			break
		}
	}
	if forbidden < 0 && (typ == 'Instant' || !unitar_has_calendar_units(c.unitar_duration_of(file,
		unternary_node(t, callee, .object)))) {
		return UnitarProblem{}
	}
	mut problem := UnitarProblem{
		node:       if forbidden < 0 {
			unternary_node(t, callee, .property)
		} else {
			c.unitar_field_node(t, arguments[0], forbidden)
		}
		message_id: if typ == 'Instant' {
			'instant-calendar-unit'
		} else {
			'duration-calendar-unit'
		}
		data:       {
			'method': method
		}
	}
	if typ == 'Instant' {
		c.unitar_suggest_elapsed_days(file, arguments[0], mut problem)
	}
	return problem
}

// unitar_arithmetic_problem ports getArithmeticProblem.
fn (mut c Checker) unitar_arithmetic_problem(file &UnitarFile, node int, typ string, method string) UnitarProblem {
	if method in ['add', 'subtract'] {
		return c.unitar_addition_problem(file, node, typ, method)
	}
	t := file.t
	arguments := unternary_arguments(t, node)
	index := if method in ['since', 'until'] { 1 } else { 0 }
	shorthand := match method {
		'since', 'until' { '' }
		'total' { 'unit' }
		else { 'smallestUnit' }
	}
	options_node := if index < arguments.len { arguments[index] } else { -1 }
	options := c.unitar_options(file, options_node, shorthand) or { return UnitarProblem{} }
	operation := UnitarOperation{
		typ:     typ
		method:  method
		options: options
		fields:  if typ == 'Duration' {
			c.unitar_duration_of(file, unternary_node(t, unternary_node(t, node, .callee), .object))
		} else {
			[]UnitarInteger{}
		}
	}
	mut problem := unitar_options_problem(t, node, operation)
	if problem.message_id == 'missing-unit' {
		unitar_suggest_unit_key(t, node, operation, mut problem)
	}
	return problem
}

// unitar_compare_problem ports getCompareProblem.
fn (mut c Checker) unitar_compare_problem(file &UnitarFile, node int) UnitarProblem {
	t := file.t
	arguments := unternary_arguments(t, node)
	if arguments.len < 2 {
		return UnitarProblem{}
	}
	options_node := if arguments.len > 2 { arguments[2] } else { -1 }
	options := c.unitar_options(file, options_node, '') or { return UnitarProblem{} }
	if !unitar_option(options, 'relativeTo').is_undefined() {
		return UnitarProblem{}
	}
	first := c.unitar_duration_of(file, arguments[0])
	second := c.unitar_duration_of(file, arguments[1])
	if first.len == 0 || second.len == 0 || first.any(it.unknown) || second.any(it.unknown)
		|| (!unitar_has_calendar_units(first) && !unitar_has_calendar_units(second)) {
		return UnitarProblem{}
	}
	for i, field in first {
		if field.value != second[i].value {
			return unitar_option_problem(options, 'relativeTo', unternary_node(t, unternary_node(t,
				node, .callee), .property), 'relative-to', {
				'method': 'compare'
			})
		}
	}
	return UnitarProblem{}
}
