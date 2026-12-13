module rules

import estree

// Port of lib/util/usedPropTypes.js of eslint-plugin-react 7.37.5: the props the components use.

const rea_life_cycle_methods = ['componentWillReceiveProps', 'shouldComponentUpdate',
	'componentWillUpdate', 'componentDidUpdate']
const rea_async_safe_life_cycle_methods = ['getDerivedStateFromProps', 'getSnapshotBeforeUpdate',
	'UNSAFE_componentWillReceiveProps', 'UNSAFE_componentWillUpdate']

const rea_computed_prop = '__COMPUTED_PROP__'

// ReaPropVariables is createPropVariables: the variables that hold props, with the path to them
// (`props.a.b` is `['a', 'b']`). The map of a scope is copied on its first write; upstream keeps the
// flag of the outer scope when it enters another one, so the writes there may go to the outer map.
struct ReaPropVariables {
mut:
	maps    []map[string][]string
	stack   []ReaPropScope
	current int
	written bool
}

struct ReaPropScope {
	variables int
	written   bool
}

fn new_rea_prop_variables() ReaPropVariables {
	return ReaPropVariables{
		maps:  [map[string][]string{}]
		stack: [ReaPropScope{}]
	}
}

fn (mut v ReaPropVariables) push_scope() {
	v.stack << ReaPropScope{
		variables: v.current
	}
}

fn (mut v ReaPropVariables) pop_scope() {
	v.stack.pop()
	v.current = v.stack.last().variables
	v.written = v.stack.last().written
}

fn (mut v ReaPropVariables) set(name string, all_names []string) {
	if name == '' {
		return
	}
	if !v.written {
		v.maps << v.maps[v.current].clone()
		v.current = v.maps.len - 1
		v.stack[v.stack.len - 1] = ReaPropScope{
			variables: v.current
			written:   true
		}
	}
	v.maps[v.current][name] = all_names
}

fn (v &ReaPropVariables) get(name string) ?[]string {
	if name == '' {
		return none
	}
	return v.maps[v.current][name] or { return none }
}

fn rea_is_common_props_name(name string) bool {
	return name in ['props', 'nextProps', 'prevProps']
}

fn rea_is_life_cycle_name(name string, async_safe bool) bool {
	return name in rea_life_cycle_methods
		|| (async_safe && name in rea_async_safe_life_cycle_methods)
}

// in_life_cycle_method is inLifeCycleMethod.
fn (d &ReaDetect) in_life_cycle_method(node int) bool {
	mut scope := d.f.scope_of(node)
	for scope >= 0 {
		block := d.f.blocks[scope]
		if block >= 0 {
			key := rh_child(d.t, d.t.nodes[block].parent, .key)
			if rea_is_life_cycle_name(rh_name(d.t, key), d.async_safe) {
				return true
			}
		}
		scope = d.f.upper(scope)
	}
	return false
}

// is_life_cycle_method is isNodeALifeCycleMethod.
fn (d &ReaDetect) is_life_cycle_method(node int) bool {
	key := rh_child(d.t, node, .key)
	return key >= 0 && (d.t.string_of(node, .kind) or { '' } == 'constructor'
		|| rea_is_life_cycle_name(rh_name(d.t, key), d.async_safe))
}

// is_in_life_cycle_method is isInLifeCycleMethod.
fn (d &ReaDetect) is_in_life_cycle_method(node int) bool {
	mut at := node
	for at >= 0 {
		if rea_typ(d.t, at) in [.method_definition, .property] && d.is_life_cycle_method(at) {
			return true
		}
		at = d.t.nodes[at].parent
	}
	return false
}

// rea_is_set_state_updater is isSetStateUpdater: the first argument of a `setState`.
fn rea_is_set_state_updater(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if !rh_is(t, parent, .call_expression) {
		return false
	}
	callee := rea_unwrap_as(t, rh_child(t, parent, .callee))
	arguments := t.list(parent, .arguments) or { []int{} }
	return rh_name(t, rh_child(t, callee, .property)) == 'setState' && arguments.len > 0
		&& arguments[0] == node
}

