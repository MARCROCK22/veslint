module rules

import estree
import json2
import jsregexp
import math.big

// Port of jsx-ast-utils 3.3.5, which the rules of eslint-plugin-react and eslint-plugin-jsx-a11y
// read the attributes of an element with (prefix jau_), on the ESTree of typescript-eslint's
// parser: getProp, hasProp, hasAnyProp, propName, elementType, getPropValue and
// getLiteralPropValue. A value is the JavaScript value the package gives (a JsAny, with the
// semantics of static_value.v), which is not what the code would give when it runs: a name is the
// text of the name, a call the text of the call. An error is an exception of the package: ESLint
// stops at it, and a rule gives no findings for the file.

// JauAttribute is a JSXAttribute, as getProp gives it.
struct JauAttribute {
	found bool
	// node is the attribute, or the property of the spread object: what a report of it is on.
	node int = -1
	// value is its value, -1 for null (`<a b />`). The one of a property of a spread object
	// (`{...{ b: 1 }}`) is the value of the property.
	value       int = -1
	from_spread bool
}

// jau_json_strings are the strings of a list of a setting or an option, none for another value.
fn jau_json_strings(value json2.Any) []string {
	mut out := []string{}
	if value is []json2.Any {
		for item in value {
			if item is string {
				out << item
			}
		}
	}
	return out
}

// jau_attributes are the attributes of a JSXOpeningElement.
fn jau_attributes(t &estree.EsTree, opening int) []int {
	return t.list(opening, .attributes) or { [] }
}

// jau_upper is String.prototype.toUpperCase.
fn jau_upper(s string) string {
	if s.is_pure_ascii() {
		return s.to_upper_ascii()
	}
	return utf16_to_string(jsregexp.js_to_upper(utf16_units(s)))
}

// jau_same_name: the name in upper case is `upper`.
fn jau_same_name(name string, upper string) bool {
	for i in 0 .. name.len {
		c := name[i]
		if c >= 0x80 {
			return jau_upper(name) == upper
		}
		if i >= upper.len || (if c >= `a` && c <= `z` { c - 32 } else { c }) != upper[i] {
			// What follows may have another length in upper case, but not this character.
			return false
		}
	}
	return name.len == upper.len
}

// jau_lower is String.prototype.toLowerCase.
fn jau_lower(s string) string {
	if s.is_pure_ascii() {
		return s.to_lower_ascii()
	}
	return utf16_to_string(jsregexp.js_to_lower(utf16_units(s)))
}

// jau_prop_name is propName: `a`, or `a:b`.
fn jau_prop_name(t &estree.EsTree, attribute int) string {
	return jau_tag_name(t, rh_child(t, attribute, .name))
}

fn jau_tag_name(t &estree.EsTree, name int) string {
	if rh_is(t, name, .jsx_namespaced_name) {
		return '${rh_name(t, rh_child(t, name, .namespace))}:${rh_name(t, rh_child(t, name, .name))}'
	}
	return rh_name(t, name)
}

// jau_element_type is elementType of a JSXOpeningElement: `a`, `A.b.c`, `a:b`.
fn jau_element_type(t &estree.EsTree, opening int) string {
	mut name := rh_child(t, opening, .name)
	mut members := ''
	for rh_is(t, name, .jsx_member_expression) {
		members = '.${rh_name(t, rh_child(t, name, .property))}${members}'
		name = rh_child(t, name, .object)
	}
	if members != '' && rh_is(t, name, .jsx_namespaced_name) {
		return 'undefined${members}'
	}
	return jau_tag_name(t, name) + members
}

// jau_attribute is an attribute of an element as getProp gives it; a spread one has no value.
fn jau_attribute(t &estree.EsTree, attribute int) JauAttribute {
	if t.typ(attribute) != .jsx_attribute {
		return JauAttribute{}
	}
	return JauAttribute{
		found: true
		node:  attribute
		value: rh_child(t, attribute, .value)
	}
}

// jau_get_prop is getProp: the first attribute with that name, in any case; also a property of an
// object literal that is spread.
fn jau_get_prop(t &estree.EsTree, attributes []int, prop string) JauAttribute {
	name := jau_upper(prop)
	for attribute in attributes {
		if t.typ(attribute) == .jsx_spread_attribute {
			argument := rh_child(t, attribute, .argument)
			if !rh_is(t, argument, .object_expression) || name == 'KEY' {
				continue
			}
			for property in t.list(argument, .properties) or { []int{} } {
				key := rh_child(t, property, .key)
				if t.typ(property) == .property && rh_is(t, key, .identifier)
					&& jau_same_name(rh_name(t, key), name) {
					return JauAttribute{
						found:       true
						node:        property
						value:       rh_child(t, property, .value)
						from_spread: true
					}
				}
			}
			continue
		}
		if jau_same_name(jau_prop_name(t, attribute), name) {
			return jau_attribute(t, attribute)
		}
	}
	return JauAttribute{}
}

