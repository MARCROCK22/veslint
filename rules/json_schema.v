module rules

import json2
import jsregexp
import math
import sync

// ESLint validates the options of a rule against the JSON schema of its meta with ajv 6.15.0
// (lib/shared/ajv.js: verbose, without allErrors) and words the errors itself
// (Config.validateRulesConfig). This ports what the validator ajv compiles does (lib/dot/*.jst) for
// the keywords ajv has, since a comment may give options to a rule veslint does not have
// (absent_rules.v): the same errors, in the same order. The generator of rule_schemas.v rejects
// the keywords no ported rule has used yet (tools/rule_schema_support.mjs).
//
// ajv stops at the first error, except inside `oneOf`, `anyOf`, `not` and `if` (a "composite rule"):
// there the errors of every branch are kept, and they are dropped when the keyword passes.

// SchemaProblem is one error of ajv, with what ESLint prints of it.
struct SchemaProblem {
	keyword string
	message string
	data    json2.Any
	// Of an `additionalProperties` error: the property the schema does not have and, when the
	// schema has `properties` (error.parentSchema.properties), their names.
	additional   string
	has_expected bool
	expected     []string
}

struct SchemaValidator {
	root json2.Any
mut:
	problems []SchemaProblem
}

const schema_ref = '\$ref'

// schema_rule_keywords are the keys of ajv's RULES.all (lib/compile/rules.js): a schema without
// any of them accepts everything.
const schema_rule_keywords = ['type', '\$comment', 'maximum', 'exclusiveMaximum', 'minimum',
	'exclusiveMinimum', 'multipleOf', 'format', 'maxLength', 'minLength', 'pattern', 'maxItems',
	'minItems', 'items', 'contains', 'uniqueItems', 'maxProperties', 'minProperties', 'required',
	'dependencies', 'propertyNames', 'properties', 'additionalProperties', 'patternProperties',
	schema_ref, 'const', 'enum', 'not', 'anyOf', 'oneOf', 'allOf', 'if']

// The rules of each group of ajv's RULES that this validator implements, in ajv's order. A group
// with a type only runs on data of that type.
const schema_number_rules = ['maximum', 'minimum', 'exclusiveMaximum', 'exclusiveMinimum', 'multipleOf',
	'format']
const schema_string_rules = ['maxLength', 'minLength', 'pattern', 'format']
const schema_array_rules = ['maxItems', 'minItems', 'items', 'contains', 'uniqueItems']
const schema_object_rules = ['maxProperties', 'minProperties', 'required', 'dependencies',
	'propertyNames', 'properties', 'additionalProperties', 'patternProperties']
const schema_any_rules = ['const', 'enum', 'not', 'anyOf', 'oneOf', 'allOf', 'if']

// rule_options_problems validates the options of a ported rule like ESLint does, under the
// default options of the rule's meta: the lines Config.validateRulesConfig makes of ajv's errors
// (each one `\tValue <JSON> <message>.\n`), or '' when the options fit the schema.
pub fn rule_options_problems(name string, options []json2.Any) string {
	schema_name := vue_wrap_schema_name(name)
	text := rule_options_schema(schema_name) or { return '' }
	schema := json2.decode[json2.Any](compiled_schema_text(text)) or { return '' }
	return schema_problem_lines(schema, schema_fill_defaults(schema, json2.Any(options_over_meta_defaults(schema_name,
		options))))
}

// schema_fill_defaults ports ajv's useDefaults, which ESLint's validator has: a property missing
// from an object gets the `default` of its schema in `properties` (after the others, in the order
// of the schema), and so does an undefined item of a list whose `items` tell one by one what it has,
// within `items` and `allOf` but not in `anyOf`, `oneOf`, `not` or `if`. ajv
// validates (and its errors print) the filled value. The rules of ESLint core that
// eslint-plugin-vue's wrapper rules take have such defaults, and some of eslint-plugin-svelte,
// eslint-plugin-import-x, eslint-plugin-react and eslint-plugin-jsx-a11y (tools/gen_rule_schemas.mjs).
fn schema_fill_defaults(schema json2.Any, data json2.Any) json2.Any {
	if schema !is map[string]json2.Any {
		return data
	}
	s := schema as map[string]json2.Any
	mut out := data
	if all_of := s['allOf'] {
		if all_of is []json2.Any {
			for sub in all_of {
				out = schema_fill_defaults(sub, out)
			}
		}
	}
	// ajv stops at the first error, and checks the number of properties or items before it
	// descends into them (and fills them).
	limit := fn [s] (key string) ?f64 {
		value := s[key] or { return none }
		return if value is f64 {
			value
		} else if value is i64 {
			f64(value)
		} else {
			none
		}
	}
	if out is map[string]json2.Any && js_class_of(out) in ['', 'Object'] {
		count := f64(js_own_properties(out).len)
		if max := limit('maxProperties') {
			if count > max {
				return out
			}
		}
		if min := limit('minProperties') {
			if count < min {
				return out
			}
		}
		if properties := s['properties'] {
			if properties is map[string]json2.Any {
				mut filled := (out as map[string]json2.Any).clone()
				for key, sub in properties {
					if sub !is map[string]json2.Any || js_has(out, key) {
						continue
					}
					if default_value := (sub as map[string]json2.Any)['default'] {
						filled[key] = default_value
					}
				}
				// The values have their own defaults only after `dependencies`.
				for name, sub in schema_map(s, 'dependencies') {
					if js_has(json2.Any(filled), name)
						&& schema_problem_lines(sub, json2.Any(filled)) != '' {
						return json2.Any(filled)
					}
				}
				for key, value in out {
					if key == js_class || key == js_data || json_is_undefined(value) {
						continue
					}
					if sub := properties[key] {
						filled[key] = schema_fill_defaults(sub, value)
					}
				}
				out = json2.Any(filled)
			}
		}
	}
	if out is []json2.Any {
		count := f64((out as []json2.Any).len)
		if max := limit('maxItems') {
			if count > max {
				return out
			}
		}
		if min := limit('minItems') {
			if count < min {
				return out
			}
		}
		if items := s['items'] {
			mut filled := []json2.Any{}
			for i, item in out {
				sub := if items is []json2.Any {
					if i < items.len { items[i] } else { json2.Any(json2.Null{}) }
				} else {
					items
				}
				given := if items is []json2.Any && json_is_undefined(item) && sub is map[string]json2.Any {
					sub['default'] or { item }
				} else {
					item
				}
				filled << schema_fill_defaults(sub, given)
			}
			out = json2.Any(filled)
		}
	}
	return out
}

