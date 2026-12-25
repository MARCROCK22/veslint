module svelte

import treesitter

// The props types of the components (src/parser/converts/component-props.ts): the type an attribute,
// a binding or a snippet of a component is given comes from them.

// generic_props_key is GENERIC_PROPS_INFERENCE_KEY: the method of a generic component's value that
// infers its type arguments from the attributes given (virtual_component.v).
const generic_props_key = '\$\$genericProps'

// component_props_type is getComponentPropsType: the props of a component element, narrowed to the
// members of a discriminated union its static attributes select.
fn (c &Conv) component_props_type(element int) string {
	props := c.props_types[element] or { c.declared_props_type(element) }
	static_type := c.static_attributes_type(c.elements[element])
	if static_type == '' {
		return props
	}
	return '(${props} extends infer PROPS ? ([PROPS & ${static_type}] extends [never] ? PROPS : PROPS & ${static_type}) : never)'
}

// declared_props_type is getDeclaredPropsType.
fn (c &Conv) declared_props_type(element int) string {
	return "import('svelte').ComponentProps<typeof ${c.element_name_of(element)}>"
}

// static_attributes_type is getStaticAttributesType: the literal types of the attributes whose
// values are fixed in the markup ('': none).
fn (c &Conv) static_attributes_type(node int) string {
	mut members := []string{}
	for a in c.ca.nodes[node].attributes {
		an := c.ca.nodes[a]
		if an.typ != .attribute {
			continue
		}
		typ := c.static_value_type(an) or { continue }
		members << '${json_quote(an.name)}: ${typ}'
	}
	return if members.len > 0 { '{ ${members.join('; ')} }' } else { '' }
}

// static_value_type is getStaticValueType.
fn (c &Conv) static_value_type(attr CNode) ?string {
	if attr.value_kind == .true_ {
		return 'true'
	}
	if attr.value.all(c.ca.nodes[it].typ == .text) {
		return json_quote(attr.value.map(c.ca.nodes[it].data).join(''))
	}
	// A literal expression such as `mode={"single"}` or `multiple={false}`.
	if attr.value.len == 1 && c.ca.nodes[attr.value[0]].typ == .expression_tag {
		return c.literal_json(c.ca.nodes[attr.value[0]].expression)
	}
	return none
}

// literal_json is JSON.stringify of the value of a string, number or boolean literal.
fn (c &Conv) literal_json(e int) ?string {
	if !c.expr_is_literal(e) {
		return none
	}
	ex := c.ca.exprs[e]
	text := c.code[ex.start..ex.end]
	if text == 'true' || text == 'false' {
		return text
	}
	if text == 'null' {
		return none
	}
	if (text[0] == `"` || text[0] == `'`) && !text.contains('\\') {
		return json_quote(text[1..text.len - 1])
	}
	code := '(${text});'
	parsed := parse_ts(c.parsers.ts, code) or { return none }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		return none
	}
	es := convert_es(parsed, code) or { return none }
	body := es.list(es.root, .body) or { return none }
	if body.len == 0 {
		return none
	}
	literal := es.node(body[0], .expression) or { return none }
	if es.nodes[literal].typ != .literal {
		return none
	}
	value := es.get(literal, .value)
	if value is string {
		return json_quote(value)
	}
	if value is f64 {
		return js_number_string(value)
	}
	return none
}

// prepare_generic_component_props is prepareGenericComponentProps: a statement that calls the
// `$$genericProps` of the component with the attributes given, whose result is its props type when it
// is a generic component. Function attributes are left out: they are typed from the inferred props.
fn (mut c Conv) prepare_generic_component_props(element int) {
	cn := c.ca.nodes[c.elements[element]]
	mut entries := []string{}
	for a in cn.attributes {
		an := c.ca.nodes[a]
		match an.typ {
			.attribute {
				key := json_quote(an.name)
				if an.value_kind == .true_ {
					entries << '${key}:true'
				} else if an.value.len == 1 && c.ca.nodes[an.value[0]].typ == .expression_tag {
					c.push_props_entry(mut entries, '${key}:', c.ca.nodes[an.value[0]].expression)
				} else if an.value.all(c.ca.nodes[it].typ == .text) {
					entries << '${key}:${json_quote(an.value.map(c.ca.nodes[it].data).join(''))}'
				}
			}
			.bind_directive {
				if an.name != 'this' && an.expression >= 0
					&& c.ca.exprs[an.expression].kind != .sequence {
					c.push_props_entry(mut entries, '${json_quote(an.name)}:', an.expression)
				}
			}
			.spread_attribute {
				c.push_props_entry(mut entries, '...', an.expression)
			}
			else {}
		}
	}
	if entries.len == 0 {
		return
	}
	id := c.generate_unique_id('genericProps')
	callee := '(${cn.name} as any as { m: typeof ${cn.name} extends { ${generic_props_key}: infer M } ? M : (props: unknown) => any }).m'
	c.append_prep('const ${id} = ${callee}({${entries.join(',')}});', 'VariableDeclaration')
	c.props_types[element] = '(0 extends 1 & typeof ${id} ? ${c.declared_props_type(element)} : typeof ${id})'
}

fn (c &Conv) push_props_entry(mut entries []string, prefix string, expression int) {
	if c.expr_is_function(expression) {
		return
	}
	ex := c.ca.exprs[expression]
	entries << '${prefix}(${c.code[ex.start..ex.end]})'
}

// expr_is_function: the expression is an ArrowFunctionExpression or a FunctionExpression.
fn (c &Conv) expr_is_function(e int) bool {
	ex := c.ca.exprs[e]
	if ex.kind == .arrow {
		return true
	}
	if ex.kind != .other {
		return false
	}
	text := c.code[ex.start..ex.end]
	if !text.starts_with('function') && !text.starts_with('async') {
		return false
	}
	code := '(${text});'
	parsed := parse_ts(c.parsers.ts, code) or { return false }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		return false
	}
	es := convert_es(parsed, code) or { return false }
	body := es.list(es.root, .body) or { return false }
	if body.len == 0 {
		return false
	}
	expression := es.node(body[0], .expression) or { return false }
	return es.nodes[expression].typ in [.arrow_function_expression, .function_expression]
}
