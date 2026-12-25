module rules

import estree
import jsregexp

// What the rules of eslint-plugin-unicorn 81.0.2 about the web platform share: JSX attributes, URL
// objects, CSS values and the shorthand properties of CSS.

// unweb_js_lower ports `string.toLowerCase()`.
fn unweb_js_lower(s string) string {
	return stv_units_string(jsregexp.js_to_lower(utf16_units(s)))
}

// ---- JSX attributes

// unweb_jsx_name is the name of a JSXIdentifier, empty for a member or namespaced name.
fn unweb_jsx_name(t &estree.EsTree, node int) string {
	return if un_is_type(t, node, .jsx_identifier) { t.string_of(node, .name) or { '' } } else { '' }
}

// unweb_jsx_attribute_name is the plain name of a JSXAttribute; empty for a namespaced one and for a
// spread.
fn unweb_jsx_attribute_name(t &estree.EsTree, attribute int) string {
	return if t.typ(attribute) == .jsx_attribute {
		unweb_jsx_name(t, t.node(attribute, .name) or { -1 })
	} else {
		''
	}
}

// unweb_static_string is the value of a found string.
fn unweb_static_string(result ?StaticValue) ?string {
	found := result?
	return if found.value.kind == .string_ { stv_units_string(found.value.units) } else { none }
}

// unweb_jsx_string_value is the string of a JSX attribute: a string literal, or an expression
// container whose value in the control flow is a string.
fn (mut c Checker) unweb_jsx_string_value(mut ctx UnCtx, attribute int) ?string {
	t := ctx.t
	value := t.node(attribute, .value)?
	if un_is_string_literal(t, value) {
		return un_static_string_value(t, value)
	}
	if t.typ(value) != .jsx_expression_container {
		return none
	}
	return unweb_static_string(c.un_static_value_for_control_flow(mut ctx, t.node(value,
		.expression)?))
}