// SchemaCompileCache is ajv's cache of compiled schemas (Ajv#_cache): its key is the schema
// serialized with sorted keys (fast-json-stable-stringify), so two rules whose schemas differ only
// in the order of their keys share the validator of the one compiled first, and its errors name
// the properties in that rule's order (`Expected properties: …`). ESLint has one ajv for the
// options of every rule of a run.
struct SchemaCompileCache {
mut:
	mutex &sync.Mutex = sync.new_mutex()
	first map[string]string // the stable serialization -> the text of the first schema with it
}

const schema_compile_cache = &SchemaCompileCache{}

// compiled_schema_text is the schema whose validator ajv uses for `text`: the first schema with
// the same stable serialization that was validated in this run.
fn compiled_schema_text(text string) string {
	value := json2.decode[json2.Any](text) or { return text }
	key := canonical_json(value)
	unsafe {
		mut cache := schema_compile_cache
		cache.mutex.lock()
		defer {
			cache.mutex.unlock()
		}
		if first := cache.first[key] {
			return first
		}
		cache.first[key] = text
	}
	return text
}

// order_sensitive_schemas are the rules whose schema has the stable serialization of another
// rule's schema with another text: which of the two is validated first in a run decides the text
// of the errors about invalid options of both (compiled_schema_text). rules_test.v checks the list.
pub const order_sensitive_schemas = ['import-x/no-nodejs-modules',
	'perfectionist/sort-export-attributes', 'perfectionist/sort-heritage-clauses',
	'perfectionist/sort-import-attributes', 'perfectionist/sort-maps', 'vue/no-template-shadow',
	'vue/restricted-component-names']

// order_sensitive_names are the names of order_sensitive_schemas without the plugin's prefix.
const order_sensitive_names = order_sensitive_schemas.map(it.all_after_last('/'))

// mentions_order_sensitive_schema tells whether a configuration comment of the file may name one
// of order_sensitive_schemas: the file has its name without the plugin's prefix. A lint with more
// than one worker asks it of every file before the workers start, so it walks the text once, from
// dash to dash (memchr): every name has one, and a name in the text is where its first dash is.
// Searching each name in the whole text took 0.15 s of the TypeScript compiler's files.
pub fn mentions_order_sensitive_schema(src string) bool {
	mut at := 0
	for at < src.len {
		found := unsafe { C.memchr(src.str + at, `-`, uint(src.len - at)) }
		if found == unsafe { nil } {
			return false
		}
		dash := int(u64(found) - u64(src.str))
		for name in order_sensitive_names {
			start := dash - name.index_u8(`-`)
			if start >= 0 && start + name.len <= src.len
				&& unsafe { C.memcmp(src.str + start, name.str, uint(name.len)) } == 0 {
				return true
			}
		}
		at = dash + 1
	}
	return false
}

// rule_options_inline_reason is what ESLint says of those options in a configuration comment:
// the linter takes the message of the error from after the rule, trimmed.
pub fn rule_options_inline_reason(name string, options []json2.Any) string {
	return js_trim(rule_options_problems(name, options))
}

// options_over_meta_defaults are the options ESLint validates and gives the rule: the configured
// ones over the meta.defaultOptions of the rule (deepMergeArrays).
fn options_over_meta_defaults(name string, options []json2.Any) []json2.Any {
	return deep_merge_arrays(eslint_default_options(name), options)
}

// eslint_default_options are the meta.defaultOptions of a rule of ESLint or of typescript-eslint,
// by its id; none for a rule without them or of another plugin.
fn eslint_default_options(id string) []json2.Any {
	text := eslint_rule_default_options[id] or { return []json2.Any{} }
	return (json2.decode[json2.Any](text) or { return []json2.Any{} }).as_array()
}

// normalized_rule_config ports what Config's #normalizeRulesConfig makes of the value of a rule in
// a configuration: a list with the severity as a number and then the options, over the default
// ones of the rule's meta.
pub fn normalized_rule_config(key string, value json2.Any) (string, json2.Any) {
	id := key
	items := if value is []json2.Any { value.as_array() } else { [value] }
	if items.len == 0 {
		return id, value
	}
	severity := rule_severity_of(items[0])
	mut normalized := [if severity < 0 { items[0] } else { json2.Any(severity) }]
	for option in deep_merge_arrays(eslint_default_options(id), items[1..]) {
		normalized << option
	}
	return id, json2.Any(normalized)
}

