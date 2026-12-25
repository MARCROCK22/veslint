module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-observer-apis` rule of eslint-plugin-unicorn 81.0.2 (it has no options
// and no fix).

const unevpoa_messages = {
	'resize': 'Prefer ResizeObserver over a resize listener with layout reads.'
	'scroll': 'Prefer IntersectionObserver over a scroll listener with layout reads.'
}

const unevpoa_global_objects = ['globalThis', 'self', 'window']

const unevpoa_layout_methods = ['getBoundingClientRect', 'getClientRects']

const unevpoa_element_properties = ['clientHeight', 'clientLeft', 'clientTop', 'clientWidth',
	'offsetHeight', 'offsetLeft', 'offsetParent', 'offsetTop', 'offsetWidth', 'scrollHeight',
	'scrollWidth']

const unevpoa_viewport_properties = ['innerHeight', 'innerWidth']

const unevpoa_visual_viewport_properties = ['height', 'width']

const unevpoa_dom_types = ['Document', 'Element', 'HTMLElement', 'Node', 'SVGElement', 'VisualViewport',
	'Window']

// UnevpoaContext is what the checks need from the rule: the file and its counters.
struct UnevpoaContext {
	root     C.vt_node
	abs_path string
mut:
	stats &Stats
}

fn (mut c Checker) lint_unicorn_prefer_observer_apis(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := &UnevpoaContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !c.unevpoa_is_add_event_listener(t, node, mut ctx) {
			continue
		}
		call_arguments := t.list(node, .arguments) or { continue }
		event_name := c.unevpoa_event_name(t, call_arguments[0], mut ctx)
		if event_name !in unevpoa_messages {
			continue
		}
		unwrapped := un_unwrap_ts_expression(t, call_arguments[1])
		listener := if unb_is_function(t, unwrapped) {
			unwrapped
		} else {
			c.unc_function_from_identifier(root, t, unwrapped)
		}
		if listener < 0 {
			continue
		}
		body := t.node(listener, .body) or { continue }
		if !c.unevpoa_contains_layout_read(t, body, body, mut ctx) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, call_arguments[0])
			message_id: event_name
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevpoa_is_dom_name ports isDomTypeName.
fn unevpoa_is_dom_name(name string) bool {
	return name in unevpoa_dom_types || (name.len >= 'HTMLElement'.len
		&& name.starts_with('HTML') && name.ends_with('Element')
		&& name.bytes().all(it.is_alnum() || it == `_`)) || (name.len >= 'SVGElement'.len
		&& name.starts_with('SVG') && name.ends_with('Element')
		&& name.bytes().all(it.is_alnum() || it == `_`))
}

// unevpoa_is_non_dom_type ports isKnownNonDomType.
fn (mut c Checker) unevpoa_is_non_dom_type(typ TypeResponse, depth int) !bool {
	if depth > 50 || unc_is_unknown_type(typ) {
		return false
	}
	if typ.intrinsic_name != '' || typ.flags & unb_intrinsic_flags != 0 {
		return true
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		for part in c.members_of(typ)! {
			if !c.unevpoa_is_non_dom_type(part, depth + 1)! {
				return false
			}
		}
		return true
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unevpoa_is_non_dom_type(constraint, depth + 1)
	}
	symbol := c.unb_type_symbol(typ)!
	if symbol.is_null() {
		return false
	}
	for base in c.unb_ts_base_types(typ)! {
		if !c.unevpoa_is_non_dom_type(base, depth + 1)! {
			return false
		}
	}
	return !unevpoa_is_dom_name(symbol.name) || !c.unc_is_default_library_symbol(symbol)!
}

// unevpoa_is_library_type ports isKnownDefaultLibraryType, for one name.
fn (mut c Checker) unevpoa_is_library_type(typ TypeResponse, name string, depth int) !bool {
	if depth > 50 || unc_is_unknown_type(typ) || unc_is_nullish_type(typ) {
		return false
	}
	if typ.flags & type_flag_union != 0 {
		mut found := false
		for part in c.members_of(typ)! {
			if unc_is_nullish_type(part) {
				continue
			}
			if !c.unevpoa_is_library_type(part, name, depth + 1)! {
				return false
			}
			found = true
		}
		return found
	}
	if typ.flags & type_flag_intersection != 0 {
		for part in c.members_of(typ)! {
			if c.unevpoa_is_library_type(part, name, depth + 1)! {
				return true
			}
		}
		return false
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unevpoa_is_library_type(constraint, name, depth + 1)
	}
	symbol := c.unb_type_symbol(typ)!
	if !symbol.is_null() && symbol.name == name && c.unc_is_default_library_symbol(symbol)! {
		return true
	}
	for base in c.unb_ts_base_types(typ)! {
		if c.unevpoa_is_library_type(base, name, depth + 1)! {
			return true
		}
	}
	return false
}

// unevpoa_is_library_node and unevpoa_is_non_dom_node port isKnownDefaultLibraryNode and
// isKnownNonDomNode.
fn (mut c Checker) unevpoa_is_library_node(t &estree.EsTree, node int, name string, mut ctx UnevpoaContext) bool {
	typ := c.unb_type_of(t, node, ctx.abs_path, mut ctx.stats) or { return false }
	return c.unevpoa_is_library_type(typ, name, 0) or { false }
}

fn (mut c Checker) unevpoa_is_non_dom_node(t &estree.EsTree, node int, mut ctx UnevpoaContext) bool {
	typ := c.unb_type_of(t, node, ctx.abs_path, mut ctx.stats) or { return false }
	return c.unevpoa_is_non_dom_type(typ, 0) or { false }
}

// unevpoa_event_name ports getEventName: '' when it is not known.
fn (mut c Checker) unevpoa_event_name(t &estree.EsTree, node int, mut ctx UnevpoaContext) string {
	expression := un_unwrap_ts_expression(t, node)
	if name := un_static_string_value(t, expression) {
		return name
	}
	typ := c.unb_type_of(t, expression, ctx.abs_path, mut ctx.stats) or { return '' }
	value := typ.value
	return if typ.flags & type_flag_string_literal != 0 && value is string { value } else { '' }
}

// unevpoa_has_property ports hasObjectPatternProperty.
fn (mut c Checker) unevpoa_has_property(t &estree.EsTree, pattern int, names []string) bool {
	for property in t.list(pattern, .properties) or { []int{} } {
		name := c.unevents_static_property_name(t, property) or { continue }
		if name in names {
			return true
		}
	}
	return false
}

// unevpoa_is_global_object ports isGlobalObject.
fn (mut c Checker) unevpoa_is_global_object(t &estree.EsTree, node int, ctx &UnevpoaContext) bool {
	return t.typ(node) == .identifier
		&& (t.string_of(node, .name) or { '' }) in unevpoa_global_objects
		&& c.unb_is_global_identifier(ctx.root, t, node)
}

// unevpoa_is_global ports isGlobalDocument and isGlobalVisualViewport: the global `name`, or the
// property of a global object.
fn (mut c Checker) unevpoa_is_global(t &estree.EsTree, from int, name string, ctx &UnevpoaContext) bool {
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .identifier {
		return (t.string_of(node, .name) or { '' }) == name
			&& c.unb_is_global_identifier(ctx.root, t, node)
	}
	return t.typ(node) == .member_expression
		&& (c.unevents_static_property_name(t, node) or { '' }) == name
		&& c.unevpoa_is_global_object(t, un_unwrap_ts_expression(t, t.node(node, .object) or {
			return false
		}), ctx)
}

// unevpoa_is_write_only ports isWriteOnlyLeftHandSide.
fn unevpoa_is_write_only(t &estree.EsTree, from int) bool {
	node := un_outermost_chain_and_ts_expression(t, from)
	parent := t.nodes[node].parent
	return un_is_left_hand_side(t, node) && t.typ(parent) != .update_expression
		&& (!(t.typ(parent) == .assignment_expression
			&& t.node(parent, .left) or { -1 } == node)
			|| (t.string_of(parent, .operator) or { '' }) == '=')
}

// unevpoa_is_viewport_read ports the two viewport checks of isViewportPropertyRead and
// isLayoutDestructuringRead: `viewport` and `visual` tell which names are read of `source`.
fn (mut c Checker) unevpoa_is_viewport_read(t &estree.EsTree, source int, viewport bool, visual bool, mut ctx UnevpoaContext) bool {
	object := un_unwrap_ts_expression(t, source)
	return (viewport && (c.unevpoa_is_global_object(t, object, ctx)
		|| c.unevpoa_is_library_node(t, source, 'Window', mut ctx)))
		|| (visual && (c.unevpoa_is_global(t, object, 'visualViewport', ctx)
			|| c.unevpoa_is_library_node(t, source, 'VisualViewport', mut ctx)))
}

// unevpoa_is_non_element ports isNonElementLayoutObject.
fn (mut c Checker) unevpoa_is_non_element(t &estree.EsTree, from int, ctx &UnevpoaContext) bool {
	node := un_unwrap_ts_expression(t, from)
	return c.unevpoa_is_global_object(t, node, ctx) || c.unevpoa_is_global(t, node, 'document', ctx)
		|| c.unevpoa_is_global(t, node, 'visualViewport', ctx)
		|| t.typ(node) in [.object_expression, .array_expression, .literal]
		|| un_static_string_value(t, node) != none || c.unevpoa_is_const_object(t, node, ctx)
}

// unevpoa_is_const_object ports isConstNonDomObject.
fn (mut c Checker) unevpoa_is_const_object(t &estree.EsTree, node int, ctx &UnevpoaContext) bool {
	def := c.unb_single_definition(ctx.root, c.unb_find_variable(ctx.root, t, node)) or {
		return false
	}
	if def.kind != .variable || def.parent_kind != 'const' {
		return false
	}
	init := c.es_index_of(t, def.init or { return false }) or { return false }
	return t.typ(init) == .object_expression
}

// unevpoa_is_layout_read ports isLayoutMethodCall, isLayoutPropertyRead and
// isLayoutDestructuringNode.
fn (mut c Checker) unevpoa_is_layout_read(t &estree.EsTree, node int, mut ctx UnevpoaContext) bool {
	match t.typ(node) {
		.call_expression {
			callee := t.node(node, .callee) or { return false }
			if t.typ(callee) != .member_expression
				|| (c.unevents_static_property_name(t, callee) or { '' }) !in unevpoa_layout_methods {
				return false
			}
			object := t.node(callee, .object) or { return false }
			return !c.unevpoa_is_non_element(t, object, ctx)
				&& !c.unevpoa_is_non_dom_node(t, object, mut ctx)
		}
		.identifier {
			return (t.string_of(node, .name) or { '' }) in unevpoa_viewport_properties
				&& un_is_reference_identifier(t, node) && !unevpoa_is_write_only(t, node)
				&& c.unb_is_global_identifier(ctx.root, t, node)
		}
		.member_expression {
			name := c.unevents_static_property_name(t, node) or { return false }
			viewport := name in unevpoa_viewport_properties
			visual := name in unevpoa_visual_viewport_properties
			element := name in unevpoa_element_properties
			if !(viewport || visual || element) || unevpoa_is_write_only(t, node) {
				return false
			}
			object := t.node(node, .object) or { return false }
			return c.unevpoa_is_viewport_read(t, object, viewport, visual, mut ctx) || (element
				&& !c.unevpoa_is_non_element(t, object, ctx)
				&& !c.unevpoa_is_non_dom_node(t, object, mut ctx))
		}
		.variable_declarator {
			return c.unevpoa_is_layout_pattern(t, t.node(node, .id) or { return false }, t.node(node,
				.init) or { return false }, mut ctx)
		}
		.assignment_expression {
			return c.unevpoa_is_layout_pattern(t, t.node(node, .left) or { return false }, t.node(node,
				.right) or { return false }, mut ctx)
		}
		else {
			return false
		}
	}
}

// unevpoa_is_layout_pattern ports isLayoutDestructuringRead.
fn (mut c Checker) unevpoa_is_layout_pattern(t &estree.EsTree, pattern int, source int, mut ctx UnevpoaContext) bool {
	if t.typ(pattern) != .object_pattern {
		return false
	}
	viewport := c.unevpoa_has_property(t, pattern, unevpoa_viewport_properties)
	visual := c.unevpoa_has_property(t, pattern, unevpoa_visual_viewport_properties)
	return c.unevpoa_is_viewport_read(t, source, viewport, visual, mut ctx)
		|| (c.unevpoa_has_property(t, pattern, unevpoa_element_properties)
			&& !c.unevpoa_is_non_element(t, source, ctx)
			&& !c.unevpoa_is_non_dom_node(t, source, mut ctx))
}

// unevpoa_contains_layout_read ports containsLayoutRead: not in the functions inside.
fn (mut c Checker) unevpoa_contains_layout_read(t &estree.EsTree, node int, body int, mut ctx UnevpoaContext) bool {
	if node != body && unb_is_function(t, node) {
		return false
	}
	if c.unevpoa_is_layout_read(t, node, mut ctx) {
		return true
	}
	for child in t.children(node) {
		if c.unevpoa_contains_layout_read(t, child, body, mut ctx) {
			return true
		}
	}
	return false
}

// unevpoa_is_add_event_listener ports isAddEventListenerCall.
fn (mut c Checker) unevpoa_is_add_event_listener(t &estree.EsTree, node int, mut ctx UnevpoaContext) bool {
	if un_is_method_call(t, node,
		methods:           ['addEventListener']
		minimum_arguments: 2
		maximum_arguments: 3
		optional_call:     false
		optional_member:   false
	) {
		callee := t.node(node, .callee) or { return false }
		object := t.node(callee, .object) or { return false }
		return !c.unevpoa_is_non_dom_node(t, object, mut ctx)
	}
	return un_is_call(t, node,
		names:             ['addEventListener']
		minimum_arguments: 2
		maximum_arguments: 3
		optional:          false
	) && c.unb_is_global_identifier(ctx.root, t, t.node(node, .callee) or { -1 })
}