// jau_has_prop is hasProp with its default options: in any case, and not in what is spread.
fn jau_has_prop(t &estree.EsTree, attributes []int, prop string) bool {
	name := jau_upper(prop)
	return attributes.any(t.typ(it) != .jsx_spread_attribute
		&& jau_same_name(jau_prop_name(t, it), name))
}

// jau_has_any_prop is hasAnyProp.
fn jau_has_any_prop(t &estree.EsTree, attributes []int, props []string) bool {
	return props.any(jau_has_prop(t, attributes, it))
}

// jau_prop_value is getPropValue.
fn (mut c Checker) jau_prop_value(t &estree.EsTree, attribute JauAttribute) !JsAny {
	return c.jau_attribute_value(t, attribute, false)
}

// jau_literal_prop_value is getLiteralPropValue: null for what is not a literal.
fn (mut c Checker) jau_literal_prop_value(t &estree.EsTree, attribute JauAttribute) !JsAny {
	return c.jau_attribute_value(t, attribute, true)
}

fn (mut c Checker) jau_attribute_value(t &estree.EsTree, attribute JauAttribute, literal bool) !JsAny {
	if !attribute.found {
		return js_any_undefined()
	}
	if attribute.value < 0 {
		return js_any_bool(true)
	}
	mut ctx := &StvContext{}
	typ := t.typ(attribute.value)
	if typ == .literal {
		return c.jau_literal(t, attribute.value, mut ctx)
	}
	expression := if attribute.from_spread {
		attribute.value
	} else if typ == .jsx_expression_container {
		rh_child(t, attribute.value, .expression)
	} else {
		// An element as the value of an attribute.
		return if literal && typ == .jsx_element {
			jau_null()
		} else {
			c.jau_child_value(t, attribute.value, mut ctx)!
		}
	}
	if literal {
		return c.jau_extract_literal(t, expression, mut ctx)
	}
	return c.jau_extract(t, expression, mut ctx)
}

fn jau_null() JsAny {
	return js_any_null()
}

fn jau_throws() IError {
	return error('jsx-ast-utils throws')
}

// jau_is_string: the value is a string with that text.
fn jau_is_string(v JsAny, text string) bool {
	return v.kind == .string_ && js_string_text(v) == text
}

// jau_string is the text of a value that is a string.
fn jau_string(v JsAny) ?string {
	return if v.kind == .string_ { js_string_text(v) } else { none }
}

// jau_plus is `a + b`.
fn jau_plus(a JsAny, b JsAny) !JsAny {
	return stv_binary_operation('+', a, b) or { return jau_throws() }
}

// jau_concat is `a + b + c…`.
fn jau_concat(parts ...JsAny) !JsAny {
	mut out := parts[0]
	for part in parts[1..] {
		out = jau_plus(out, part)!
	}
	return out
}

// jau_child_value is getValue of values/index.js: of the value of an attribute, or of a child.
fn (mut c Checker) jau_child_value(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	match t.typ(node) {
		.literal {
			return c.jau_literal(t, node, mut ctx)
		}
		.jsx_text {
			return js_any_text(t.string_of(node, .raw) or { '' })
		}
		.jsx_expression_container {
			return c.jau_value(t, node, mut ctx)
		}
		.jsx_element {
			return c.jau_element(t, node, mut ctx)
		}
		.jsx_fragment {
			children := t.list(node, .children) or { []int{} }
			return js_any_text('<>${c.jau_children(t, children, mut ctx)!}</>')
		}
		else {
			return jau_throws()
		}
	}
}

fn (mut c Checker) jau_children(t &estree.EsTree, children []int, mut ctx StvContext) !string {
	mut values := []JsAny{}
	for child in children {
		values << c.jau_child_value(t, child, mut ctx)!
	}
	joined := ctx.realm.array_join(js_new_array(values), js_any_text(''), none) or {
		return jau_throws()
	}
	return js_string_text(joined)
}