// schema_problem_lines validates `data` against `schema` and words ajv's errors like
// Config.validateRulesConfig.
fn schema_problem_lines(schema json2.Any, data json2.Any) string {
	mut validator := SchemaValidator{
		root: schema
	}
	validator.validate(schema, data, false)
	mut out := ''
	for problem in validator.problems {
		out += '\tValue ${js_json_stringify(problem.data)} ${problem.message}.\n'
		if problem.keyword == 'additionalProperties' && problem.has_expected {
			expected := problem.expected.map('"${it}"').join(', ')
			out += '\t\tUnexpected property "${problem.additional}". Expected properties: ${expected}.\n'
		}
	}
	return out
}

// validate ports lib/dot/validate.jst: the code of one schema. It adds the errors of `data` and
// tells whether there were none. `composite` is ajv's it.compositeRule.
fn (mut v SchemaValidator) validate(schema json2.Any, data json2.Any, composite bool) bool {
	if schema is bool {
		if schema {
			return true
		}
		v.problems << SchemaProblem{
			keyword: 'false schema'
			message: 'boolean schema is false'
			data:    data
		}
		return false
	}
	if schema !is map[string]json2.Any {
		return true
	}
	s := schema.as_map()
	reference := schema_string(s, schema_ref)
	if reference == '' && !schema_has_rules(schema) {
		return true
	}
	start := v.problems.len
	// The type is checked first when no rule of its group would: a list of types, a type without
	// rules of its own, or one whose rules the schema does not use. Inside a composite rule the
	// other keywords are checked all the same.
	types := schema_types(s)
	single := if types.len == 1 { types[0] } else { '' }
	if types.len > 0 && (single == '' || !schema_uses_group_of(s, single)) {
		if !types.any(json_is_type(data, it)) {
			v.add('type', 'should be ${types.join(',')}', data)
			if !composite {
				return false
			}
		}
	}
	// A `$ref` is validated alone: ajv ignores the keywords next to it (extendRefs).
	if reference != '' {
		v.validate_ref(reference, data, composite)
		return v.problems.len == start
	}
	if schema_uses(s, schema_number_rules) {
		if json_is_number(data) {
			v.number_rules(s, data)
		} else if single == 'number' {
			v.add('type', 'should be number', data)
		}
		if v.problems.len != start {
			return false
		}
	}
	if schema_uses(s, schema_string_rules) {
		if data is string {
			v.string_rules(s, data)
		} else if single == 'string' {
			v.add('type', 'should be string', data)
		}
		if v.problems.len != start {
			return false
		}
	}
	if schema_uses(s, schema_array_rules) {
		if data is []json2.Any {
			v.array_rules(s, data, composite)
		} else if single == 'array' {
			v.add('type', 'should be array', data)
		}
		if v.problems.len != start {
			return false
		}
	}
	if schema_uses(s, schema_object_rules) {
		if js_is_object(data) {
			v.object_rules(s, data, composite)
		} else if single == 'object' {
			v.add('type', 'should be object', data)
		}
		if v.problems.len != start {
			return false
		}
	}
	if schema_uses(s, schema_any_rules) {
		v.any_rules(s, data, composite)
	}
	return v.problems.len == start
}

fn (mut v SchemaValidator) add(keyword string, message string, data json2.Any) {
	v.problems << SchemaProblem{
		keyword: keyword
		message: message
		data:    data
	}
}

// validate_ref ports lib/dot/ref.jst. A schema without a `$ref` inside is compiled in place, and
// keeps the composite rule it is in; any other is a function of its own, which stops at its first
// error. A reference that resolves to nothing is ignored (missingRefs: "ignore").
fn (mut v SchemaValidator) validate_ref(reference string, data json2.Any, composite bool) bool {
	if reference in ['#', '#/'] {
		return v.validate(v.root, data, false)
	}
	target := v.resolve(reference, 0) or { return true }
	return v.validate(target, data, composite && schema_has_no_ref(target))
}

// resolve ports getJsonPointer of lib/compile/resolve.js for a pointer into the root schema: a
// schema on the way that is a `$ref` is followed, except right under the names of
// PREVENT_SCOPE_CHANGE.
fn (v &SchemaValidator) resolve(reference string, depth int) ?json2.Any {
	if !reference.starts_with('#/') || depth > 32 {
		return none
	}
	mut schema := v.root
	for part in reference[2..].split('/') {
		if part == '' {
			continue
		}
		schema = json_child(schema, json_pointer_part(part)) or { return none }
		if part !in ['properties', 'patternProperties', 'enum', 'dependencies', 'definitions'] {
			inner := json_child(schema, schema_ref) or { json2.Any(json2.null) }
			if inner is string && inner != '' {
				if followed := v.resolve(inner, depth + 1) {
					schema = followed
				}
			}
		}
	}
	return schema
}

// json_child is `value[name]` of an object or an array.
fn json_child(value json2.Any, name string) ?json2.Any {
	if value is map[string]json2.Any {
		return value[name] or { return none }
	}
	if value is []json2.Any {
		if is_array_index_key(name) && name.int() < value.len {
			return value[name.int()]
		}
	}
	return none
}

// json_pointer_part is a part of a JSON pointer in a URI fragment, decoded (unescapeFragment):
// the `%XX` of the fragment, then `~1` and `~0`.
fn json_pointer_part(part string) string {
	mut bytes := []u8{cap: part.len}
	mut i := 0
	for i < part.len {
		if part[i] == `%` && i + 2 < part.len && part[i + 1].is_hex_digit()
			&& part[i + 2].is_hex_digit() {
			bytes << u8(('0x' + part[i + 1..i + 3]).int())
			i += 3
			continue
		}
		bytes << part[i]
		i++
	}
	return bytes.bytestr().replace('~1', '/').replace('~0', '~')
}

