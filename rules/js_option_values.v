module rules

import json2

// levn reads values in a comment that JSON does not have (levn.v): undefined, dates, regular
// expressions, and objects with another prototype. Until ESLint has validated the options and put them
// over the default ones, they are objects with a mark, js_class; what a rule then gets (js_rule_options)
// has none: the functions here are the only ones that look at it.

// js_class is the property that marks such a value, with what it is: 'undefined', 'Date', 'RegExp' or
// 'Object' (an object with a prototype of its own). No text of a comment has a NUL. js_data is the text
// of a Date (ISO 8601) or of a RegExp, or the prototype.
const js_class = '\x00class'
const js_data = '\x00data'

fn js_marked(class string, data json2.Any) json2.Any {
	return json2.Any({
		js_class: json2.Any(class)
		js_data:  data
	})
}

fn js_undefined() json2.Any {
	return js_marked('undefined', json2.Any(json2.null))
}

// js_class_of is the mark of a value, or '' without one.
fn js_class_of(value json2.Any) string {
	if value is map[string]json2.Any {
		if class := value[js_class] {
			return class.str()
		}
	}
	return ''
}

fn js_is_undefined(value json2.Any) bool {
	return js_class_of(value) == 'undefined'
}

// js_is_object is isObjectNotArray: a Date and a RegExp are objects too.
fn js_is_object(value json2.Any) bool {
	return value is map[string]json2.Any && !js_is_undefined(value)
}

// js_own_properties are the properties the object itself has.
fn js_own_properties(value json2.Any) map[string]json2.Any {
	object := value.as_map()
	if js_class !in object {
		return object
	}
	mut own := map[string]json2.Any{}
	for key, item in object {
		if key != js_class && key != js_data {
			own[key] = item
		}
	}
	return own
}

// js_prototype is the prototype of an object with one of its own.
fn js_prototype(value json2.Any) ?json2.Any {
	if js_class_of(value) != 'Object' {
		return none
	}
	return value.as_map()[js_data] or { return none }
}

// js_property is `value[key]`, with the ones of the prototype; none for undefined.
fn js_property(value json2.Any, key string) ?json2.Any {
	if value is []json2.Any {
		if is_array_index_key(key) && key.int() < value.len && !js_is_undefined(value[key.int()]) {
			return value[key.int()]
		}
		return none
	}
	if value is map[string]json2.Any {
		if own := value[key] {
			if js_is_undefined(own) {
				return none
			}
			return own
		}
		if prototype := js_prototype(value) {
			return js_property(prototype, key)
		}
	}
	return none
}

// js_has is `value[key] !== undefined`.
fn js_has(value json2.Any, key string) bool {
	js_property(value, key) or { return false }
	return true
}

// js_for_in are the names a `for (… in value)` goes through: its own, and then those of its prototype.
fn js_for_in(value json2.Any) []string {
	if value is []json2.Any {
		return []string{len: value.len, init: index.str()}
	}
	mut keys := js_object_keys(js_own_properties(value))
	if prototype := js_prototype(value) {
		for key in js_for_in(prototype) {
			if key !in keys {
				keys << key
			}
		}
	}
	return keys
}

// has_js_marks tells whether there is such a value in it.
fn has_js_marks(value json2.Any) bool {
	if value is []json2.Any {
		return value.any(has_js_marks(it))
	}
	if value is map[string]json2.Any {
		if js_class in value {
			return true
		}
		for _, item in value {
			if has_js_marks(item) {
				return true
			}
		}
	}
	return false
}

// js_hidden_defaults are the rules that put the options over default ones in their own code, as with a
// spread: an option that is undefined hides the default one there. At each place of the options (`*` is
// any property), the value that does the same as undefined.
const js_hidden_defaults = {
	'@stylistic/curly-newline':            {
		'*': json2.Any(json2.null)
	}
	'@stylistic/generator-star-spacing':   {
		'before':   json2.Any(false)
		'after':    json2.Any(false)
		'*.before': json2.Any(false)
		'*.after':  json2.Any(false)
	}
	'@stylistic/member-delimiter-style':   {
		'overrides.*.*.*': json2.Any(json2.null)
	}
	'@stylistic/space-before-blocks':      {
		'*': json2.Any('')
	}
	'@stylistic/type-annotation-spacing':  {
		'before':             json2.Any(false)
		'after':              json2.Any(false)
		'overrides.*.before': json2.Any(false)
		'overrides.*.after':  json2.Any(false)
	}
	'@typescript-eslint/max-params':       {
		'max':     json2.Any(js_no_limit)
		'maximum': json2.Any(js_no_limit)
	}
	'complexity':                          {
		'max':     json2.Any(js_no_limit)
		'maximum': json2.Any(js_no_limit)
	}
	'max-depth':                           {
		'max':     json2.Any(js_no_limit)
		'maximum': json2.Any(js_no_limit)
	}
	'max-nested-callbacks':                {
		'max':     json2.Any(js_no_limit)
		'maximum': json2.Any(js_no_limit)
	}
	'max-params':                          {
		'max':     json2.Any(js_no_limit)
		'maximum': json2.Any(js_no_limit)
	}
	'max-statements':                      {
		'max':     json2.Any(js_no_limit)
		'maximum': json2.Any(js_no_limit)
	}
	'perfectionist/*':                     {
		'ignoreCase': json2.Any(false)
	}
	'react/jsx-closing-bracket-location':  {
		'*': json2.Any(false)
	}
	'react/jsx-curly-brace-presence':      {
		'*': json2.Any('ignore')
	}
	'react/jsx-curly-spacing':             {
		'attributes':       json2.Any(false)
		'allowMultiline':   json2.Any(false)
		'*.allowMultiline': json2.Any(false)
	}
	'react/jsx-tag-spacing':               {
		'*': json2.Any('allow')
	}
	'react/jsx-wrap-multilines':           {
		'*': json2.Any(false)
	}
	'react/no-unused-prop-types':          {
		'skipShapeProps': json2.Any(false)
	}
	'svelte/button-has-type':              {
		'*': json2.Any(false)
	}
	'svelte/html-closing-bracket-spacing': {
		'*': json2.Any('ignore')
	}
	'svelte/html-self-closing':            {
		'*': json2.Any('never')
	}
}

