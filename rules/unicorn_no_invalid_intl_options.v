module rules

import estree
import math
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-invalid-intl-options` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion. The tables are those of the specification (ECMA-402), not of the data
// of an engine.

const uniio_messages = {
	'unknown':     '`{{option}}` is not a recognized {{api}} option.'
	'invalid':     '`{{option}}` must be {{expected}}.'
	'required':    'The `{{required}}` option is required {{reason}}.'
	'conflicting': '`{{option}}` {{reason}}.'
	'ignored':     '`{{option}}` is ignored {{reason}}.'
	'rename':      'Rename `{{option}}` to `{{replacement}}`.'
}

// UniioKind is what an option takes: `Boolean`, `String`, one of a list, a number, or a text of a form.
enum UniioKind {
	boolean_
	string_
	one_of
	numeric
	unicode_type
	first_day_of_week
	language
	script
	region
	variants
	currency
	unit
}

struct UniioDefinition {
	kind    UniioKind
	values  []string
	minimum int
	maximum int
}

const uniio_text_styles = ['long', 'short', 'narrow']
const uniio_numeric_styles = ['numeric', '2-digit']
const uniio_date_styles = ['full', 'long', 'medium', 'short']
const uniio_date_components = ['weekday', 'era', 'year', 'month', 'day', 'dayPeriod', 'hour', 'minute',
	'second', 'fractionalSecondDigits', 'timeZoneName']
const uniio_rounding_increments = [1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000, 2500,
	5000]
const uniio_fraction_options = ['minimumFractionDigits', 'maximumFractionDigits']
const uniio_significant_options = ['minimumSignificantDigits', 'maximumSignificantDigits']
const uniio_duration_units = ['years', 'months', 'weeks', 'days', 'hours', 'minutes', 'seconds',
	'milliseconds', 'microseconds', 'nanoseconds']
const uniio_units = ['acre', 'bit', 'byte', 'celsius', 'centimeter', 'day', 'degree', 'fahrenheit',
	'fluid-ounce', 'foot', 'gallon', 'gigabit', 'gigabyte', 'gram', 'hectare', 'hour', 'inch',
	'kilobit', 'kilobyte', 'kilogram', 'kilometer', 'liter', 'megabit', 'megabyte', 'meter',
	'microsecond', 'mile', 'mile-scandinavian', 'milliliter', 'millimeter', 'millisecond', 'minute',
	'month', 'nanosecond', 'ounce', 'percent', 'petabyte', 'pound', 'second', 'stone', 'terabit',
	'terabyte', 'week', 'yard', 'year']
const uniio_constructors = ['Collator', 'DateTimeFormat', 'DisplayNames', 'DurationFormat', 'ListFormat',
	'Locale', 'NumberFormat', 'PluralRules', 'RelativeTimeFormat', 'Segmenter']
const uniio_locale_methods = ['localeCompare', 'toLocaleString', 'toLocaleDateString',
	'toLocaleTimeString']

// The text that stands for the symbol `unknown` in the values that are texts.
const uniio_unknown = '?unknown'

fn uniio_one_of(values ...string) UniioDefinition {
	return UniioDefinition{
		kind:   .one_of
		values: values
	}
}

fn uniio_list(values []string) UniioDefinition {
	return UniioDefinition{
		kind:   .one_of
		values: values
	}
}

fn uniio_numeric(minimum int, maximum int) UniioDefinition {
	return UniioDefinition{
		kind:    .numeric
		minimum: minimum
		maximum: maximum
	}
}

fn uniio_of(kind UniioKind) UniioDefinition {
	return UniioDefinition{
		kind: kind
	}
}

// uniio_add_digit_options adds digitOptions.
fn uniio_add_digit_options(mut definitions map[string]UniioDefinition) {
	definitions['minimumIntegerDigits'] = uniio_numeric(1, 21)
	definitions['minimumFractionDigits'] = uniio_numeric(0, 100)
	definitions['maximumFractionDigits'] = uniio_numeric(0, 100)
	definitions['minimumSignificantDigits'] = uniio_numeric(1, 21)
	definitions['maximumSignificantDigits'] = uniio_numeric(1, 21)
	definitions['roundingIncrement'] = uniio_numeric(1, 5000)
	definitions['roundingMode'] = uniio_one_of('ceil', 'floor', 'expand', 'trunc', 'halfCeil',
		'halfFloor', 'halfExpand', 'halfTrunc', 'halfEven')
	definitions['roundingPriority'] = uniio_one_of('auto', 'morePrecision', 'lessPrecision')
	definitions['trailingZeroDisplay'] = uniio_one_of('auto', 'stripIfInteger')
	definitions['notation'] = uniio_one_of('standard', 'scientific', 'engineering', 'compact')
	definitions['compactDisplay'] = uniio_one_of('short', 'long')
}

// uniio_definitions are the options of a constructor (optionsByConstructor), or of
// `supportedLocalesOf`.
fn uniio_definitions(constructor string) map[string]UniioDefinition {
	mut definitions := map[string]UniioDefinition{}
	styles := uniio_list(uniio_text_styles)
	numeric_styles := uniio_list(uniio_numeric_styles)
	if constructor != 'Locale' {
		definitions['localeMatcher'] = uniio_one_of('lookup', 'best fit')
	}
	match constructor {
		'Collator' {
			definitions['usage'] = uniio_one_of('sort', 'search')
			definitions['collation'] = uniio_of(.unicode_type)
			definitions['numeric'] = uniio_of(.boolean_)
			definitions['caseFirst'] = uniio_one_of('upper', 'lower', 'false')
			definitions['sensitivity'] = uniio_one_of('base', 'accent', 'case', 'variant')
			definitions['ignorePunctuation'] = uniio_of(.boolean_)
		}
		'DateTimeFormat' {
			definitions['calendar'] = uniio_of(.unicode_type)
			definitions['numberingSystem'] = uniio_of(.unicode_type)
			definitions['hour12'] = uniio_of(.boolean_)
			definitions['hourCycle'] = uniio_one_of('h11', 'h12', 'h23', 'h24')
			definitions['timeZone'] = uniio_of(.string_)
			for name in ['weekday', 'era', 'dayPeriod'] {
				definitions[name] = styles
			}
			for name in ['year', 'day', 'hour', 'minute', 'second'] {
				definitions[name] = numeric_styles
			}
			definitions['month'] = uniio_one_of('numeric', '2-digit', 'long', 'short', 'narrow')
			definitions['fractionalSecondDigits'] = uniio_numeric(1, 3)
			definitions['timeZoneName'] = uniio_one_of('short', 'long', 'shortOffset', 'longOffset',
				'shortGeneric', 'longGeneric')
			definitions['formatMatcher'] = uniio_one_of('basic', 'best fit')
			definitions['dateStyle'] = uniio_list(uniio_date_styles)
			definitions['timeStyle'] = uniio_list(uniio_date_styles)
		}
		'DisplayNames' {
			definitions['style'] = styles
			definitions['type'] = uniio_one_of('language', 'region', 'script', 'currency', 'calendar',
				'dateTimeField')
			definitions['fallback'] = uniio_one_of('code', 'none')
			definitions['languageDisplay'] = uniio_one_of('dialect', 'standard')
		}
		'DurationFormat' {
			definitions['numberingSystem'] = uniio_of(.unicode_type)
			definitions['style'] = uniio_one_of('long', 'short', 'narrow', 'digital')
			for i, unit in uniio_duration_units {
				definitions[unit] = if i < 4 {
					styles
				} else if i < 7 {
					uniio_one_of('long', 'short', 'narrow', 'numeric', '2-digit')
				} else {
					uniio_one_of('long', 'short', 'narrow', 'numeric')
				}
				definitions['${unit}Display'] = uniio_one_of('auto', 'always')
			}
			definitions['fractionalDigits'] = uniio_numeric(0, 9)
		}
		'ListFormat' {
			definitions['type'] = uniio_one_of('conjunction', 'disjunction', 'unit')
			definitions['style'] = styles
		}
		'Locale' {
			definitions['language'] = uniio_of(.language)
			definitions['script'] = uniio_of(.script)
			definitions['region'] = uniio_of(.region)
			definitions['variants'] = uniio_of(.variants)
			definitions['calendar'] = uniio_of(.unicode_type)
			definitions['collation'] = uniio_of(.unicode_type)
			definitions['firstDayOfWeek'] = uniio_of(.first_day_of_week)
			definitions['hourCycle'] = uniio_one_of('h11', 'h12', 'h23', 'h24')
			definitions['caseFirst'] = uniio_one_of('upper', 'lower', 'false')
			definitions['numeric'] = uniio_of(.boolean_)
			definitions['numberingSystem'] = uniio_of(.unicode_type)
		}
		'NumberFormat' {
			definitions['numberingSystem'] = uniio_of(.unicode_type)
			definitions['style'] = uniio_one_of('decimal', 'percent', 'currency', 'unit')
			definitions['currency'] = uniio_of(.currency)
			definitions['currencyDisplay'] = uniio_one_of('code', 'symbol', 'narrowSymbol', 'name')
			definitions['currencySign'] = uniio_one_of('standard', 'accounting')
			definitions['unit'] = uniio_of(.unit)
			definitions['unitDisplay'] = uniio_one_of('short', 'narrow', 'long')
			uniio_add_digit_options(mut definitions)
			definitions['useGrouping'] = uniio_one_of('min2', 'auto', 'always', 'true', 'false')
			definitions['signDisplay'] = uniio_one_of('auto', 'never', 'always', 'exceptZero',
				'negative')
		}
		'PluralRules' {
			definitions['type'] = uniio_one_of('cardinal', 'ordinal')
			uniio_add_digit_options(mut definitions)
		}
		'RelativeTimeFormat' {
			definitions['numberingSystem'] = uniio_of(.unicode_type)
			definitions['style'] = styles
			definitions['numeric'] = uniio_one_of('always', 'auto')
		}
		'Segmenter' {
			definitions['granularity'] = uniio_one_of('grapheme', 'word', 'sentence')
		}
		else {}
	}
	return definitions
}

// ---- the forms of the texts

fn uniio_all_letters(text string) bool {
	return text.bytes().all(it.is_letter())
}

fn uniio_all_alnum(text string) bool {
	return text.bytes().all(it.is_alnum())
}

// uniio_is_unicode_type is `/^[\da-z]{3,8}(?:-[\da-z]{3,8})*$/i`.
fn uniio_is_unicode_type(text string) bool {
	return text.split('-').all(it.len >= 3 && it.len <= 8 && uniio_all_alnum(it))
}

// uniio_is_variants ports isVariants.
fn uniio_is_variants(text string) bool {
	parts := text.split('-')
	mut seen := map[string]bool{}
	for part in parts {
		if !uniio_all_alnum(part)
			|| !((part.len >= 5 && part.len <= 8) || (part.len == 4 && part[0].is_digit())) {
			return false
		}
		seen[part.to_lower()] = true
	}
	return seen.len == parts.len
}

// uniio_is_unit ports isUnit.
fn uniio_is_unit(text string) bool {
	if text in uniio_units {
		return true
	}
	parts := text.split('-per-')
	return parts.len == 2 && parts.all(it in uniio_units)
}

// uniio_is_well_formed: the text has the form the definition asks for.
fn uniio_is_well_formed(kind UniioKind, text string) bool {
	return match kind {
		.unicode_type {
			uniio_is_unicode_type(text)
		}
		.first_day_of_week {
			(text.len == 1 && text[0] >= `0` && text[0] <= `7`) || uniio_is_unicode_type(text)
		}
		.language {
			text.len >= 2 && text.len <= 8 && text.len != 4 && uniio_all_letters(text)
		}
		.script {
			text.len == 4 && uniio_all_letters(text)
		}
		.region {
			(text.len == 2 && uniio_all_letters(text))
				|| (text.len == 3 && text.bytes().all(it.is_digit()))
		}
		.variants {
			uniio_is_variants(text)
		}
		.currency {
			text.len == 3 && uniio_all_letters(text)
		}
		.unit {
			uniio_is_unit(text)
		}
		else {
			true
		}
	}
}

// uniio_normalized_value ports getNormalizedValue: the value, or what was expected ('' when it is
// right).
fn uniio_normalized_value(value JsAny, definition UniioDefinition, name string) (JsAny, string) {
	if value.kind == .undefined_ {
		return value, ''
	}
	if definition.kind == .boolean_ {
		return js_any_bool(stv_to_boolean(value)), ''
	}
	if definition.kind == .numeric {
		// getNumericOptionValue
		number := stv_to_number(value) or { math.nan() }
		if math.is_nan(number) || number < definition.minimum || number > definition.maximum {
			return value, 'a number between ${definition.minimum} and ${definition.maximum}'
		}
		integer := math.floor(number)
		if name == 'roundingIncrement' && int(integer) !in uniio_rounding_increments {
			increments := uniio_rounding_increments.map(it.str())
			return value, 'one of ${increments.join(', ')}'
		}
		return js_any_number(integer), ''
	}
	if name == 'useGrouping'
		&& ((value.kind == .boolean_ && value.boolean) || !stv_to_boolean(value)) {
		return js_any_bool(stv_to_boolean(value)), ''
	}
	if value.kind == .symbol_ {
		return value, 'convertible to a string'
	}
	text := js_any_string_value(value) or { '' }
	if definition.kind == .one_of {
		if text in definition.values {
			return js_any_text(text), ''
		}
		quoted := definition.values.map('"' + it + '"')
		return value, 'one of ${quoted.join(', ')}'
	}
	if !uniio_is_well_formed(definition.kind, text) {
		return value, 'a well-formed identifier'
	}
	return js_any_text(text), ''
}

// ---- the options of a call

// UniioProblem is a problem of an option, before its suggestion is made.
struct UniioProblem {
	name       string
	message_id string
	data       map[string]string
}

// UniioOptions is an options object while it is checked. `problems` has one for each option, the first
// one, in the order they were found.
struct UniioOptions {
	api         string
	definitions map[string]UniioDefinition
mut:
	values   map[string]UnintlPrimitive
	problems []UniioProblem
}

// UniioUsage is a value of getDigitUsage: true, false or unknown.
enum UniioUsage {
	no
	yes
	unknown
}

fn (mut o UniioOptions) add(name string, message_id string, data map[string]string) {
	if o.problems.any(it.name == name) {
		return
	}
	mut all := data.clone()
	all['option'] = name
	all['api'] = o.api
	o.problems << UniioProblem{
		name:       name
		message_id: message_id
		data:       all
	}
}

fn (mut o UniioOptions) add_reason(name string, message_id string, reason string) {
	o.add(name, message_id, {
		'reason': reason
	})
}

// value is `values.get(name)`.
fn (o &UniioOptions) value(name string) UnintlPrimitive {
	return o.values[name] or { UnintlPrimitive{} }
}

// text is getOptionValue of an option whose values are texts.
fn (o &UniioOptions) text(name string, fallback string) string {
	value := o.value(name)
	if value.unknown {
		return uniio_unknown
	}
	if value.value.kind == .undefined_ {
		return fallback
	}
	return js_any_string_value(value.value) or { '' }
}

fn (o &UniioOptions) is_defined(name string) bool {
	value := o.value(name)
	return !value.unknown && value.value.kind != .undefined_
}

// number is the value of an option that has a number.
fn (o &UniioOptions) number(name string) ?f64 {
	value := o.value(name)
	if value.unknown || value.value.kind != .number_ {
		return none
	}
	return value.value.number
}

// validate: a value that is not valid is a problem, and unknown from then on.
fn (mut o UniioOptions) validate(name string) {
	given := o.values[name] or { return }
	definition := o.definitions[name] or { return }
	if given.unknown {
		return
	}
	value, expected := uniio_normalized_value(given.value, definition, name)
	if expected == '' {
		o.values[name] = UnintlPrimitive{
			value: value
		}
		return
	}
	o.add(name, 'invalid', {
		'expected': expected
	})
	o.values[name] = unintl_unknown
}

// digit_usage ports getDigitUsage: whether the fraction and the significant digits count.
fn (o &UniioOptions) digit_usage() (UniioUsage, UniioUsage) {
	priority := o.text('roundingPriority', 'auto')
	if priority == uniio_unknown {
		return UniioUsage.unknown, UniioUsage.unknown
	}
	if priority != 'auto' {
		return UniioUsage.yes, UniioUsage.yes
	}
	has_significant := uniio_significant_options.any(o.is_defined(it))
	if !has_significant && uniio_significant_options.any(o.value(it).unknown) {
		return UniioUsage.unknown, UniioUsage.unknown
	}
	if has_significant {
		return UniioUsage.no, UniioUsage.yes
	}
	if uniio_fraction_options.any(o.is_defined(it)) {
		return UniioUsage.yes, UniioUsage.no
	}
	notation := o.text('notation', 'standard')
	if notation == uniio_unknown
		|| (notation == 'compact' && uniio_fraction_options.any(o.value(it).unknown)) {
		return UniioUsage.unknown, UniioUsage.no
	}
	fraction := if notation == 'compact' { UniioUsage.no } else { UniioUsage.yes }
	return fraction, UniioUsage.no
}

// validate_digit_options ports validateDigitOptions.
fn (mut o UniioOptions) validate_digit_options() {
	_, significant := o.digit_usage()
	if significant == .yes {
		for name in uniio_significant_options {
			o.validate(name)
		}
	}
	fraction, _ := o.digit_usage()
	if fraction == .yes {
		for name in uniio_fraction_options {
			o.validate(name)
		}
	}
}

// rounding_increment_conflict ports getRoundingIncrementConflictReason, '' for none.
fn (o &UniioOptions) rounding_increment_conflict(fraction UniioUsage, significant UniioUsage) string {
	increment := o.number('roundingIncrement') or { return '' }
	if increment == 1 {
		return ''
	}
	priority := o.text('roundingPriority', 'auto')
	if priority !in [uniio_unknown, 'auto'] {
		return 'requires `roundingPriority` to be "auto"'
	}
	if significant == .yes {
		return 'cannot be combined with significant-digit rounding'
	}
	if fraction == .no {
		return 'requires fraction-digit rounding instead of the default compact rounding'
	}
	if fraction == .yes {
		minimum := o.number(uniio_fraction_options[0]) or { return '' }
		maximum := o.number(uniio_fraction_options[1]) or { return '' }
		if minimum != maximum {
			return 'requires equal `minimumFractionDigits` and `maximumFractionDigits`'
		}
	}
	return ''
}

// validate_digit_range is the check of a minimum and a maximum of validateDigitCombinations.
fn (mut o UniioOptions) validate_digit_range(range []string, usage UniioUsage) {
	if usage != .yes {
		return
	}
	minimum := o.number(range[0]) or { return }
	maximum := o.number(range[1]) or { return }
	if minimum > maximum {
		o.add_reason(range[1], 'conflicting', 'must be greater than or equal to `${range[0]}`')
	}
}

// validate_digit_combinations ports validateDigitCombinations.
fn (mut o UniioOptions) validate_digit_combinations() {
	fraction, significant := o.digit_usage()
	o.validate_digit_range(uniio_fraction_options, fraction)
	o.validate_digit_range(uniio_significant_options, significant)
	conflict := o.rounding_increment_conflict(fraction, significant)
	if conflict != '' {
		o.add_reason('roundingIncrement', 'conflicting', conflict)
	}
	if significant == .yes && o.text('roundingPriority', 'auto') == 'auto' {
		for name in uniio_fraction_options {
			if o.is_defined(name) {
				o.add_reason(name, 'ignored', 'when significant-digit rounding takes precedence')
			}
		}
	}
	if o.text('notation', 'standard') !in [uniio_unknown, 'compact'] && o.is_defined('compactDisplay') {
		o.add_reason('compactDisplay', 'ignored', 'unless `notation` is "compact"')
	}
}

// validate_duration ports validateDurationOptions.
fn (mut o UniioOptions) validate_duration() {
	base_style := o.text('style', 'short')
	mut previous := ''
	for i, unit in uniio_duration_units {
		if i < 4 {
			continue
		}
		mut style := o.text(unit, '')
		if o.value(unit).is_undefined() {
			style = if base_style == 'digital' || previous in ['numeric', '2-digit', 'fractional'] {
				'numeric'
			} else if base_style == uniio_unknown || previous == uniio_unknown {
				uniio_unknown
			} else {
				base_style
			}
		}
		if style == 'numeric' && i >= 7 {
			style = 'fractional'
		}
		needs_fractional := previous == 'fractional' && style != 'fractional'
		needs_numeric := previous in uniio_numeric_styles
			&& style !in ['numeric', '2-digit', 'fractional']
		if style != uniio_unknown && previous != uniio_unknown && (needs_fractional || needs_numeric) {
			o.add_reason(unit, 'conflicting', 'must continue the preceding numeric or fractional unit style')
		}
		if style == 'fractional' && o.text('${unit}Display', '') == 'always' {
			o.add_reason('${unit}Display', 'conflicting', 'cannot be "always" for a fractional unit')
		}
		previous = style
	}
}

// validate_number_format ports validateNumberFormatOptions.
fn (mut o UniioOptions) validate_number_format() {
	style := o.text('style', 'decimal')
	for required in ['currency', 'unit'] {
		if style == required && o.value(required).is_undefined() {
			o.add('style', 'required', {
				'required': required
				'reason':   'when `style` is "${style}"'
			})
		}
		if style in [uniio_unknown, required] {
			continue
		}
		companions := if required == 'currency' {
			['currency', 'currencyDisplay', 'currencySign']
		} else {
			['unit', 'unitDisplay']
		}
		for name in companions {
			if o.is_defined(name) {
				o.add_reason(name, 'ignored', 'unless `style` is "${required}"')
			}
		}
	}
}

// validate_display_names ports validateDisplayNamesOptions.
fn (mut o UniioOptions) validate_display_names() {
	if o.value('type').is_undefined() {
		o.add('type', 'required', {
			'required': 'type'
			'reason':   'for Intl.DisplayNames'
		})
	} else if o.text('type', '') !in [uniio_unknown, 'language'] && o.is_defined('languageDisplay') {
		o.add_reason('languageDisplay', 'ignored', 'unless `type` is "language"')
	}
}

// validate_date_time ports validateDateTimeOptions.
fn (mut o UniioOptions) validate_date_time() {
	method := o.api.all_after_last('.')
	if method == 'toLocaleDateString' && o.is_defined('timeStyle') {
		o.add_reason('timeStyle', 'conflicting', 'cannot be used with `${method}()`')
	}
	if method == 'toLocaleTimeString' && o.is_defined('dateStyle') {
		o.add_reason('dateStyle', 'conflicting', 'cannot be used with `${method}()`')
	}
	styles := ['dateStyle', 'timeStyle'].filter(o.is_defined(it))
	if styles.len > 0 {
		for name in uniio_date_components {
			if o.is_defined(name) {
				o.add_reason(name, 'conflicting', 'cannot be combined with `${styles[0]}`')
			}
		}
		if o.is_defined('formatMatcher') {
			o.add_reason('formatMatcher', 'ignored', 'when `dateStyle` or `timeStyle` is used')
		}
	}
	if o.is_defined('hour12') && o.is_defined('hourCycle') {
		o.add_reason('hourCycle', 'ignored', 'when `hour12` is provided')
	}
}

// ---- the names of the options

// uniio_is_similar_name ports isSimilarOptionName: one edit, or two neighbours in the other order.
fn uniio_is_similar_name(first string, second string) bool {
	left := utf16_units(unweb_js_lower(first))
	right := utf16_units(unweb_js_lower(second))
	if left == right {
		return true
	}
	if left.len > right.len + 1 || right.len > left.len + 1 {
		return false
	}
	mut i := 0
	for i < left.len && i < right.len && left[i] == right[i] {
		i++
	}
	if left.len == right.len {
		return left[i + 1..] == right[i + 1..]
			|| (i + 1 < left.len && left[i] == right[i + 1] && left[i + 1] == right[i]
				&& left[i + 2..] == right[i + 2..])
	}
	return if left.len > right.len {
		left[i + 1..] == right[i..]
	} else {
		left[i..] == right[i + 1..]
	}
}

// uniio_static_name ports getStaticPropertyName of the rule: the name of a property or a member; a
// computed one is a constant primitive.
fn (mut c Checker) uniio_static_name(root C.vt_node, t &estree.EsTree, node int) ?string {
	is_member := t.typ(node) == .member_expression
	key := t.node(node, if is_member { estree.Key.property } else { estree.Key.key })?
	if unternary_flag(t, node, .computed) {
		value := c.unintl_primitive(root, t, key)
		if value.unknown || value.value.kind == .symbol_ {
			return none
		}
		return js_any_string_value(value.value)
	}
	if !is_member {
		return c.un_property_name(t, node)
	}
	if t.typ(key) == .private_identifier {
		return none
	}
	return t.string_of(key, .name)
}

// uniio_properties ports getProperties: the properties of the object by name; none when a name is not
// known, or comes twice, or the object has something else.
fn (mut c Checker) uniio_properties(root C.vt_node, t &estree.EsTree, object int) ?map[string]int {
	mut properties := map[string]int{}
	for property in t.list(object, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.string_of(property, .kind) or { '' }) != 'init'
			|| unternary_flag(t, property, .method) {
			return none
		}
		name := c.uniio_static_name(root, t, property)?
		if name in properties || (name == '__proto__' && !unternary_flag(t, property, .computed)
			&& !unternary_flag(t, property, .shorthand)) {
			return none
		}
		properties[name] = property
	}
	return properties
}

// uniio_rename_suggestion ports getRenameSuggestion (one suggestion or none).
fn (c &Checker) uniio_rename_suggestion(t &estree.EsTree, tokens &SourceTokens, name string, properties map[string]int, definitions map[string]UniioDefinition) ![]Suggestion {
	matches := definitions.keys().filter(uniio_is_similar_name(name, it))
	if matches.len != 1 || matches[0] in properties {
		return []
	}
	replacement := matches[0]
	property := properties[name]
	key := unternary_node(t, property, .key)
	start, end := t.nodes[key].start, t.nodes[key].end
	if tokens.comments_inside(start, end).len > 0 {
		return []
	}
	mut text := replacement
	if unternary_flag(t, property, .shorthand) {
		text = '${replacement}: ${c.un_text(t, key)}'
	} else if unternary_flag(t, property, .computed) || t.typ(key) != .identifier {
		text = "'${replacement}'"
	}
	_, suggestion := c.suggestion('rename', {
		'option':      name
		'replacement': replacement
	}, [fix_replace_range(start, end, text)])!
	return [suggestion]
}

// uniio_problems ports getOptionsProblems.
fn (mut c Checker) uniio_problems(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, constructor string, api string) ![]Finding {
	arguments := unternary_arguments(t, node)
	index := if api == 'String.localeCompare' { 2 } else { 1 }
	if index >= arguments.len || arguments[..index + 1].any(t.typ(it) == .spread_element) {
		return []
	}
	object := unb_unwrap_ts(t, arguments[index])
	if t.typ(object) != .object_expression {
		return []
	}
	properties := c.uniio_properties(root, t, object) or { return [] }
	mut o := UniioOptions{
		api:         api
		definitions: uniio_definitions(constructor)
	}
	for name, property in properties {
		if name in o.definitions {
			o.values[name] = c.unintl_primitive(root, t, unternary_node(t, property, .value))
		} else {
			o.add(name, 'unknown', map[string]string{})
		}
	}
	for name in o.values.keys() {
		if name !in uniio_fraction_options && name !in uniio_significant_options {
			o.validate(name)
		}
	}
	if constructor in ['NumberFormat', 'PluralRules'] {
		o.validate_digit_options()
		o.validate_digit_combinations()
	}
	match constructor {
		'NumberFormat' { o.validate_number_format() }
		'DisplayNames' { o.validate_display_names() }
		'DateTimeFormat' { o.validate_date_time() }
		'DurationFormat' { o.validate_duration() }
		else {}
	}
	mut findings := []Finding{}
	for problem in o.problems {
		property := properties[problem.name] or { -1 }
		place := if property < 0 { object } else { unternary_node(t, property, .key) }
		findings << Finding{
			stmt:        c.es_tree_position(t, place)
			message_id:  problem.message_id
			data:        problem.data
			suggestions: if problem.message_id == 'unknown' {
				c.uniio_rename_suggestion(t, tokens, problem.name, properties, o.definitions)!
			} else {
				[]Suggestion{}
			}
		}
	}
	return findings
}

// ---- the receivers of the locale methods

fn uniio_date_options() UnbTypeOptions {
	return UnbTypeOptions{
		...unb_date_options()
		allow_nullish_in_mixed_union: true
	}
}

fn uniio_string_type(mut c Checker, typ TypeResponse) !bool {
	return typ.intrinsic_name == 'string' || typ.flags & type_flag_string_literal != 0
}

// uniio_string_options are the options of isStringReceiver.
fn uniio_string_options() UnbTypeOptions {
	return UnbTypeOptions{
		...unb_builtin_options('String', [])
		check_class_heritage:         false
		allow_nullish_in_mixed_union: true
		target_annotation_hook:       unb_is_string_type_annotation
		target_type_hook:             uniio_string_type
	}
}

fn uniio_numeric_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return unc_is_numeric_literal(t, node) || unb_is_bigint_literal(t, node)
		|| un_is_method_call(t, node, objects: upsp_typed_array_types, methods: ['from', 'of'])
}

fn uniio_numeric_annotation(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	if t.typ(node) in [.ts_number_keyword, .ts_big_int_keyword] {
		return true
	}
	if t.typ(node) != .ts_literal_type {
		return false
	}
	mut literal := unternary_node(t, node, .literal)
	if un_is_type(t, literal, .unary_expression) {
		literal = unternary_node(t, literal, .argument)
	}
	return literal >= 0 && (unc_is_numeric_literal(t, literal) || unb_is_bigint_literal(t, literal))
}

fn uniio_numeric_type(mut c Checker, typ TypeResponse) !bool {
	return typ.intrinsic_name in ['number', 'bigint']
		|| typ.flags & (type_flag_number_literal | type_flag_bigint_literal) != 0
}

fn uniio_numeric_static_type(value JsAny, t &estree.EsTree, node int) UnbKind {
	return if value.kind in [.number_, .bigint_] { UnbKind.target } else { UnbKind.unknown }
}

// uniio_numeric_options are the options of isNumericReceiver.
fn uniio_numeric_options() UnbTypeOptions {
	mut types := ['Number', 'BigInt']
	types << upsp_typed_array_types
	mut constructors := ['Number']
	constructors << upsp_typed_array_types
	return UnbTypeOptions{
		family:                       .builtin
		check_class_heritage:         false
		allow_nullish_in_mixed_union: true
		target_type_names:            types
		target_call_names:            ['Number', 'BigInt']
		target_constructor_names:     constructors
		target_node_hook:             uniio_numeric_node
		target_annotation_hook:       uniio_numeric_annotation
		target_type_hook:             uniio_numeric_type
		static_type_hook:             uniio_numeric_static_type
	}
}

// uniio_locale_method_problems is the listener of the calls of localeCompare and the toLocale…String
// methods.
fn (mut c Checker) uniio_locale_method_problems(t &estree.EsTree, tokens &SourceTokens, node int, mut types UnbTypeContext) ![]Finding {
	callee := unb_unwrap_ts(t, unternary_node(t, node, .callee))
	if !un_is_type(t, callee, .member_expression) {
		return []
	}
	method := c.uniio_static_name(types.root, t, callee) or { return [] }
	if method !in uniio_locale_methods {
		return []
	}
	receiver := unternary_node(t, callee, .object)
	if method == 'localeCompare' {
		if c.unb_is_string(t, receiver, mut types)
			|| c.unb_is_target(t, receiver, uniio_string_options(), mut types) {
			return c.uniio_problems(types.root, t, tokens, node, 'Collator', 'String.localeCompare')
		}
		return []
	}
	if method == 'toLocaleString' && c.unb_is_target(t, receiver, uniio_numeric_options(), mut types) {
		return c.uniio_problems(types.root, t, tokens, node, 'NumberFormat', 'Number.toLocaleString')
	}
	if c.unb_is_target(t, receiver, uniio_date_options(), mut types) {
		return c.uniio_problems(types.root, t, tokens, node, 'DateTimeFormat', 'Date.${method}')
	}
	return []
}

fn (mut c Checker) lint_unicorn_no_invalid_intl_options(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if t.typ(node) == .call_expression {
			stats.checked++
			findings << c.uniio_locale_method_problems(t, tokens, node, mut types)!
		}
	}
	// constructTracker and callTracker
	mut calls := ['Intl.Collator', 'Intl.DateTimeFormat', 'Intl.NumberFormat']
	calls << uniio_constructors.filter(it != 'Locale').map('Intl.${it}.supportedLocalesOf')
	mut traced := c.es_global_references(root, un_trace_map(uniio_constructors.map('Intl.${it}'),
		'construct'))
	traced << c.es_global_references(root, un_trace_map(calls, 'call'))
	for reference in traced {
		stats.checked++
		node := c.unintl_traced_node(t, reference) or { continue }
		if t.typ(node) !in [.call_expression, .new_expression] {
			continue
		}
		constructor := if reference.path.len == 3 {
			'supportedLocalesOf'
		} else {
			reference.path[1]
		}
		findings << c.uniio_problems(root, t, tokens, node, constructor, reference.path.join('.'))!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