// jau_element is the text of an element: `<a />`, `<a>text</a>`.
fn (mut c Checker) jau_element(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	opening := rh_child(t, node, .opening_element)
	name := rh_child(t, opening, .name)
	tag := match t.typ(name) {
		.jsx_member_expression { 'undefined' }
		.jsx_namespaced_name { '[object Object]' }
		else { rh_name(t, name) }
	}
	if t.flag(opening, .self_closing) or { false } {
		return js_any_text('<${tag} />')
	}
	children := t.list(node, .children) or { []int{} }
	return js_any_text('<${tag}>${c.jau_children(t, children, mut ctx)!}</${tag}>')
}

// jau_raw_literal is `node.value` of a Literal.
fn (mut c Checker) jau_raw_literal(t &estree.EsTree, node int, mut ctx StvContext) JsAny {
	value := t.get(node, .value)
	return match value {
		string {
			js_any_text(value)
		}
		f64 {
			js_any_number(value)
		}
		bool {
			js_any_bool(value)
		}
		estree.BigIntValue {
			js_any_bigint(js_bigint(value.digits) or { return jau_null() })
		}
		estree.RegExpValue {
			ts := t.ts_node(node) or { return jau_null() }
			found := c.stv_literal(ts, mut ctx)
			if found.found { found.value } else { jau_null() }
		}
		else {
			jau_null()
		}
	}
}

// jau_literal is the extractor of a Literal: the strings `true` and `false` are booleans.
fn (mut c Checker) jau_literal(t &estree.EsTree, node int, mut ctx StvContext) JsAny {
	value := c.jau_raw_literal(t, node, mut ctx)
	if text := jau_string(value) {
		match text.to_lower_ascii() {
			'true' { return js_any_bool(true) }
			'false' { return js_any_bool(false) }
			else {}
		}
	}
	return value
}

// jau_value is extract of values/expressions/index.js, as the extractors call it for a part of an
// expression: a node with an `expression` (a container, `a!`, `a as T`, `a?.b`) is that one.
fn (mut c Checker) jau_value(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	if inner := t.node(node, .expression) {
		return c.jau_extract(t, inner, mut ctx)
	}
	return c.jau_extract(t, node, mut ctx)
}

// jau_extract is the extractor of the type of an expression.
fn (mut c Checker) jau_extract(t &estree.EsTree, start int, mut ctx StvContext) !JsAny {
	mut node := start
	mut typ := t.typ(node)
	if rh_is(t, rh_child(t, node, .object), .ts_non_null_expression) {
		return c.jau_non_null(t, node, mut ctx)
	}
	for typ == .ts_as_expression {
		typ = t.typ(node)
		if inner := t.node(node, .expression) {
			node = inner
		}
	}
	match typ {
		.identifier {
			name := rh_name(t, node)
			if name in ['Array', 'Date', 'Infinity', 'Math', 'Number', 'Object', 'String', 'undefined'] {
				return stv_builtin_global(name) or { js_any_text(name) }
			}
			return js_any_text(name)
		}
		.literal {
			return c.jau_literal(t, node, mut ctx)
		}
		.jsx_element, .jsx_fragment, .jsx_text {
			return c.jau_child_value(t, node, mut ctx)
		}
		.tagged_template_expression {
			return c.jau_template(t, rh_child(t, node, .quasi))
		}
		.template_literal {
			return c.jau_template(t, node)
		}
		.arrow_function_expression, .function_expression {
			return jau_function()
		}
		.logical_expression {
			left := c.jau_value(t, rh_child(t, node, .left), mut ctx)!
			right := c.jau_value(t, rh_child(t, node, .right), mut ctx)!
			take_right := match t.string_of(node, .operator) or { '' } {
				'&&' { stv_to_boolean(left) }
				'??' { stv_is_nullish(left) }
				else { !stv_to_boolean(left) }
			}
			return if take_right { right } else { left }
		}
		.member_expression {
			object := c.jau_value(t, rh_child(t, node, .object), mut ctx)!
			property := c.jau_value(t, rh_child(t, node, .property), mut ctx)!
			return jau_concat(js_any_text(''), object, js_any_text(if t.flag(node, .optional) or {
				false
			}
			{
				'?.'
			} else {
				'.'
			}), property)
		}
		// Reached through `as`, with the expression inside the chain.
		.chain_expression {
			return c.jau_value(t, node, mut ctx)
		}
		.call_expression {
			return c.jau_call(t, node, mut ctx)
		}
		.unary_expression {
			return c.jau_unary(t, node, mut ctx)
		}
		.this_expression {
			return js_any_text('this')
		}
		.conditional_expression {
			test := c.jau_value(t, rh_child(t, node, .test), mut ctx)!
			branch := if stv_to_boolean(test) {
				rh_child(t, node, .consequent)
			} else {
				rh_child(t, node, .alternate)
			}
			return c.jau_value(t, branch, mut ctx)
		}
		.binary_expression {
			return c.jau_binary(t, node, mut ctx)
		}
		.object_expression {
			return c.jau_object(t, node, mut ctx)
		}
		.new_expression {
			return js_new_object()
		}
		.update_expression {
			value := c.jau_value(t, rh_child(t, node, .argument), mut ctx)!
			old := ctx.realm.to_numeric(value) or { return jau_throws() }
			if t.flag(node, .prefix) or { false } {
				one := if old.kind == .bigint_ {
					js_any_bigint(big.one_int)
				} else {
					js_any_number(1)
				}
				operator := if t.string_of(node, .operator) or { '' } == '++' { '+' } else { '-' }
				return ctx.realm.numeric(operator, old, one) or { return jau_throws() }
			}
			return old
		}
		.array_expression {
			return c.jau_list(t, t.list(node, .elements) or { []int{} }, mut ctx)
		}
		.sequence_expression {
			return c.jau_list(t, t.list(node, .expressions) or { []int{} }, mut ctx)
		}
		.spread_element {
			return js_any_undefined()
		}
		.ts_non_null_expression {
			return c.jau_non_null(t, node, mut ctx)
		}
		.assignment_expression {
			left := c.jau_value(t, rh_child(t, node, .left), mut ctx)!
			right := c.jau_value(t, rh_child(t, node, .right), mut ctx)!
			return jau_concat(left, js_any_text(' '), js_any_text(t.string_of(node, .operator) or {
				''
			}), js_any_text(' '), right)
		}
		else {
			return jau_null()
		}
	}
}