// is_updater_props is isPropArgumentInSetStateUpdater: the name is the second parameter of the
// function given to the closest `setState`.
fn (d &ReaDetect) is_updater_props(node int, name string) bool {
	t := d.t
	if name == '' {
		return false
	}
	mut scope := d.f.scope_of(node)
	for scope >= 0 {
		block := d.f.blocks[scope]
		parent := if block >= 0 { t.nodes[block].parent } else { -1 }
		if rh_is(t, parent, .call_expression) {
			callee := rea_unwrap_as(t, rh_child(t, parent, .callee))
			arguments := t.list(parent, .arguments) or { []int{} }
			if rh_name(t, rh_child(t, callee, .property)) == 'setState' && arguments.len > 0
				&& t.nodes[arguments[0]].start == t.nodes[block].start {
				params := t.list(arguments[0], .params) or { []int{} }
				if params.len > 1 {
					return rh_name(t, params[1]) == name
				}
			}
		}
		scope = d.f.upper(scope)
	}
	return false
}

// in_class_component is isInClassComponent.
fn (f &ReaFile) in_class_component(node int) bool {
	return f.parent_es6_component(node) >= 0 || f.parent_es5_component(node) >= 0
}

// rea_is_this_props is isThisDotProps.
fn rea_is_this_props(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .member_expression)
		&& rh_is(t, rea_unwrap_as(t, rh_child(t, node, .object)), .this_expression)
		&& rh_name(t, rh_child(t, node, .property)) == 'props'
}

// is_props_member is isPropTypesUsageByMemberExpression: `this.props.*`, `props.*`, `prevProps.*` or
// `nextProps.*`.
fn (d &ReaDetect) is_props_member(node int) bool {
	object := rea_unwrap_as(d.t, rh_child(d.t, node, .object))
	name := rh_name(d.t, object)
	if !rea_is_this_props(d.t, object) && name == '' {
		return false
	}
	if d.f.in_class_component(node) {
		return rea_is_this_props(d.t, object) || (rea_is_common_props_name(name)
			&& (d.in_life_cycle_method(node) || d.f.in_constructor(node)))
			|| d.is_updater_props(node, name)
	}
	parent := d.t.nodes[node].parent
	return name == 'props' && !(rh_is(d.t, parent, .assignment_expression)
		&& rh_child(d.t, parent, .left) == node)
}

// member_name is getPropertyName, '' for undefined.
fn (d &ReaDetect) member_name(node int) string {
	t := d.t
	property := rh_child(t, node, .property)
	if property < 0 || rea_typ(t, property) == .member_expression {
		return ''
	}
	computed := t.flag(node, .computed) or { false }
	if rea_typ(t, property) == .identifier && !computed {
		return rh_name(t, property)
	}
	if rea_typ(t, property) == .literal {
		value := t.get(property, .value)
		// Accept computed properties that are literal strings
		if value is string {
			return value
		}
		// Accept number as well but only accept props[123]
		if value is f64 && d.is_props_member(node) {
			return t.string_of(property, .raw) or { '' }
		}
	}
	return if computed { rea_computed_prop } else { '' }
}

// rea_object_members are the names `name in Object.prototype` finds.
const rea_object_members = ['constructor', '__defineGetter__', '__defineSetter__', 'hasOwnProperty',
	'__lookupGetter__', '__lookupSetter__', 'isPrototypeOf', 'propertyIsEnumerable', 'toString',
	'valueOf', '__proto__', 'toLocaleString']

