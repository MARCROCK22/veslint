module rules

import estree

// Helpers of eslint-plugin-unicorn 81.0.2 that only its rules about classes, property descriptors and
// errors use (rules/shared/class-this.js and rules/shared/property-descriptor.js), on the ESTree.

// unclasses_type_in: the node exists and its type is one of the list.
fn unclasses_type_in(t &estree.EsTree, node int, types []estree.NodeType) bool {
	return node >= 0 && t.typ(node) in types
}

// unclasses_flag is a boolean property, false when it is absent.
fn unclasses_flag(t &estree.EsTree, node int, key estree.Key) bool {
	return t.flag(node, key) or { false }
}

// unclasses_text is a string property, '' when it is absent.
fn unclasses_text(t &estree.EsTree, node int, key estree.Key) string {
	return t.string_of(node, key) or { '' }
}

// unclasses_child is a node property, -1 when it is absent or null.
fn unclasses_child(t &estree.EsTree, node int, key estree.Key) int {
	return t.node(node, key) or { -1 }
}

// unclasses_list is a list property, empty when it is absent.
fn unclasses_list(t &estree.EsTree, node int, key estree.Key) []int {
	return t.list(node, key) or { []int{} }
}

// unclasses_has_decorators is `node.decorators?.length > 0`.
fn unclasses_has_decorators(t &estree.EsTree, node int) bool {
	return unclasses_list(t, node, .decorators).len > 0
}

// unclasses_is_inside: the node is `ancestor` or is inside it.
fn unclasses_is_inside(t &estree.EsTree, node int, ancestor int) bool {
	mut current := node
	for current >= 0 {
		if current == ancestor {
			return true
		}
		current = t.nodes[current].parent
	}
	return false
}

// ---- shared/class-this.js

// unclasses_static_name ports getStaticName: the static name of the key of a class member or of the
// property of a member expression (`foo`, `'foo'`, `['foo']`, [`foo`]).
fn unclasses_static_name(t &estree.EsTree, key int, computed bool) ?string {
	if !computed && un_is_type(t, key, .identifier) {
		return t.string_of(key, .name)
	}
	if computed || un_is_type(t, key, .literal) {
		return un_static_string_value(t, key)
	}
	return none
}

// unclasses_key_name is getStaticName(member.key, member.computed).
fn unclasses_key_name(t &estree.EsTree, member int) ?string {
	return unclasses_static_name(t, unclasses_child(t, member, .key), unclasses_flag(t, member,
		.computed))
}

// unclasses_property_name is getStaticName(member.property, member.computed).
fn unclasses_property_name(t &estree.EsTree, member int) ?string {
	return unclasses_static_name(t, unclasses_child(t, member, .property), unclasses_flag(t, member,
		.computed))
}

// unclasses_is_this ports isThisExpression: `this`, through optional chains and TypeScript wrappers.
fn unclasses_is_this(t &estree.EsTree, node int) bool {
	return un_is_type(t, unb_unwrap_chain_and_ts(t, node), .this_expression)
}

// unclasses_this_owner ports getThisOwnerClassBody: the body of the class whose instance `this` refers
// to, -1 when a nested function binds it again or there is no class.
fn unclasses_this_owner(t &estree.EsTree, node int) int {
	mut current := t.nodes[node].parent
	for current >= 0 {
		if t.typ(current) == .class_body {
			return current
		}
		// A function that is not an arrow binds `this` again, but the body of a class method.
		if unc_is_non_arrow_function(t, current) && !unc_is_class_method_function(t, current) {
			return -1
		}
		current = t.nodes[current].parent
	}
	return -1
}

// unclasses_element ports getContainingClassElement: the element of the closest class that contains the
// node, -1 when the node is in no class body.
fn unclasses_element(t &estree.EsTree, node int) int {
	mut current := node
	for current >= 0 {
		parent := t.nodes[current].parent
		if un_is_type(t, parent, .class_body) {
			return current
		}
		current = parent
	}
	return -1
}

// unclasses_is_in_static_context ports isInStaticContext: the node is inside a static element or a
// static block of the closest class.
fn unclasses_is_in_static_context(t &estree.EsTree, node int) bool {
	element := unclasses_element(t, node)
	return un_is_type(t, element, .static_block)
		|| (element >= 0 && unclasses_flag(t, element, .static_))
}

// unclasses_is_in_element_definition ports isInClassElementDefinition: the node is inside the key or a
// decorator of its class element, which are evaluated outside the instance.
fn unclasses_is_in_element_definition(t &estree.EsTree, node int) bool {
	element := unclasses_element(t, node)
	if element < 0 {
		return false
	}
	key := unclasses_child(t, element, .key)
	return (key >= 0 && unclasses_is_inside(t, node, key))
		|| unclasses_list(t, element, .decorators).any(unclasses_is_inside(t, node, it))
}

// unclasses_static_property_name ports getStaticPropertyName(node, context) of
// utils/member-expression.js: the name of a member expression, a property or a member of a class,
// resolved without a scope; none for an unknown or private name, or a computed key with side effects.
fn (mut c Checker) unclasses_static_property_name(t &estree.EsTree, node int) ?string {
	is_member := t.typ(node) == .member_expression
	key := t.node(node, if is_member { estree.Key.property } else { estree.Key.key })?
	computed := t.flag(node, .computed) or { false }
	if computed && unb_has_possible_side_effect(t, key) {
		return none
	}
	if !is_member {
		return c.un_property_name(t, node)
	}
	if computed {
		return c.un_string_if_constant(t, key)
	}
	return if t.typ(key) == .private_identifier { none } else { t.string_of(key, .name) }
}

// unclasses_sibling is unb_sibling in any file: the statements of a <script> of a .svelte file are next
// to those of the same <script> only, where the tree of the lint code has the ones of both together.
fn (c &Checker) unclasses_sibling(t &estree.EsTree, node int, offset int) int {
	if t.nodes[node].parent != t.root || !c.is_svelte() {
		return unb_sibling(t, node, offset)
	}
	siblings := c.ix_siblings(t, node)
	index := siblings.index(node)
	next := index + offset
	return if index >= 0 && next >= 0 && next < siblings.len { siblings[next] } else { -1 }
}