// js_no_limit is a limit nothing is over: no number is over undefined.
const js_no_limit = i64(max_int)

// js_hidden_defaults_of are those of a rule, or those of all the rules of its plugin.
fn js_hidden_defaults_of(name string) map[string]json2.Any {
	for key in [name, name.all_before('/') + '/*'] {
		if hidden := js_hidden_defaults[key] {
			return hidden.clone()
		}
	}
	return map[string]json2.Any{}
}

// js_hiding is an option with those values in the place of the properties that are undefined.
fn js_hiding(value json2.Any, hidden map[string]json2.Any, parents []string) json2.Any {
	if !js_is_object(value) || js_class_of(value) != '' {
		return value
	}
	mut out := map[string]json2.Any{}
	for key, item in value.as_map() {
		mut path := parents.clone()
		path << key
		out[key] = if js_is_undefined(item) {
			js_hidden_value(hidden, path) or { item }
		} else {
			js_hiding(item, hidden, path)
		}
	}
	return json2.Any(out)
}

fn js_hidden_value(hidden map[string]json2.Any, path []string) ?json2.Any {
	for place, value in hidden {
		steps := place.split('.')
		if steps.len != path.len {
			continue
		}
		mut fits := true
		for i, step in steps {
			fits = fits && (step == '*' || step == path[i])
		}
		if fits {
			return value
		}
	}
	return none
}

// js_rule_options are the options a rule finds, without marks, when those of a comment have some: the
// ones ESLint puts over the default ones of the meta of the rule, with every property a rule can read
// from them, also of a prototype. A property that is undefined is not there, a Date or a RegExp has no
// properties, and an undefined option is the default one or, among others, null.
fn js_rule_options(name string, options []json2.Any) []json2.Any {
	if !options.any(has_js_marks(it)) {
		return options
	}
	defaults := decoded_default_options(name)
	hidden := js_hidden_defaults_of(name)
	given := if hidden.len > 0 { options.map(js_hiding(it, hidden, [])) } else { options }
	mut merged := options_over_meta_defaults(vue_wrap_schema_name(name), given)
	for merged.len > 0 && js_is_undefined(merged.last()) {
		merged.pop()
	}
	mut out := []json2.Any{cap: merged.len}
	// createRule of typescript-eslint and of @stylistic puts the options over the default ones of the
	// rule itself (applyDefault), where a property that is undefined hides the default one: it keeps
	// its mark for deep_merge (options.v).
	// (naming-convention takes its options as they are).
	created := (name.starts_with(typescript_eslint_prefix) && name != naming_convention)
		|| name.starts_with('@stylistic/')
	for i, option in merged {
		over := if i < defaults.len { defaults[i] } else { json2.Any(json2.null) }
		if js_is_undefined(option) {
			out << over
		} else if created && js_is_object(option) && over is map[string]json2.Any {
			out << js_plain_over(option, over)
		} else {
			out << js_plain(option)
		}
	}
	return out
}

// js_plain is a value without marks.
fn js_plain(value json2.Any) json2.Any {
	if value is []json2.Any {
		return json2.Any(value.map(if js_is_undefined(it) {
			json2.Any(json2.null)
		} else {
			js_plain(it)
		}))
	}
	if value is map[string]json2.Any {
		mut out := map[string]json2.Any{}
		for key in js_for_in(value) {
			if item := js_property(value, key) {
				out[key] = js_plain(item)
			}
		}
		return json2.Any(out)
	}
	return value
}

// js_plain_over is js_plain for options that deepMerge of typescript-eslint puts over `over`: it takes the
// properties of a prototype only where there is a default one.
fn js_plain_over(value json2.Any, over map[string]json2.Any) json2.Any {
	mut out := map[string]json2.Any{}
	own := js_own_properties(value)
	for key in js_for_in(value) {
		if key !in own && key !in over {
			continue
		}
		item := js_property(value, key) or {
			if key in over {
				out[key] = js_undefined()
			}
			continue
		}
		inner := over[key] or { json2.Any(json2.null) }
		out[key] = if js_is_object(item) && inner is map[string]json2.Any {
			js_plain_over(item, inner)
		} else {
			js_plain(item)
		}
	}
	return json2.Any(out)
}
