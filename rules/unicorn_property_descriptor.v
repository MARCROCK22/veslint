module rules

import estree

// Port of rules/shared/property-descriptor.js of eslint-plugin-unicorn 81.0.2: the descriptors that
// Object.defineProperty(), Reflect.defineProperty(), Object.defineProperties() and Object.create()
// receive. A property key (a string or a symbol) is a text here: undesc_string_key or a symbol's.

const undesc_primitive_types = [estree.NodeType.binary_expression, .template_literal,
	.unary_expression, .update_expression]

// UndescArgument is what getDescriptorArgument gives: a descriptor, or a map of descriptors.
struct UndescArgument {
	node   int
	is_map bool
}

// undesc_string_key is the key of a string.
fn undesc_string_key(name string) string {
	return 's:${name}'
}

// undesc_is_primitive ports isPrimitive: neither an object nor a function.
fn undesc_is_primitive(value JsAny) bool {
	return value.kind in [.undefined_, .null_, .boolean_, .number_, .string_, .bigint_, .symbol_]
}

// undesc_value_key is the property key of a primitive: the symbol itself, or String(value).
fn undesc_value_key(value JsAny) ?string {
	if value.kind == .symbol_ {
		text := js_any_string_value(value)?
		return if js_symbol_is_registered(value) { 'registered:${text}' } else { 'symbol:${text}' }
	}
	return undesc_string_key(js_any_string_value(value)?)
}

// undesc_property_key ports getPropertyKey, none for undefined.
fn (mut c Checker) undesc_property_key(root C.vt_node, t &estree.EsTree, node int) ?string {
	is_member := t.typ(node) == .member_expression
	if !unclasses_flag(t, node, .computed) {
		name := if is_member {
			c.un_static_property_name(t, node)?
		} else {
			c.un_property_name(t, node)?
		}
		return undesc_string_key(name)
	}
	key := unclasses_child(t, node, if is_member { estree.Key.property } else { estree.Key.key })
	static_value := c.unb_static_value_for_control_flow(root, t, key)?
	if !undesc_is_primitive(static_value.value) {
		return none
	}
	return undesc_value_key(static_value.value)
}

// undesc_argument ports getDescriptorArgument.
fn (mut c Checker) undesc_argument(root C.vt_node, t &estree.EsTree, node int) ?UndescArgument {
	if !un_is_method_call(t, node,
		objects:         ['Object', 'Reflect']
		optional_call:   false
		optional_member: false
	) {
		return none
	}
	callee := unclasses_child(t, node, .callee)
	method := c.undesc_property_key(root, t, callee)?
	object := unclasses_text(t, unclasses_child(t, callee, .object), .name)
	is_map := object == 'Object'
		&& method in [undesc_string_key('defineProperties'), undesc_string_key('create')]
	if method != undesc_string_key('defineProperty') && !is_map {
		return none
	}
	index := if is_map { 1 } else { 2 }
	arguments := unclasses_list(t, node, .arguments)
	if arguments.len <= index || arguments[..index + 1].any(t.typ(it) == .spread_element) {
		return none
	}
	return UndescArgument{
		node:   arguments[index]
		is_map: is_map
	}
}

// undesc_object_variable ports getObjectVariable: the `const` variable of an object literal an
// identifier refers to, -1 for none.
fn (mut c Checker) undesc_object_variable(root C.vt_node, t &estree.EsTree, node int) int {
	v := c.unb_find_variable(root, t, node)
	definition := c.unb_single_definition(root, v) or { return -1 }
	init := c.unb_definition_initializer_of(t, definition, 'const') or { return -1 }
	declarator := c.es_index_of(t, definition.node) or { return -1 }
	declaration := t.nodes[declarator].parent
	if un_is_type(t, t.nodes[declaration].parent, .export_named_declaration)
		|| !un_is_type(t, un_unwrap_ts_expression(t, init), .object_expression) {
		return -1
	}
	return v
}

// undesc_is_safe_map_object ports isSafeMapObject.
fn (mut c Checker) undesc_is_safe_map_object(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_outermost_ts_expression(t, from)
	parent := t.nodes[node].parent
	if argument := c.undesc_argument(root, t, parent) {
		if argument.is_map && argument.node == node {
			return true
		}
	}
	if !un_is_type(t, parent, .variable_declarator) || unclasses_child(t, parent, .init) != node {
		return false
	}
	v := c.undesc_object_variable(root, t, unclasses_child(t, parent, .id))
	return v >= 0 && c.undesc_is_safe_object_variable(root, t, v, true)
}