fn (mut c Checker) jau_list(t &estree.EsTree, nodes []int, mut ctx StvContext) !JsAny {
	mut elements := []JsAny{cap: nodes.len}
	for node in nodes {
		elements << if node < 0 { js_any_undefined() } else { c.jau_value(t, node, mut ctx)! }
	}
	return js_new_array(elements)
}

// jau_function is the value of a function: the one that jsx-ast-utils' extractor of a
// FunctionExpression returns, whatever the function of the code is.
fn jau_function() JsAny {
	object := js_new_object()
	return js_object_of(&JsObject{
		kind:  .function_
		name:  'source function () {\n    return value;\n  }'
		proto: js_builtin_ref('Function.prototype')
		keys:  ['length', 'name', 'prototype']
		slots: [
			JsSlot{
				value: js_any_number(0)
				flags: js_configurable
			},
			JsSlot{
				value: js_any_text('')
				flags: js_configurable
			},
			JsSlot{
				value: object
				flags: js_writable
			},
		]
	})
}

// jau_template is the text of a template: a name is `{name}`, another expression `{itsType}`.
fn (mut c Checker) jau_template(t &estree.EsTree, node int) !JsAny {
	expressions := t.list(node, .expressions) or { []int{} }
	mut out := ''
	for i, quasi in t.list(node, .quasis) or { []int{} } {
		value := t.get(quasi, .value)
		if value is estree.TemplateValue {
			out += value.raw
		}
		if i >= expressions.len {
			continue
		}
		expression := expressions[i]
		match t.typ(expression) {
			.identifier {
				name := rh_name(t, expression)
				out += if name == 'undefined' { name } else { '{${name}}' }
			}
			.literal {
				// `value.raw` of a null.
				if t.get(expression, .value) is estree.Null {
					return jau_throws()
				}
			}
			else {
				typ := t.typ(expression).type_name()
				if typ.contains('Expression') {
					out += '{${typ}}'
				}
			}
		}
	}
	return js_any_text(out)
}

fn (mut c Checker) jau_call(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	arguments := c.jau_list(t, t.list(node, .arguments) or { []int{} }, mut ctx)!
	joined := ctx.realm.array_join(arguments, js_any_text(', '), none) or { return jau_throws() }
	callee := c.jau_value(t, rh_child(t, node, .callee), mut ctx)!
	open := if t.flag(node, .optional) or { false } { '?.(' } else { '(' }
	return jau_concat(js_any_text(''), callee, js_any_text(open), joined,
		js_any_text(')'))
}

fn (mut c Checker) jau_unary(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	operator := t.string_of(node, .operator) or { '' }
	if operator == 'delete' {
		return js_any_bool(true)
	}
	if operator !in ['-', '+', '!', '~'] {
		return js_any_undefined()
	}
	value := c.jau_value(t, rh_child(t, node, .argument), mut ctx)!
	if operator == '!' {
		return js_any_bool(!stv_to_boolean(value))
	}
	return match operator {
		'+' { js_any_number(ctx.realm.to_number(value) or { return jau_throws() }) }
		'-' { ctx.realm.negate(value) or { return jau_throws() } }
		else { ctx.realm.complement(value) or { return jau_throws() } }
	}
}