// schema_has_no_ref ports checkNoRef of lib/compile/resolve.js: no key is `$ref`, at any depth.
fn schema_has_no_ref(schema json2.Any) bool {
	if schema is []json2.Any {
		for item in schema {
			if !schema_has_no_ref(item) {
				return false
			}
		}
	} else if schema is map[string]json2.Any {
		for key, value in schema {
			if key == schema_ref || !schema_has_no_ref(value) {
				return false
			}
		}
	}
	return true
}

// number_rules are maximum and minimum (lib/dot/_limit.jst, with the boolean exclusiveMaximum and
// exclusiveMinimum of draft-04 next to them) and multipleOf (lib/dot/multipleOf.jst). The formats of
// ajv are all for texts.
fn (mut v SchemaValidator) number_rules(s map[string]json2.Any, data json2.Any) bool {
	value := json_number(data)
	// lib/dot/_limit.jst: `exclusiveMaximum` is draft-04's boolean (with `maximum`) or draft-06's
	// number; with both a number and `maximum`, the stricter limit is the one checked.
	maximum := schema_number(s, 'maximum')
	exclusive_maximum := schema_number(s, 'exclusiveMaximum')
	if limit := exclusive_maximum {
		if max := maximum {
			if limit <= max && value >= limit {
				v.add('exclusiveMaximum', 'should be < ${js_number_to_string(limit)}', data)
				return false
			}
			if limit > max && value > max {
				v.add('maximum', 'should be <= ${js_number_to_string(max)}', data)
				return false
			}
		} else if value >= limit {
			v.add('exclusiveMaximum', 'should be < ${js_number_to_string(limit)}', data)
			return false
		}
	} else if limit := maximum {
		exclusive := schema_true(s, 'exclusiveMaximum')
		if (exclusive && value >= limit) || (!exclusive && value > limit) {
			v.add('maximum', 'should be ${if exclusive { '<' } else { '<=' }} ${js_number_to_string(limit)}',
				data)
			return false
		}
	}
	minimum := schema_number(s, 'minimum')
	exclusive_minimum := schema_number(s, 'exclusiveMinimum')
	if limit := exclusive_minimum {
		if min := minimum {
			if limit >= min && value <= limit {
				v.add('exclusiveMinimum', 'should be > ${js_number_to_string(limit)}', data)
				return false
			}
			if limit < min && value < min {
				v.add('minimum', 'should be >= ${js_number_to_string(min)}', data)
				return false
			}
		} else if value <= limit {
			v.add('exclusiveMinimum', 'should be > ${js_number_to_string(limit)}', data)
			return false
		}
	} else if limit := minimum {
		exclusive := schema_true(s, 'exclusiveMinimum')
		if (exclusive && value <= limit) || (!exclusive && value < limit) {
			v.add('minimum', 'should be ${if exclusive { '>' } else { '>=' }} ${js_number_to_string(limit)}',
				data)
			return false
		}
	}
	if divisor := schema_number(s, 'multipleOf') {
		// `division !== parseInt(division)`: parseInt reads the text of the number, so it is never the
		// same for one that is written with an exponent (or is not finite).
		division := value / divisor
		text := js_number_to_string(division)
		if math.trunc(division) != division || text.contains_any('eIN') {
			v.add('multipleOf', 'should be multiple of ${js_number_to_string(divisor)}', data)
			return false
		}
	}
	return true
}

// schema_true: the keyword is the boolean true.
fn schema_true(s map[string]json2.Any, key string) bool {
	value := s[key] or { return false }
	if value is bool {
		return value
	}
	return false
}

// string_rules are maxLength and minLength (lib/dot/_limitLength.jst; the length is counted in
// code points, ucs2length), pattern (lib/dot/pattern.jst: `new RegExp(pattern)`, without flags) and
// format (lib/dot/format.jst).
fn (mut v SchemaValidator) string_rules(s map[string]json2.Any, data json2.Any) bool {
	length := f64(jsregexp.utf16_code_points(utf16_units(data.str())).len)
	if limit := schema_number(s, 'maxLength') {
		if length > limit {
			v.add('maxLength', 'should NOT be longer than ${js_number_to_string(limit)} characters',
				data)
			return false
		}
	}
	if limit := schema_number(s, 'minLength') {
		if length < limit {
			v.add('minLength', 'should NOT be shorter than ${js_number_to_string(limit)} characters',
				data)
			return false
		}
	}
	if pattern := s['pattern'] {
		if pattern is string {
			units := utf16_units(pattern)
			prog := jsregexp.regexp_compile_annex_b(units) or {
				// ajv throws when it compiles the schema; ESLint validates the schemas of its
				// rules before, so this does not happen with them.
				v.add('pattern', 'should match pattern "${pattern}"', data)
				return false
			}
			if !(jsregexp.regexp_test_annex_b(prog, utf16_units(data.str())) or { false }) {
				v.add('pattern', 'should match pattern "${pattern}"', data)
				return false
			}
		}
	}
	format := schema_string(s, 'format')
	if format != '' && !schema_format_matches(format, data.str()) {
		v.add('format', 'should match format "${format}"', data)
		return false
	}
	return true
}

// array_rules are maxItems, minItems (lib/dot/_limitItems.jst), items, contains and uniqueItems.
fn (mut v SchemaValidator) array_rules(s map[string]json2.Any, data json2.Any, composite bool) bool {
	items := data.as_array()
	if limit := schema_number(s, 'maxItems') {
		if f64(items.len) > limit {
			v.add('maxItems', 'should NOT have more than ${js_number_to_string(limit)} items',
				data)
			return false
		}
	}
	if limit := schema_number(s, 'minItems') {
		if f64(items.len) < limit {
			v.add('minItems', 'should NOT have fewer than ${js_number_to_string(limit)} items',
				data)
			return false
		}
	}
	if !v.items_rule(s, data, composite) || !v.contains_rule(s, data, composite) {
		return false
	}
	return v.unique_items_rule(s, data)
}

