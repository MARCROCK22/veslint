module rules

import math

// Port of the `jsx-a11y/aria-proptypes` rule of eslint-plugin-jsx-a11y 6.10.2: the values of the
// `aria-*` attributes are of their type.

fn japt_message(name string, attribute &JxtAria) string {
	expected := match attribute.typ {
		'tristate' { 'a boolean or the string "mixed"' }
		'token' { 'a single token from the following: ${attribute.values.join(',')}' }
		'tokenlist' {
			'a list of one or more tokens from the following: ${attribute.values.join(',')}'
		}
		// These two have no full stop.
		'idlist' {
			return 'The value for ${name} must be a list of strings that represent DOM element IDs (idlist)'
		}
		'id' { return 'The value for ${name} must be a string that represents a DOM element ID' }
		else { 'a ${attribute.typ}' }
	}
	return 'The value for ${name} must be ${expected}.'
}

// japt_is_valid is validityCheck.
fn japt_is_valid(value JsAny, attribute &JxtAria) !bool {
	match attribute.typ {
		'boolean' {
			return value.kind == .boolean_
		}
		'string', 'id', 'idlist' {
			return value.kind == .string_
		}
		'tristate' {
			return value.kind == .boolean_ || jau_is_string(value, 'mixed')
		}
		'integer', 'number' {
			if value.kind == .boolean_ {
				return false
			}
			if value.kind == .bigint_ {
				return true
			}
			number := stv_to_number(value) or { return jau_throws() }
			return !math.is_nan(number)
		}
		'token' {
			if value.kind == .boolean_ {
				return value.boolean in attribute.booleans
			}
			text := jau_lower(jau_string(value) or { return false })
			// The values `true` and `false` are booleans.
			return text in attribute.values
				&& (attribute.booleans.len == 0 || text !in ['true', 'false'])
		}
		'tokenlist' {
			text := jau_string(value) or { return false }
			return text.split(' ').all(jau_lower(it) in attribute.values)
		}
		else {
			return false
		}
	}
}

fn japt_check(mut c Checker, mut r JxaRule, node int) ! {
	name := jau_prop_name(r.t, node)
	normalized := jau_lower(name)
	if !normalized.starts_with('aria-') {
		return
	}
	for attribute in jxt_aria {
		if attribute.name != normalized {
			continue
		}
		prop := jau_attribute(r.t, node)
		if jxa_is_nullish(c.jau_prop_value(r.t, prop)!) {
			return
		}
		value := c.jau_literal_prop_value(r.t, prop)!
		if value.kind == .null_ || japt_is_valid(value, attribute)!
			|| (attribute.allow_undefined && value.kind == .undefined_) {
			return
		}
		c.jxa_report(mut r, node, japt_message(name, attribute))
		return
	}
}

fn (mut c Checker) lint_jsx_a11y_aria_proptypes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_aria_proptypes, root, abs_path, japt_check, mut stats)
}
