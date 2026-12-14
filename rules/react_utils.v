module rules

import json2

// Helpers shared by the ports of the `react/*` rules of eslint-plugin-react 7.37.5 (its lib/util,
// prefix rea_).

// rea_setting is a setting of `settings.react` that is a string, '' for none.
fn (c &Checker) rea_setting(name string) string {
	value := (c.settings['react'] or { return '' }).as_map()[name] or { return '' }
	return if value is string { value } else { '' }
}

// rea_is_identifier is JS_IDENTIFIER_REGEX, which knows no reserved word nor Unicode.
fn rea_is_identifier(name string) bool {
	if name == '' || name[0].is_digit() {
		return false
	}
	return name.bytes().all(it.is_alnum() || it == `_` || it == `$`)
}

// rea_pragma is getFromContext: the pragma of the first comment with `@jsx Name`, of the setting
// `pragma`, or React.
fn (mut c Checker) rea_pragma(root C.vt_node) !string {
	annotation := c.cached_js_regex(r'@jsx\s+([^\s]+)', '')!
	mut pragma := c.rea_setting('pragma')
	for comment in c.ec_comments(root) {
		if !comment.value.contains('@jsx') {
			continue
		}
		units := utf16_units(comment.value)
		found, _, _, groups := annotation.exec(units, 0) or { continue }
		if found && groups.len > 3 {
			pragma = utf16_to_string(units[groups[2]..groups[3]]).all_before('.')
			break
		}
	}
	return if rea_is_identifier(pragma) { pragma } else { 'React' }
}

// rea_fragment_pragma is getFragmentFromContext: the setting `fragment`, or Fragment.
fn (c &Checker) rea_fragment_pragma() !string {
	pragma := c.rea_setting('fragment')
	if pragma == '' {
		return 'Fragment'
	}
	if !rea_is_identifier(pragma) {
		return error('Fragment pragma ${pragma} is not a valid identifier')
	}
	return pragma
}

// rea_link_components is getLinkComponents (`linkComponents`, `a`, `linkAttribute`, `href`) and
// getFormComponents (`formComponents`, `form`, `formAttribute`, `action`): the attributes with the
// address of each component.
fn (c &Checker) rea_link_components(setting string, element string, attribute_key string, attribute string) map[string][]string {
	mut components := {
		element: [attribute]
	}
	value := c.settings[setting] or { return components }
	for item in if value is []json2.Any { value } else { [value] } {
		if item is string {
			components[item] = [attribute]
		} else if item is map[string]json2.Any {
			name := item['name'] or { continue }
			attributes := item[attribute_key] or { json2.Any(json2.null) }
			if name is string {
				components[name] = if attributes is string {
					[attributes]
				} else {
					jau_json_strings(attributes)
				}
			}
		}
	}
	return components
}