// contains_rule ports lib/dot/contains.jst: the items are looked at up to the first that fits, as a
// composite rule.
fn (mut v SchemaValidator) contains_rule(s map[string]json2.Any, data json2.Any, composite bool) bool {
	schema := s['contains'] or { return true }
	items := data.as_array()
	start := v.problems.len
	mut found := false
	if schema_has_rules(schema) {
		for item in items {
			if v.validate(schema, item, true) {
				found = true
				break
			}
		}
	} else {
		found = items.len > 0
	}
	if !found {
		if !composite {
			// Only a composite rule keeps the problems of the items.
			v.problems.trim(start)
		}
		v.add('contains', 'should contain a valid item', data)
		return false
	}
	v.problems.trim(start)
	return true
}

// items_rule ports lib/dot/items.jst: a list of schemas is for the items at those places, with
// `additionalItems` for the rest; one schema is for every item.
fn (mut v SchemaValidator) items_rule(s map[string]json2.Any, data json2.Any, composite bool) bool {
	schema := s['items'] or { return true }
	items := data.as_array()
	if schema is []json2.Any {
		additional := s['additionalItems'] or { json2.Any(true) }
		if additional is bool && !(additional as bool) && items.len > schema.len {
			v.add('additionalItems', 'should NOT have more than ${schema.len} items',
				data)
			return false
		}
		for i, sub in schema {
			if i < items.len && !v.validate(sub, items[i], composite) {
				return false
			}
		}
		if additional is map[string]json2.Any && schema_has_rules(additional) {
			for i in schema.len .. items.len {
				if !v.validate(additional, items[i], composite) {
					return false
				}
			}
		}
		return true
	}
	for item in items {
		if !v.validate(schema, item, composite) {
			return false
		}
	}
	return true
}

// unique_items_rule ports lib/dot/uniqueItems.jst. When the items have a type that is neither
// object nor array, ajv looks from the last item for one of that type it has seen, by its text as
// a property name; otherwise it compares every pair. The message names the two places, in the
// order each way finds them.
fn (mut v SchemaValidator) unique_items_rule(s map[string]json2.Any, data json2.Any) bool {
	unique := s['uniqueItems'] or { return true }
	if unique !is bool || !(unique as bool) {
		return true
	}
	items := data.as_array()
	if items.len < 2 {
		return true
	}
	mut item_types := []string{}
	mut type_list := false
	if item_schema := s['items'] {
		if item_schema is map[string]json2.Any {
			item_types = schema_types(item_schema.as_map())
			type_list = (item_schema.as_map()['type'] or { json2.Any(json2.null) }) is []json2.Any
		}
	}
	mut first := -1
	mut second := -1
	if item_types.len == 0 || 'object' in item_types || 'array' in item_types {
		outer: for i := items.len - 1; i >= 0; i-- {
			for j := i - 1; j >= 0; j-- {
				if json_deep_equal(items[i], items[j]) {
					first = j
					second = i
					break outer
				}
			}
		}
	} else {
		mut seen := map[string]int{}
		for i := items.len - 1; i >= 0; i-- {
			item := items[i]
			if !item_types.any(json_is_type(item, it)) {
				continue
			}
			mut key := js_property_key(item)
			if type_list && item is string {
				key = '"' + key
			}
			// The places are properties of a plain object, which `__proto__` is not.
			if key == '__proto__' {
				continue
			}
			if key in seen {
				first = seen[key]
				second = i
				break
			}
			seen[key] = i
		}
	}
	if first < 0 {
		return true
	}
	v.add('uniqueItems', 'should NOT have duplicate items (items ## ${first} and ${second} are identical)',
		data)
	return false
}