// undesc_is_safe_object_use ports isSafeObjectUse.
fn (mut c Checker) undesc_is_safe_object_use(root C.vt_node, t &estree.EsTree, from int, is_map bool) bool {
	node := un_outermost_ts_expression(t, from)
	parent := t.nodes[node].parent
	if argument := c.undesc_argument(root, t, parent) {
		if argument.is_map == is_map && argument.node == node {
			return true
		}
	}
	return !is_map && un_is_type(t, parent, .property)
		&& unclasses_text(t, parent, .kind) == 'init' && unclasses_child(t, parent, .value) == node
		&& un_is_type(t, t.nodes[parent].parent, .object_expression)
		&& c.undesc_is_safe_map_object(root, t, t.nodes[parent].parent)
}

// undesc_is_safe_object_variable ports isSafeObjectVariable: nothing but the calls about descriptors
// reads the object.
fn (mut c Checker) undesc_is_safe_object_variable(root C.vt_node, t &estree.EsTree, v int, is_map bool) bool {
	tree := c.scope_tree(root)
	mut is_read := false
	for index in tree.variables[v].references {
		reference := tree.references[index]
		if reference.read {
			is_read = true
		}
		if reference.init {
			continue
		}
		if !reference.is_read_only() {
			return false
		}
		identifier := c.un_reference_node(t, reference.identifier) or { return false }
		if !c.undesc_is_safe_object_use(root, t, identifier, is_map) {
			return false
		}
	}
	return is_read
}

// undesc_object_expression ports getObjectExpression: the object literal a descriptor (or a map) is,
// -1 when it is not known.
fn (mut c Checker) undesc_object_expression(root C.vt_node, t &estree.EsTree, from int, is_map bool) int {
	node := un_unwrap_ts_expression(t, from)
	if un_is_type(t, node, .object_expression) {
		return node
	}
	v := c.undesc_object_variable(root, t, node)
	definition := c.unb_single_definition(root, v) or { return -1 }
	declarator := c.es_index_of(t, definition.node) or { return -1 }
	if t.nodes[declarator].end > t.nodes[node].start
		|| !c.undesc_is_safe_object_variable(root, t, v, is_map) {
		return -1
	}
	return un_unwrap_ts_expression(t, unclasses_child(t, declarator, .init))
}

// undesc_effective_properties ports getEffectiveProperties: the last property of each key, in the
// order of the first ones; none when a key is not known.
fn (mut c Checker) undesc_effective_properties(root C.vt_node, t &estree.EsTree, node int, is_map bool) ?map[string]int {
	mut properties := map[string]int{}
	for property in unclasses_list(t, node, .properties) {
		if t.typ(property) != .property {
			return none
		}
		key := c.undesc_property_key(root, t, property)?
		// This syntax sets the prototype instead of defining a property.
		if c.unc_is_prototype_setter_property(t, property) {
			value := un_unwrap_ts_expression(t, unclasses_child(t, property, .value))
			if !is_map && !c.unb_is_null_literal(t, value) {
				return none
			}
			continue
		}
		properties[key] = property
	}
	return properties
}

// undesc_is_non_object ports isNonObjectDescriptor.
fn (mut c Checker) undesc_is_non_object(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if unclasses_type_in(t, node, undesc_primitive_types)
		|| (un_is_type(t, node, .literal) && !un_is_regex_literal(t, node)) {
		return true
	}
	static_value := c.unb_static_value_for_control_flow(root, t, node) or { return false }
	return undesc_is_primitive(static_value.value)
}

// undesc_is_non_callable_accessor ports isNonCallableAccessor.
fn (mut c Checker) undesc_is_non_callable_accessor(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if un_is_type(t, node, .unary_expression) && unclasses_text(t, node, .operator) == 'void' {
		return false
	}
	if unclasses_type_in(t, node, [.literal, .array_expression, .object_expression])
		|| unclasses_type_in(t, node, undesc_primitive_types) {
		return true
	}
	static_value := c.unb_static_value_for_control_flow(root, t, node) or { return false }
	return static_value.value.kind !in [.undefined_, .function_]
}

// undesc_has_accessor tells whether the descriptor has a `get` or a `set`.
fn undesc_has_accessor(properties map[string]int) bool {
	return undesc_string_key('get') in properties || undesc_string_key('set') in properties
}

// undesc_has_incompatible_fields ports hasIncompatibleDescriptorFields.
fn undesc_has_incompatible_fields(properties map[string]int) bool {
	return undesc_has_accessor(properties)
		&& (undesc_string_key('value') in properties || undesc_string_key('writable') in properties)
}
