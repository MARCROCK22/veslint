module rules

// Port of the `jsx-a11y/autocomplete-valid` rule of eslint-plugin-jsx-a11y 6.10.2, which runs the
// rule `autocomplete-valid` of axe-core 4.14.1 on an `<input>` with the same `autocomplete` and
// `type`: the value of `autocomplete` is one of HTML.

const jacv_message = 'the autocomplete attribute is incorrectly formatted'

// The terms of axe-core, with the ones of the options it gives to the check.
const jacv_state_terms = ['none', 'false', 'true', 'disabled', 'enabled', 'undefined', 'null',
	'xoff', 'xon', 'on', 'off']
const jacv_ignored_values = ['text', 'pronouns', 'gender', 'message', 'content']
const jacv_standalone_terms = ['name', 'honorific-prefix', 'given-name', 'additional-name',
	'family-name', 'honorific-suffix', 'nickname', 'username', 'new-password', 'current-password',
	'organization-title', 'organization', 'street-address', 'address-line1', 'address-line2',
	'address-line3', 'address-level4', 'address-level3', 'address-level2', 'address-level1', 'country',
	'country-name', 'postal-code', 'cc-name', 'cc-given-name', 'cc-additional-name', 'cc-family-name',
	'cc-number', 'cc-exp', 'cc-exp-month', 'cc-exp-year', 'cc-csc', 'cc-type', 'transaction-currency',
	'transaction-amount', 'language', 'bday', 'bday-day', 'bday-month', 'bday-year', 'sex', 'url',
	'photo', 'one-time-code']
const jacv_qualifiers = ['home', 'work', 'mobile', 'fax', 'pager']
const jacv_qualified_terms = ['tel', 'tel-country-code', 'tel-national', 'tel-area-code', 'tel-local',
	'tel-local-prefix', 'tel-local-suffix', 'tel-extension', 'email', 'impp']
const jacv_locations = ['billing', 'shipping']

// jacv_is_valid is isValidAutocomplete, true also for the values the check is not sure of.
fn jacv_is_valid(autocomplete string) bool {
	value := js_trim(jau_lower(autocomplete))
	if value == '' || value in jacv_state_terms {
		return true
	}
	mut terms := vue_split_whitespace(value)
	if terms.last() == 'webauthn' {
		terms.pop()
		if terms.len == 0 {
			return false
		}
	}
	if terms[0].starts_with('section-') && terms[0].len > 8 {
		terms.delete(0)
	}
	if terms.len > 0 && terms[0] in jacv_locations {
		terms.delete(0)
	}
	mut standalone := true
	if terms.len > 0 && terms[0] in jacv_qualifiers {
		terms.delete(0)
		standalone = false
	}
	if terms.len != 1 {
		return false
	}
	return terms[0] in jacv_ignored_values || terms[0] in jacv_qualified_terms
		|| (standalone && terms[0] in jacv_standalone_terms)
}

fn jacv_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	tag := c.jxa_tag(mut r, node)!
	attributes := jau_attributes(t, node)
	autocomplete := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'autocomplete'))!
	text := jau_string(autocomplete) or { return }
	if tag != 'input' && tag !in r.jxa_list('inputComponents') {
		return
	}
	// axe-core throws for a type that is not a text.
	typ := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'type'))!
	input_type := if stv_to_boolean(typ) { jau_string(typ) or { return jau_throws() } } else { '' }
	if jau_lower(input_type) !in ['submit', 'reset', 'button', 'hidden'] && !jacv_is_valid(text) {
		c.jxa_report(mut r, node, jacv_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_autocomplete_valid(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_autocomplete_valid, root, abs_path, jacv_check, mut stats)
}