// mark_used is markPropTypesAsUsed.
fn (mut d ReaDetect) mark_used(node int, parent_names []string) {
	t := d.t
	mut direct := false
	mut destructuring := false
	mut name := ''
	mut all_names := []string{}
	mut properties := []int{}
	parent := t.nodes[node].parent
	d.marking++
	defer {
		d.marking--
	}
	match rea_typ(t, node) {
		.member_expression {
			name = d.member_name(node)
			if name != '' {
				all_names = parent_names.clone()
				all_names << name
				// Match props.foo.bar, don't match bar[props.foo]
				if rh_is(t, parent, .member_expression) && rh_child(t, parent, .object) == node {
					d.mark_used(parent, all_names)
				}
				if rh_is(t, parent, .variable_declarator) {
					id := rh_child(t, parent, .id)
					if rea_typ(t, id) == .object_pattern {
						// Handle the destructuring part of `const {foo} = props.a.b`
						d.mark_used(id, all_names)
					} else if rea_typ(t, id) == .identifier {
						// const a = props.a
						d.variables.set(rh_name(t, id), all_names)
					}
				}
				// Do not mark computed props as used.
				direct = name != rea_computed_prop
			}
		}
		.arrow_function_expression, .function_declaration, .function_expression {
			params := t.list(node, .params) or { []int{} }
			if params.len > 0 {
				destructuring = true
				mut param := params[0]
				if rea_is_set_state_updater(t, node) {
					param = if params.len > 1 { params[1] } else { -1 }
				}
				if rh_is(t, param, .assignment_pattern) {
					param = rh_child(t, param, .left)
				}
				if param >= 0 {
					properties = t.list(param, .properties) or { []int{} }
				}
			}
		}
		.object_pattern {
			destructuring = true
			properties = t.list(node, .properties) or { []int{} }
		}
		.ts_empty_body_function_expression {}
		else {
			// `${node.type} ASTNodes are not handled by markPropTypesAsUsed`
			d.failed = true
			return
		}
	}

	component := d.get(d.parent_component(node))
	mut used := &ReaUsedList{}
	mut ignore := false
	mut target := node
	if found := component {
		if found.used != unsafe { nil } {
			used = found.used
		}
		ignore = found.ignore_unused
		target = found.node
	}
	if direct {
		// Ignore Object methods
		if name !in rea_object_members {
			used.items << ReaUsedProp{
				name:      name
				all_names: all_names
				node:      rh_child(t, node, .property)
			}
		}
	} else if destructuring {
		for property in properties {
			// hasSpreadOperator: what starts with `...`
			if t.src[t.nodes[property].start..].starts_with('...')
				|| t.flag(property, .computed) or { false } {
				ignore = true
				break
			}
			if rea_key_is_falsy(t, property) || rea_typ(t, property) != .property {
				break
			}
			prop_name := rea_key_value(t, property) or { break }
			mut path := parent_names.clone()
			path << prop_name
			used.items << ReaUsedProp{
				name:      prop_name
				all_names: path
				node:      property
			}
			value := rh_child(t, property, .value)
			if rh_is(t, value, .object_pattern) {
				d.mark_used(value, path)
			} else if rh_is(t, value, .identifier) {
				d.variables.set(rh_name(t, value), path)
			}
		}
	}
	d.set_used(target, used, ignore)
}

// set_used is components.set(node, { usedPropTypes, ignoreUnusedPropTypesValidation }).
fn (mut d ReaDetect) set_used(node int, used &ReaUsedList, ignore bool) {
	mut component := d.closest(node) or { return }
	component.ignore_unused = ignore
	if voidptr(component.used) == voidptr(used) {
		// The same list: upstream makes a copy, which only a caller that still adds to the old one
		// can tell.
		if d.marking > 1 {
			component.used = &ReaUsedList{
				items: used.items.clone()
			}
		}
		return
	}
	component.used = rea_merge_used(component.used, used.items)
}