// object_rules are maxProperties, minProperties (lib/dot/_limitProperties.jst), required,
// dependencies, propertyNames and properties.
fn (mut v SchemaValidator) object_rules(s map[string]json2.Any, data json2.Any, composite bool) bool {
	// The properties the object itself has are counted; the others are read, or gone through with
	// for-in, with those of a prototype.
	count := f64(js_own_properties(data).len)
	if limit := schema_number(s, 'maxProperties') {
		if count > limit {
			v.add('maxProperties', 'should NOT have more than ${js_number_to_string(limit)} properties',
				data)
			return false
		}
	}
	if limit := schema_number(s, 'minProperties') {
		if count < limit {
			v.add('minProperties', 'should NOT have fewer than ${js_number_to_string(limit)} properties',
				data)
			return false
		}
	}
	properties := schema_map(s, 'properties')
	required := schema_strings(s, 'required')
	// lib/dot/required.jst: the required properties that have a schema are left to `properties`,
	// and the message of the others names the property as code would (`.name`).
	for name in required {
		if properties.len > 0 {
			if sub := properties[name] {
				if schema_has_rules(sub) {
					continue
				}
			}
		}
		if !js_has(data, name) {
			v.add('required', "should have required property '${ajv_property(name)}'",
				data)
			return false
		}
	}
	// lib/dot/dependencies.jst: first the lists of properties that one of them needs, then the
	// schemas of what the object is when it has the property.
	dependencies := schema_map(s, 'dependencies')
	for name in js_object_keys(dependencies) {
		needed := dependencies[name] or { continue }
		if needed is []json2.Any {
			needs := needed.map(it.str())
			if name != '__proto__' && js_has(data, name)
				&& needs.any(!js_has(data, it)) {
				listed := if needs.len == 1 { 'property' } else { 'properties' }
				v.add('dependencies', 'should have ${listed} ${needs.join(', ')} when property ${name} is present',
					data)
				return false
			}
		}
	}
	for name in js_object_keys(dependencies) {
		sub := dependencies[name] or { continue }
		if js_has(data, name) && schema_has_rules(sub)
			&& !v.validate(sub, data, composite) {
			return false
		}
	}
	// lib/dot/propertyNames.jst: each name against the schema, as a composite rule; the errors of
	// the first one that does not fit are followed by one of the object.
	if names := s['propertyNames'] {
		if schema_has_rules(names) {
			for key in js_for_in(data) {
				if !v.validate(names, json2.Any(key), true) {
					v.add('propertyNames', "property name '${key}' is invalid", data)
					return false
				}
			}
		}
	}
	if 'properties' !in s && 'additionalProperties' !in s && 'patternProperties' !in s {
		return true
	}
	// lib/dot/properties.jst: first the properties the schema does not have (nor match a pattern of
	// patternProperties), in the order of the data; then each property of the schema, in its order;
	// then, for each pattern, the properties that match it. A pattern is `new RegExp(pattern)`.
	property_names := js_object_keys(properties).filter(it != '__proto__')
	pattern_properties := schema_map(s, 'patternProperties')
	mut patterns := []SchemaPattern{}
	for source in js_object_keys(pattern_properties) {
		prog := jsregexp.regexp_compile_annex_b(utf16_units(source)) or { continue }
		patterns << SchemaPattern{
			schema: pattern_properties[source] or { continue }
			prog:   prog
		}
	}
	additional := s['additionalProperties'] or { json2.Any(true) }
	forbidden := additional is bool && !(additional as bool)
	checked := additional is map[string]json2.Any && additional.as_map().len > 0
	if forbidden || checked {
		for key in js_for_in(data) {
			if key in property_names || patterns.any(schema_pattern_matches(it, key)) {
				continue
			}
			if forbidden {
				v.problems << SchemaProblem{
					keyword:      'additionalProperties'
					message:      'should NOT have additional properties'
					data:         data
					additional:   key
					has_expected: 'properties' in s
					expected:     js_object_keys(properties)
				}
				return false
			}
			if !v.validate(additional, js_property(data, key) or { js_undefined() }, composite) {
				return false
			}
		}
	}
	for name in property_names {
		sub := properties[name] or { continue }
		if !schema_has_rules(sub) {
			continue
		}
		value := js_property(data, name) or {
			if name in required {
				v.add('required', "should have required property '${name}'", data)
				return false
			}
			continue
		}
		if !v.validate(sub, value, composite) {
			return false
		}
	}
	for pattern in patterns {
		if !schema_has_rules(pattern.schema) {
			continue
		}
		for key in js_for_in(data) {
			if !schema_pattern_matches(pattern, key) {
				continue
			}
			if !v.validate(pattern.schema, js_property(data, key) or { js_undefined() }, composite) {
				return false
			}
		}
	}
	return true
}

// SchemaPattern is a pattern of patternProperties, compiled, with its schema.
struct SchemaPattern {
	schema json2.Any
	prog   jsregexp.RegexpProgram
}

fn schema_pattern_matches(pattern SchemaPattern, key string) bool {
	return jsregexp.regexp_test_annex_b(pattern.prog, utf16_units(key)) or { false }
}

// any_rules are the rules for data of any type: const, enum, not, anyOf, oneOf, allOf and if.
fn (mut v SchemaValidator) any_rules(s map[string]json2.Any, data json2.Any, composite bool) bool {
	if constant := s['const'] {
		if !json_deep_equal(data, constant) {
			v.add('const', 'should be equal to constant', data)
			return false
		}
	}
	if allowed := s['enum'] {
		if !allowed.as_array().any(json_deep_equal(data, it)) {
			v.add('enum', 'should be equal to one of the allowed values', data)
			return false
		}
	}
	if sub := s['not'] {
		// lib/dot/not.jst
		start := v.problems.len
		if !schema_has_rules(sub) || v.validate(sub, data, true) {
			v.add('not', 'should NOT be valid', data)
			return false
		}
		v.problems.trim(start)
	}
	if list := s['anyOf'] {
		// lib/dot/anyOf.jst: with a schema that accepts everything there is nothing to check.
		branches := list.as_array()
		if branches.all(schema_has_rules(it)) {
			start := v.problems.len
			mut valid := false
			for sub in branches {
				if v.validate(sub, data, true) {
					valid = true
					break
				}
			}
			if !valid {
				v.add('anyOf', 'should match some schema in anyOf', data)
				return false
			}
			v.problems.trim(start)
		}
	}
	if list := s['oneOf'] {
		// lib/dot/oneOf.jst: the branches after the second one that passes are not looked at.
		start := v.problems.len
		mut passing := 0
		for sub in list.as_array() {
			if v.validate(sub, data, true) {
				passing++
				if passing == 2 {
					break
				}
			}
		}
		if passing != 1 {
			v.add('oneOf', 'should match exactly one schema in oneOf', data)
			return false
		}
		v.problems.trim(start)
	}
	if list := s['allOf'] {
		for sub in list.as_array() {
			if !v.validate(sub, data, composite) {
				return false
			}
		}
	}
	if test := s['if'] {
		// lib/dot/if.jst
		start := v.problems.len
		clause := if v.validate(test, data, true) { 'then' } else { 'else' }
		v.problems.trim(start)
		if sub := s[clause] {
			if !v.validate(sub, data, composite) {
				if composite {
					v.add('if', 'should match "${clause}" schema', data)
				}
				return false
			}
		}
	}
	return true
}

