module rules

import estree
import json2

// Helpers shared by the ports of the `jsx-a11y/*` rules of eslint-plugin-jsx-a11y 6.10.2 (its
// src/util, prefix jxa_), on jsx_ast_utils.v.

// JxaSettings are the settings `jsx-a11y` that getElementType reads.
struct JxaSettings {
	polymorphic_prop string
	// allow_list are the elements polymorphicPropName is for; all of them when it is not `set`.
	allow_list_set bool
	allow_list     []string
	components     map[string]json2.Any
}

fn (c &Checker) jxa_settings() JxaSettings {
	settings := (c.settings['jsx-a11y'] or { return JxaSettings{} }).as_map()
	prop := settings['polymorphicPropName'] or { json2.Any('') }
	list := settings['polymorphicAllowList'] or { json2.Any(json2.null) }
	components := settings['components'] or { json2.Any(json2.null) }
	return JxaSettings{
		polymorphic_prop: if prop is string { prop } else { '' }
		allow_list_set:   list is []json2.Any
		allow_list:       jau_json_strings(list)
		components:       if components is map[string]json2.Any {
			components.clone()
		} else {
			map[string]json2.Any{}
		}
	}
}

// jxa_element_type is getElementType: the name of the element, or the one it stands for (the prop
// polymorphicPropName, the setting components). It is a string but for a polymorphic prop with
// another value (`<a as />`).
fn (mut c Checker) jxa_element_type(t &estree.EsTree, opening int, settings &JxaSettings) !JsAny {
	mut typ := js_any_text(jau_element_type(t, opening))
	if settings.polymorphic_prop != '' {
		prop := jau_get_prop(t, jau_attributes(t, opening), settings.polymorphic_prop)
		value := c.jau_literal_prop_value(t, prop)!
		if stv_to_boolean(value)
			&& (!settings.allow_list_set || jau_element_type(t, opening) in settings.allow_list) {
			typ = value
		}
	}
	if settings.components.len > 0 {
		key := stv_to_string(typ) or { return jau_throws() }
		if component := settings.components[stv_units_string(key)] {
			return if component is string { js_any_text(component) } else { js_any_undefined() }
		}
	}
	return typ
}

// jxa_is_presentation_role is isPresentationRole: `role` is the literal `presentation` or `none`.
fn (mut c Checker) jxa_is_presentation_role(t &estree.EsTree, attributes []int) !bool {
	role := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'role'))!
	return jau_string(role) or { '' } in ['presentation', 'none']
}

// jxa_is_hidden is isHiddenFromScreenReader: `aria-hidden` is true, or an `<input type="hidden">`.
fn (mut c Checker) jxa_is_hidden(t &estree.EsTree, element_type JsAny, attributes []int) !bool {
	typ := jau_string(element_type) or { return jau_throws() }
	if jau_upper(typ) == 'INPUT' {
		value := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'type'))!
		if stv_to_boolean(value) {
			// A TypeError for what is not a string (`<input type />`).
			if jau_upper(jau_string(value) or { return jau_throws() }) == 'HIDDEN' {
				return true
			}
		}
	}
	hidden := c.jau_prop_value(t, jau_get_prop(t, attributes, 'aria-hidden'))!
	return hidden.kind == .boolean_ && hidden.boolean
}

// jxa_has_accessible_child is hasAccessibleChild of a JSXElement.
fn (mut c Checker) jxa_has_accessible_child(t &estree.EsTree, element int, settings &JxaSettings) !bool {
	for child in t.list(element, .children) or { []int{} } {
		accessible := match t.typ(child) {
			.jsx_text {
				(t.string_of(child, .value) or { '' }) != ''
			}
			.jsx_element {
				opening := rh_child(t, child, .opening_element)
				typ := c.jxa_element_type(t, opening, settings)!
				!c.jxa_is_hidden(t, typ, jau_attributes(t, opening))!
			}
			.jsx_expression_container {
				expression := rh_child(t, child, .expression)
				!rh_is(t, expression, .identifier) || rh_name(t, expression) != 'undefined'
			}
			else {
				false
			}
		}
		if accessible {
			return true
		}
	}
	return jau_has_any_prop(t, jau_attributes(t, rh_child(t, element, .opening_element)), [
		'dangerouslySetInnerHTML',
		'children',
	])
}