fn (mut c Checker) jau_binary(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	left := c.jau_value(t, rh_child(t, node, .left), mut ctx)!
	right := c.jau_value(t, rh_child(t, node, .right), mut ctx)!
	operator := t.string_of(node, .operator) or { '' }
	match operator {
		'**' {
			return js_any_undefined()
		}
		'in' {
			if !stv_is_object(right) {
				return js_any_bool(false)
			}
			key := ctx.realm.to_key(left) or { return js_any_bool(false) }
			return js_any_bool(ctx.realm.has(right, key))
		}
		'instanceof' {
			if right.kind != .function_ {
				return js_any_bool(false)
			}
			return js_any_bool(ctx.realm.has_instance(right, left) or { return jau_throws() })
		}
		else {
			return ctx.realm.binary(operator, left, right) or { return jau_throws() }
		}
	}
}

// jau_object is the extractor of an ObjectExpression, which makes each time a new object with
// Object.assign: a `__proto__` is the prototype only when nothing comes after it.
fn (mut c Checker) jau_object(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	mut object := js_new_object()
	for property in t.list(node, .properties) or { []int{} } {
		mut added := js_new_object()
		if t.typ(property) == .spread_element {
			argument := rh_child(t, property, .argument)
			if !rh_is(t, argument, .object_expression) {
				continue
			}
			added = c.jau_object(t, argument, mut ctx)!
		} else {
			key := c.jau_value(t, rh_child(t, property, .key), mut ctx)!
			value := c.jau_value(t, rh_child(t, property, .value), mut ctx)!
			name := ctx.realm.to_key(key) or { return jau_throws() }
			ctx.realm.create(added, name, value) or { return jau_throws() }
		}
		next := js_new_object()
		ctx.realm.assign(next, object) or { return jau_throws() }
		ctx.realm.assign(next, added) or { return jau_throws() }
		object = next
	}
	return object
}

// jau_non_null is the extractor of `a!` and of a member of it: the text of the code.
fn (mut c Checker) jau_non_null(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	match t.typ(node) {
		.identifier {
			return js_any_text(rh_name(t, node))
		}
		.literal {
			return c.jau_raw_literal(t, node, mut ctx)
		}
		.ts_as_expression {
			return c.jau_non_null(t, rh_child(t, node, .expression), mut ctx)
		}
		.call_expression {
			return c.jau_call(t, node, mut ctx)
		}
		.this_expression {
			return js_any_text('this')
		}
		.ts_non_null_expression {
			return jau_plus(c.jau_non_null(t, rh_child(t, node, .expression), mut ctx)!,
				js_any_text('!'))
		}
		.member_expression {
			object := c.jau_non_null(t, rh_child(t, node, .object), mut ctx)!
			property := c.jau_non_null(t, rh_child(t, node, .property), mut ctx)!
			optional := t.flag(node, .optional) or { false }
			if t.flag(node, .computed) or { false } {
				return jau_concat(object, js_any_text(if optional { '?.[' } else { '[' }),
					property, js_any_text(']'))
			}
			return jau_concat(object, js_any_text(if optional { '?.' } else { '.' }), property)
		}
		else {
			mut inner := rh_child(t, node, .expression)
			for inner >= 0 {
				if t.typ(inner) == .identifier {
					return js_any_text(rh_name(t, inner))
				}
				inner = rh_child(t, inner, .expression)
			}
			return js_any_text('')
		}
	}
}

// jau_extract_literal is extractLiteral: null for what is not a literal.
fn (mut c Checker) jau_extract_literal(t &estree.EsTree, node int, mut ctx StvContext) !JsAny {
	match t.typ(node) {
		.literal {
			value := c.jau_literal(t, node, mut ctx)
			return if value.kind == .null_ { js_any_text('null') } else { value }
		}
		.identifier {
			return if rh_name(t, node) == 'undefined' { js_any_undefined() } else { jau_null() }
		}
		.tagged_template_expression, .template_literal, .assignment_expression {
			return c.jau_extract(t, node, mut ctx)
		}
		.unary_expression, .update_expression {
			value := c.jau_extract(t, node, mut ctx)!
			return if value.kind == .undefined_ { jau_null() } else { value }
		}
		.array_expression {
			value := c.jau_extract(t, node, mut ctx)!
			return js_new_array(js_elements(value).filter(it.kind != .null_))
		}
		else {
			return jau_null()
		}
	}
}