// schema_has_rules ports ajv's schemaHasRules with RULES.all (its "non-empty schema").
fn schema_has_rules(schema json2.Any) bool {
	if schema is bool {
		return !schema
	}
	if schema is map[string]json2.Any {
		for key, _ in schema {
			if key in schema_rule_keywords {
				return true
			}
		}
	}
	return false
}

fn schema_uses(s map[string]json2.Any, keywords []string) bool {
	for keyword in keywords {
		if keyword in s {
			return true
		}
	}
	return false
}

// schema_uses_group_of: the schema has a rule of the group of that type (RULES.types). The types
// without a group of rules (`integer` among them) have none.
fn schema_uses_group_of(s map[string]json2.Any, type_name string) bool {
	return match type_name {
		'number' { schema_uses(s, schema_number_rules) }
		'string' { schema_uses(s, schema_string_rules) }
		'array' { schema_uses(s, schema_array_rules) }
		'object' { schema_uses(s, schema_object_rules) }
		else { false }
	}
}

// schema_types are the types of the `type` of a schema: one, or a list.
fn schema_types(s map[string]json2.Any) []string {
	value := s['type'] or { return []string{} }
	if value is string {
		return if value == '' { []string{} } else { [value] }
	}
	if value is []json2.Any {
		return value.map(it.str())
	}
	return []string{}
}

fn schema_string(s map[string]json2.Any, key string) string {
	value := s[key] or { return '' }
	return if value is string { value } else { '' }
}

fn schema_number(s map[string]json2.Any, key string) ?f64 {
	value := s[key] or { return none }
	if json_kind(value) != .number {
		return none
	}
	return json_number(value)
}

fn schema_map(s map[string]json2.Any, key string) map[string]json2.Any {
	value := s[key] or { return map[string]json2.Any{} }
	return if value is map[string]json2.Any { value.as_map() } else { map[string]json2.Any{} }
}

fn schema_strings(s map[string]json2.Any, key string) []string {
	value := s[key] or { return []string{} }
	return if value is []json2.Any { value.map(it.str()) } else { []string{} }
}

// ajv_property ports getProperty of lib/compile/util.js: how code reads a property with that name.
fn ajv_property(name string) string {
	mut identifier := name.len > 0
	for i, ch in name {
		if !(ch.is_letter() || ch == `$` || ch == `_` || (i > 0 && ch.is_digit())) {
			identifier = false
			break
		}
	}
	return if identifier { '.${name}' } else { "['${ajv_escape_quotes(name)}']" }
}

// ajv_escape_quotes ports escapeQuotes of lib/compile/util.js.
fn ajv_escape_quotes(name string) string {
	return name.replace_each(['\\', '\\\\', "'", "\\'", '\n', '\\n', '\r', '\\r', '\f', '\\f',
		'\t', '\\t'])
}

// JsonKind is what JavaScript's typeof and Array.isArray tell of a JSON value, or of one of a comment
// (js_option_values.v).
enum JsonKind {
	undefined
	null
	boolean
	number
	string
	array
	object
}

fn json_kind(value json2.Any) JsonKind {
	return match value {
		json2.Null { .null }
		bool { .boolean }
		string { .string }
		[]json2.Any { .array }
		map[string]json2.Any {
			if json_is_undefined(value) { .undefined } else { .object }
		}
		else { .number }
	}
}

fn json_number(value json2.Any) f64 {
	return match value {
		f64 { value }
		f32 { f64(value) }
		i64 { f64(value) }
		int { f64(value) }
		i32 { f64(value) }
		i16 { f64(value) }
		i8 { f64(value) }
		u64 { f64(value) }
		u32 { f64(value) }
		u16 { f64(value) }
		u8 { f64(value) }
		else { 0 }
	}
}

// json_is_type ports checkDataType of lib/compile/util.js.
fn json_is_type(value json2.Any, type_name string) bool {
	kind := json_kind(value)
	return match type_name {
		'null' {
			kind == .null
		}
		'boolean' {
			kind == .boolean
		}
		'string' {
			kind == .string
		}
		'array' {
			kind == .array
		}
		'object' {
			kind == .object
		}
		'number' {
			kind == .number
		}
		'integer' {
			number := json_number(value)
			kind == .number && math.trunc(number) == number
		}
		else {
			false
		}
	}
}

// json_deep_equal ports fast-deep-equal for JSON values.
fn json_deep_equal(a json2.Any, b json2.Any) bool {
	kind := json_kind(a)
	if kind != json_kind(b) {
		return false
	}
	match kind {
		.undefined, .null {
			return true
		}
		.boolean {
			return a.bool() == b.bool()
		}
		.number {
			return json_number(a) == json_number(b)
		}
		.string {
			return a.str() == b.str()
		}
		.array {
			left := a.as_array()
			right := b.as_array()
			if left.len != right.len {
				return false
			}
			for i, item in left {
				if !json_deep_equal(item, right[i]) {
					return false
				}
			}
			return true
		}
		.object {
			// Dates are compared by their time, regular expressions by their text and flags; the
			// objects by the properties they have, whose values are read as always.
			class := js_class_of(a)
			if class != js_class_of(b) {
				return false
			}
			if class in ['Date', 'RegExp'] {
				return js_json_stringify(a.as_map()[js_data] or { json2.Any('') }) == js_json_stringify(b.as_map()[js_data] or {
					json2.Any('')
				})
			}
			left := js_own_properties(a)
			right := js_own_properties(b)
			if left.len != right.len {
				return false
			}
			for key, value in left {
				other := right[key] or { return false }
				if !json_deep_equal(value, other) {
					return false
				}
			}
			return true
		}
	}
}