// used_function is handleFunctionLikeExpressions.
fn (mut d ReaDetect) used_function(node int) {
	t := d.t
	d.variables.push_scope()
	params := t.list(node, .params) or { []int{} }
	updater := rea_is_set_state_updater(t, node)
	if params.len >= 2 && updater {
		d.mark_used(node, [])
	}
	mut param := -1
	if updater {
		param = if params.len > 1 { params[1] } else { -1 }
	} else if params.len > 0 {
		param = params[0]
	}
	if rh_is(t, param, .assignment_pattern) {
		param = rh_child(t, param, .left)
	}
	if rh_is(t, param, .object_pattern)
		&& (d.get(node) != none || d.get(t.nodes[node].parent) != none) {
		d.mark_used(node, [])
	}
}

// used_declarator is VariableDeclarator.
fn (mut d ReaDetect) used_declarator(node int) {
	t := d.t
	init := rea_unwrap_as(t, rh_child(t, node, .init))
	id := rh_child(t, node, .id)
	is_this_props := rea_is_this_props(t, init)
	// let props = this.props
	if is_this_props && rea_typ(t, id) == .identifier && d.f.in_class_component(node) {
		d.variables.set(rh_name(t, id), [])
	}
	// Only handles destructuring
	if rea_typ(t, id) != .object_pattern || init < 0 {
		return
	}
	// let {props: {firstname}} = this
	if rea_typ(t, init) == .this_expression {
		for property in t.list(id, .properties) or { []int{} } {
			key := rh_child(t, property, .key)
			if key < 0 || (rh_name(t, key) != 'props'
				&& rea_string_value(t, key) or { '' } != 'props') {
				continue
			}
			value := rh_child(t, property, .value)
			if rh_is(t, value, .object_pattern) {
				d.mark_used(value, [])
				return
			}
			// let {props} = this
			if rh_name(t, value) == 'props' {
				d.variables.set('props', [])
				return
			}
			break
		}
	}
	name := rh_name(t, init)
	// let {firstname} = props
	if rea_is_common_props_name(name) && (d.parent_stateless_component(node) >= 0
		|| d.is_in_life_cycle_method(node)) {
		d.mark_used(id, [])
		return
	}
	// let {firstname} = this.props
	if is_this_props && d.f.in_class_component(node) {
		d.mark_used(id, [])
		return
	}
	// let {firstname} = thing, where thing is defined by const thing = this.props.**.*
	if names := d.variables.get(name) {
		d.mark_used(id, names)
	}
}

// used_jsx_spread is JSXSpreadAttribute.
fn (mut d ReaDetect) used_jsx_spread(node int) {
	target := if component := d.get(d.parent_component(node)) { component.node } else { node }
	mut component := d.closest(target) or { return }
	component.touch()
	component.ignore_unused = !rh_is(d.t, rh_child(d.t, node, .argument), .object_expression)
}

// used_member is `MemberExpression, OptionalMemberExpression`.
fn (mut d ReaDetect) used_member(node int) {
	if d.is_props_member(node) {
		d.mark_used(node, [])
		return
	}
	name := rh_name(d.t, rea_unwrap_as(d.t, rh_child(d.t, node, .object)))
	if names := d.variables.get(name) {
		d.mark_used(node, names)
	}
}

// used_object_pattern is ObjectPattern: the props of a life cycle method.
fn (mut d ReaDetect) used_object_pattern(node int) {
	parent := d.t.nodes[node].parent
	if d.is_life_cycle_method(d.t.nodes[parent].parent)
		&& (d.t.list(node, .properties) or { []int{} }).len > 0 {
		d.mark_used(parent, [])
	}
}

// used_program_exit marks what the custom validators of the propTypes use.
fn (mut d ReaDetect) used_program_exit() {
	for component in d.list() {
		if component.ignore_props || component.declared == unsafe { nil } {
			continue
		}
		for name in component.declared.names() {
			prop := component.declared.items[name] or { continue }
			if prop.node >= 0 {
				value := rh_child(d.t, prop.node, .value)
				if rea_is_function_expression(d.t, value) {
					d.mark_used(value, [])
				}
			}
		}
	}
}