// js_object_keys are the keys of an object in JavaScript's order (Object.keys, for-in): the array
// indexes first, ascending, then the other names as they were added.
fn js_object_keys(object map[string]json2.Any) []string {
	mut indexes := []string{}
	mut others := []string{}
	for key, _ in object {
		if is_array_index_key(key) {
			indexes << key
		} else {
			others << key
		}
	}
	if indexes.len == 0 {
		return others
	}
	indexes.sort_with_compare(fn (a &string, b &string) int {
		return int(a.u64() > b.u64()) - int(a.u64() < b.u64())
	})
	indexes << others
	return indexes
}

// js_property_key is String(value) of a primitive JSON value, as a property name.
fn js_property_key(value json2.Any) string {
	return match json_kind(value) {
		.number { js_number_to_string(json_number(value)) }
		.string { value.str() }
		.boolean { value.bool().str() }
		else { 'null' }
	}
}

// js_json_stringify ports JSON.stringify(value) for a JSON value, or for one of a comment
// (js_option_values.v): undefined, which is no JSON, is that word.
fn js_json_stringify(value json2.Any) string {
	match json_kind(value) {
		.undefined {
			return 'undefined'
		}
		.null {
			return 'null'
		}
		.boolean {
			return value.bool().str()
		}
		.number {
			number := json_number(value)
			// NaN and the infinities, which JSON does not have; the largest finite number is how
			// veslint gets an Infinity from JavaScript (tools/rule_schema_support.mjs, jsonInfinity).
			if number != number || number - number != 0 || number == math.max_f64 || number == -math.max_f64 {
				return 'null'
			}
			return js_number_to_string(number)
		}
		.string {
			return js_json_quote(value.str())
		}
		.array {
			return '[' + value.as_array().map(if json_is_undefined(it) {
				'null'
			} else {
				js_json_stringify(it)
			}).join(',') +
				']'
		}
		.object {
			if js_class_of(value) == 'Date' {
				return js_json_quote((value.as_map()[js_data] or { json2.Any('') }).str())
			}
			object := js_own_properties(value)
			mut parts := []string{cap: object.len}
			for key in js_object_keys(object) {
				item := object[key] or { json2.Any(json2.null) }
				if !json_is_undefined(item) {
					parts << js_json_quote(key) + ':' + js_json_stringify(item)
				}
			}
			return '{' + parts.join(',') + '}'
		}
	}
}

// json_for_error ports stringifyValueForError of ESLint's messages/shared.js: a value that is
// false for JavaScript as its text (`present` is false for undefined), any other as
// JSON.stringify(value, null, 4) with every line after the first indented.
pub fn json_for_error(value json2.Any, present bool, indentation int) string {
	if !present {
		return 'undefined'
	}
	falsy := match json_kind(value) {
		.null { true }
		.boolean { !value.bool() }
		.number { json_number(value) == 0 }
		.string { value.str() == '' }
		else { false }
	}
	if falsy {
		return if value is string { '' } else { js_json_stringify(value) }
	}
	return js_json_indented(value, '').replace('\n', '\n' + ' '.repeat(indentation))
}

// js_json_indented ports JSON.stringify(value, null, 4).
fn js_json_indented(value json2.Any, indent string) string {
	inner := indent + '    '
	if value is []json2.Any {
		if value.len == 0 {
			return '[]'
		}
		return '[\n' + value.map(inner + js_json_indented(it, inner)).join(',\n') + '\n' + indent +
			']'
	}
	if value is map[string]json2.Any {
		if value.len == 0 {
			return '{}'
		}
		mut parts := []string{cap: value.len}
		for key in js_object_keys(value) {
			parts << inner + js_json_quote(key) + ': ' +
				js_json_indented(value[key] or { json2.Any(json2.null) }, inner)
		}
		return '{\n' + parts.join(',\n') + '\n' + indent + '}'
	}
	return js_json_stringify(value)
}

// json_is_number: typeof value is "number".
pub fn json_is_number(value json2.Any) bool {
	return json_kind(value) == .number
}

// rule_severity_of is the severity of a value of a rule (the ruleSeverities of
// flat-config-schema.js): 0, 1 or 2 for those numbers and for "off", "warn" and "error", or -1.
pub fn rule_severity_of(value json2.Any) int {
	if value is string {
		return ['off', 'warn', 'error'].index(value)
	}
	if json_kind(value) == .number {
		number := json_number(value)
		return if number == 0 {
			0
		} else if number == 1 {
			1
		} else if number == 2 {
			2
		} else {
			-1
		}
	}
	return -1
}

// js_json_quote ports QuoteJSONString: the quotes, the backslash and the control characters are
// escaped; everything else is written as it is.
fn js_json_quote(text string) string {
	mut out := []u8{cap: text.len + 2}
	out << `"`
	for ch in text.bytes() {
		match ch {
			`"` {
				out << '\\"'.bytes()
			}
			`\\` {
				out << '\\\\'.bytes()
			}
			0x08 {
				out << '\\b'.bytes()
			}
			0x0c {
				out << '\\f'.bytes()
			}
			`\n` {
				out << '\\n'.bytes()
			}
			`\r` {
				out << '\\r'.bytes()
			}
			`\t` {
				out << '\\t'.bytes()
			}
			else {
				if ch < 0x20 {
					out << '\\u00${ch.hex()}'.bytes()
				} else {
					out << ch
				}
			}
		}
	}
	out << `"`
	return out.bytestr()
}
