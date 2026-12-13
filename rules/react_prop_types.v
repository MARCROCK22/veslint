module rules

import estree

// Port of lib/util/propTypes.js, defaultProps.js, props.js, propWrapper.js and annotations.js of
// eslint-plugin-react 7.37.5: the props the components declare (`propTypes`, or the types of
// TypeScript) and their defaults. What upstream does with Flow's nodes (ObjectTypeAnnotation,
// GenericTypeAnnotation, TypeAlias…) has no place in TypeScript and is not ported.

const rea_generic_types = ['ComponentProps', 'ComponentPropsWithRef', 'ComponentPropsWithoutRef',
	'forwardRef', 'ForwardRefRenderFunction', 'VFC', 'VoidFunctionComponent', 'PropsWithChildren',
	'SFC', 'StatelessComponent', 'FunctionComponent', 'FC']

// rea_max_resolving is the depth of identifiers at which a propType that contains itself is taken
// for JavaScript's stack overflow.
const rea_max_resolving = 400

// --- props.js ---

// rea_is_prop_types is isPropTypesDeclaration.
fn rea_is_prop_types(t &estree.EsTree, node int) bool {
	return rea_is_annotated_property(t, node, 'props') || rea_property_name(t, node) == 'propTypes'
}

// rea_is_annotated_property: a class property of that name with a type annotation.
fn rea_is_annotated_property(t &estree.EsTree, node int, name string) bool {
	return rh_is(t, node, .property_definition) && rh_child(t, node, .type_annotation) >= 0
		&& rh_name(t, rh_child(t, node, .key)) == name
}

// rea_is_context_types is isContextTypesDeclaration.
fn rea_is_context_types(t &estree.EsTree, node int) bool {
	return rea_is_annotated_property(t, node, 'context')
		|| rea_property_name(t, node) == 'contextTypes'
}

// rea_is_default_props is isDefaultPropsDeclaration.
fn rea_is_default_props(t &estree.EsTree, node int) bool {
	return rea_property_name(t, node) in ['defaultProps', 'getDefaultProps']
}

// rea_is_display_name is isDisplayNameDeclaration.
fn rea_is_display_name(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return match rea_typ(t, node) {
		.property_definition { rh_name(t, rh_child(t, node, .key)) == 'displayName' }
		.identifier { rh_name(t, node) == 'displayName' }
		.literal { rea_string_value(t, node) or { '' } == 'displayName' }
		else { false }
	}
}

// rea_is_required_type is isRequiredPropType.
fn rea_is_required_type(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .member_expression)
		&& rh_name(t, rh_child(t, node, .property)) == 'isRequired'
}

// rea_type_arguments is getTypeArguments, -1 for none.
fn rea_type_arguments(t &estree.EsTree, node int) int {
	arguments := rh_child(t, node, .type_arguments)
	return if arguments >= 0 { arguments } else { rh_child(t, node, .type_parameters) }
}

// --- propWrapper.js ---

// ReaPropWrapper is a function of the setting propWrapperFunctions.
struct ReaPropWrapper {
	name     string // of a wrapper that is a text
	object   string
	property string
	exact    bool
}

fn rea_is_prop_wrapper(wrappers []ReaPropWrapper, name string) bool {
	if name == '' {
		return false
	}
	parts := name.split('.')
	return wrappers.any((parts.len == 2 && it.object == parts[0] && it.object != ''
		&& it.property == parts[1]) || it.name == name || it.property == name)
}

// --- annotations.js ---

// is_annotated_props is isAnnotatedFunctionPropsDeclaration: the first parameter is `props` or a
// pattern, with a type.
fn (f &ReaFile) is_annotated_props(node int) bool {
	params := f.t.list(node, .params) or { return false }
	if params.len == 0 {
		return false
	}
	param := if rea_typ(f.t, params[0]) == .assignment_pattern {
		rh_child(f.t, params[0], .left)
	} else {
		params[0]
	}
	if rh_child(f.t, param, .type_annotation) < 0 {
		return false
	}
	return rea_typ(f.t, param) == .object_pattern || 'props' in f.first_token_values(param)
}

// --- propTypes.js ---

// rea_annotation_of is resolveTypeAnnotation: the TSTypeAnnotation of a node, or the node.
fn rea_annotation_of(t &estree.EsTree, node int) int {
	left := rh_child(t, rh_child(t, node, .left), .type_annotation)
	if left >= 0 {
		return left
	}
	annotation := rh_child(t, node, .type_annotation)
	return if annotation >= 0 { annotation } else { node }
}

// props_class is ClassDeclaration, and ClassExpression, which waits for the end.
fn (mut d ReaDetect) props_class(node int) {
	if rea_typ(d.t, node) == .class_expression {
		d.class_expressions << node
		return
	}
	d.props_super_type(node)
}

fn (mut d ReaDetect) props_super_type(node int) {
	arguments := rh_child(d.t, node, .super_type_arguments)
	if arguments < 0 {
		return
	}
	params := d.t.list(arguments, .params) or { []int{} }
	if params.len == 0 {
		return
	}
	// Flow <=0.52 had 3 type parameters, of which the second one is the props.
	position := if version := d.f.flow_version {
		if rea_version_at_least(version, 0, 53, 0) { 0 } else { 1 }
	} else if params.len <= 2 {
		0
	} else {
		1
	}
	d.declare_props(node, if position < params.len { params[position] } else { -1 }, node)
}

fn (mut d ReaDetect) props_program_exit() {
	for node in d.class_expressions {
		d.props_super_type(node)
	}
}

// props_class_property is `ClassProperty, PropertyDefinition`.
fn (mut d ReaDetect) props_class_property(node int) {
	annotation := rh_child(d.t, node, .type_annotation)
	if annotation >= 0 && 'props' in d.f.first_token_values(node) {
		d.declare_props(node, annotation, node)
	} else if rea_is_prop_types(d.t, node) {
		d.declare_props(node, rea_prop(d.t, node, .value), node)
	}
}

// props_object is ObjectExpression.
fn (mut d ReaDetect) props_object(node int) {
	for property in d.t.list(node, .properties) or { []int{} } {
		if rea_is_prop_types(d.t, property) {
			d.declare_props(node, rea_prop(d.t, property, .value), node)
		}
	}
}

// props_member is MemberExpression.
fn (mut d ReaDetect) props_member(node int) {
	if !rea_is_prop_types(d.t, node) {
		return
	}
	component := d.related_component(node) or { return }
	parent := d.t.nodes[node].parent
	right := rh_child(d.t, parent, .right)
	// A RangeError (a propType that contains itself) is caught here.
	d.mark_declared(component.node, if right >= 0 { right } else { parent }, node) or {}
	d.resolving = 0
}

// props_method is MethodDefinition: `static get propTypes() { return … }`.
fn (mut d ReaDetect) props_method(node int) {
	t := d.t
	if !(t.flag(node, .static_) or { false }) || t.string_of(node, .kind) or { '' } != 'get'
		|| !rea_is_prop_types(t, node) {
		return
	}
	statements := rea_statements(t, rh_child(t, node, .value)) or { return }
	for i := statements.len - 1; i >= 0; i-- {
		if rea_typ(t, statements[i]) == .return_statement {
			d.declare_props(node, rea_prop(t, statements[i], .argument), node)
			return
		}
	}
}

// declare_props is markPropTypesAsDeclared where an exception stops ESLint.
fn (mut d ReaDetect) declare_props(node int, prop_types int, root int) {
	d.mark_declared(node, prop_types, root) or { d.failed = true }
	d.resolving = 0
}

// mark_declared is markPropTypesAsDeclared: the component of the node declares the props of
// `prop_types` (-1 for undefined, rea_null for null).
fn (mut d ReaDetect) mark_declared(node int, prop_types int, root int) ! {
	t := d.t
	mut declared := &ReaProps(unsafe { nil })
	mut ignore := false
	mut component := d.closest(node)
	if found := component {
		declared = found.declared
		ignore = found.ignore_props
	}
	if declared == unsafe { nil } {
		declared = &ReaProps{}
	}
	if prop_types == -1 {
		ignore = true
	} else if prop_types >= 0 {
		match rea_typ(t, prop_types) {
			.object_expression {
				for property in t.list(prop_types, .properties) or { []int{} } {
					value := rh_child(t, property, .value)
					if value < 0 {
						ignore = true
						continue
					}
					d.declare_property(mut declared, property, value, root)!
				}
			}
			.member_expression {
				ignore = d.declare_member(prop_types, root, declared, ignore)!
			}
			.identifier {
				v := d.f.variable_named(node, rh_name(t, prop_types))
				if v >= 0 {
					defs := d.f.tree.variables[v].defs
					if defs.len > 0 {
						d.enter_resolving()!
						d.mark_declared(node, rea_prop(t, d.f.def_node(defs.last()), .init), root)!
						d.resolving--
					}
					return
				}
				ignore = true
			}
			.call_expression {
				arguments := t.list(prop_types, .arguments) or { []int{} }
				if arguments.len > 0
					&& rea_is_prop_wrapper(d.f.prop_wrappers, d.f.text(rh_child(t, prop_types, .callee))) {
					d.mark_declared(node, arguments[0], root)!
					return
				}
			}
			.ts_type_reference, .ts_type_annotation {
				ignore = d.declare_type(prop_types, mut declared, root)!
			}
			else {
				ignore = true
			}
		}
	}
	if mut found := component {
		found.declared = declared
		found.ignore_props = ignore
		found.touch()
	}
}

fn (mut d ReaDetect) enter_resolving() ! {
	d.resolving++
	if d.resolving > rea_max_resolving {
		return error('Maximum call stack size exceeded')
	}
}

// declare_property declares a property of an object of propTypes.
fn (mut d ReaDetect) declare_property(mut declared ReaProps, property int, value int, root int) ! {
	key := rea_key_value(d.t, property) or { 'undefined' }
	mut prop := d.declaration(value, key, root)!
	prop.full_name = key
	prop.name = key
	prop.node = property
	prop.is_required = rea_is_required_type(d.t, value)
	declared.items[key] = prop
}

// declare_member is the case MemberExpression of markPropTypesAsDeclared: `Component.propTypes.a.b
// = …`. It gives ignorePropsValidation.
fn (mut d ReaDetect) declare_member(prop_types int, root int, declared &ReaProps, ignore bool) !bool {
	t := d.t
	mut node := prop_types
	mut current := unsafe { declared }
	for node >= 0 && t.nodes[node].parent >= 0
		&& rea_typ(t, t.nodes[node].parent) != .assignment_expression
		&& rh_child(t, node, .property) >= 0 && current != unsafe { nil } {
		name := rh_name(t, rh_child(t, node, .property))
		if prop := current.items[name] {
			current = prop.children
			node = t.nodes[node].parent
		} else {
			// This will crash at runtime because we haven't seen this key before: do not declare it.
			node = -1
		}
	}
	if node >= 0 && t.nodes[node].parent >= 0 && rh_child(t, node, .property) >= 0 {
		parent := t.nodes[node].parent
		left := rh_child(t, parent, .left)
		object := rh_child(t, left, .object)
		if left != node || object < 0 {
			return true
		}
		text := d.f.text(object)
		// getText(…).replace(/^.*\.propTypes\./, ''), whose `.` stops at the end of the line.
		first_line := text.all_before('\n').all_before('\r').all_before(' ').all_before(' ')
		parent_prop := if at := first_line.last_index('.propTypes.') {
			text[at + '.propTypes.'.len..]
		} else {
			text
		}
		right := rh_child(t, parent, .right)
		mut prop := d.declaration(right, parent_prop, root)!
		prop.name = rh_name(t, rh_child(t, node, .property))
		prop.full_name = parent_prop + '.' + prop.name
		prop.node = parent
		prop.is_required = rea_is_required_type(t, right)
		if current == unsafe { nil } {
			return error("Cannot set properties of undefined (setting '${prop.name}')")
		}
		current.items[prop.name] = prop
		return ignore
	}
	// A propType used inside of another propType is not a usage: the component is still validated.
	mut at := node
	for at >= 0 {
		if (rea_typ(t, at) == .assignment_expression && rea_is_prop_types(t, rh_child(t, at, .left)))
			|| (rea_typ(t, at) in [.property_definition, .property] && rea_is_prop_types(t, at)) {
			return ignore
		}
		at = t.nodes[at].parent
	}
	return true
}

// resolve_identifier is resolveValueForIdentifierNode: the initializer of a variable of the function
// (or the file) of `root`; none when the node is no such name.
fn (d &ReaDetect) resolve_identifier(node int, root int) ?int {
	if root < 0 || !rh_is(d.t, node, .identifier) {
		return none
	}
	scope := d.f.tree.scopes[d.f.scope_of(root)].variable_scope
	v := d.f.tree.set_get(scope, rh_name(d.t, node))?
	defs := d.f.tree.variables[v].defs
	if defs.len == 0 {
		return -1
	}
	return rh_child(d.t, d.f.def_node(defs.last()), .init)
}

// declaration is buildReactDeclarationTypes: what a propType declares.
fn (mut d ReaDetect) declaration(node int, parent_name string, root int) !&ReaProp {
	t := d.t
	mut value := node
	validator := rh_child(t, rh_child(t, value, .callee), .object)
	if validator >= 0 && rh_name(t, validator) in d.custom_validators {
		return &ReaProp{}
	}
	mut resolved := false
	if found := d.resolve_identifier(value, root) {
		resolved = true
		value = found
	}
	if rea_is_required_type(t, value) {
		value = rh_child(t, value, .object)
	}
	if !resolved {
		if found := d.resolve_identifier(value, root) {
			resolved = true
			value = found
		}
	}
	if !rh_is(t, value, .call_expression) {
		return &ReaProp{}
	}
	arguments := t.list(value, .arguments) or { []int{} }
	if arguments.len == 0 {
		return &ReaProp{}
	}
	if resolved {
		d.enter_resolving()!
	}
	defer {
		if resolved {
			d.resolving--
		}
	}
	argument := arguments[0]
	name := rh_name(t, rh_child(t, rh_child(t, value, .callee), .property))
	match name {
		'shape', 'exact' {
			if rea_typ(t, argument) != .object_expression {
				return &ReaProp{}
			}
			mut children := &ReaProps{}
			for property in t.list(argument, .properties) or { []int{} } {
				child_value := rh_child(t, property, .value)
				if child_value < 0 {
					continue
				}
				key := rea_key_value(t, property)
				full_name := parent_name + '.' + (key or { '' })
				mut child := d.declaration(child_value, full_name, root)!
				child.full_name = full_name
				child.name = key or { 'undefined' }
				child.node = property
				children.items[child.name] = child
			}
			return &ReaProp{
				typ:      name
				children: children
			}
		}
		'arrayOf', 'objectOf' {
			mut child := d.declaration(argument, parent_name + '.*', root)!
			child.full_name = parent_name + '.*'
			child.name = '__ANY_KEY__'
			child.node = argument
			mut children := &ReaProps{}
			children.items['__ANY_KEY__'] = child
			return &ReaProp{
				typ:      'object'
				children: children
			}
		}
		'oneOfType' {
			mut members := []&ReaProp{}
			for element in t.list(argument, .elements) or { []int{} } {
				members << d.declaration(element, parent_name, root)!
			}
			if members.len == 0 {
				return &ReaProp{}
			}
			return &ReaProp{
				typ:     'union'
				members: members
			}
		}
		else {
			return &ReaProp{}
		}
	}
}

// props_function is markAnnotatedFunctionArgumentsAsDeclared.
fn (mut d ReaDetect) props_function(node int, root int) {
	t := d.t
	params := t.list(node, .params) or { []int{} }
	if params.len == 0 {
		return
	}
	parent := t.nodes[node].parent
	callee := rh_child(t, parent, .callee)
	if callee >= 0 && (rh_name(t, callee) == 'forwardRef'
		|| (rh_name(t, rh_child(t, callee, .object)) == 'React'
			&& rh_name(t, rh_child(t, callee, .property)) == 'forwardRef')) {
		if arguments := t.list(rea_type_arguments(t, parent), .params) {
			mut declared := &ReaProps{}
			ignore := d.declare_type(if arguments.len > 1 { arguments[1] } else { -1 }, mut
				declared, root) or {
				d.failed = true
				return
			}
			if mut component := d.closest(node) {
				component.declared = declared
				component.ignore_props = ignore
				component.touch()
			}
			return
		}
	}
	sibling := rh_child(t, parent, .id)
	sibling_annotation := rh_child(t, sibling, .type_annotation)
	annotated := d.f.is_annotated_props(node)
	if !annotated && sibling_annotation < 0 {
		return
	}
	// https://github.com/jsx-eslint/eslint-plugin-react/issues/2784
	if rea_typ(t, node) == .arrow_function_expression && rea_is_inside_class_body(t, node) {
		return
	}
	if !d.f.returns_jsx_or_null(node, false) || (rh_is(t, parent, .variable_declarator)
		&& !rea_is_capitalized(rh_name(t, rh_child(t, parent, .id)))) {
		return
	}
	if annotated {
		d.declare_props(node, rea_annotation_of(t, params[0]), root)
		return
	}
	annotation := rh_child(t, sibling_annotation, .type_annotation)
	if annotation >= 0 && rea_typ(t, annotation) != .ts_type_reference
		&& rea_type_arguments(t, annotation) < 0 {
		return
	}
	// isValidReactGenericTypeAnnotation
	type_name := rh_child(t, annotation, .type_name)
	if type_name >= 0 {
		name := rh_name(t, type_name)
		right := rh_name(t, rh_child(t, type_name, .right))
		if name != '' {
			if name !in d.generic_imports {
				return
			}
		} else if right != '' && (rh_name(t, rh_child(t, type_name, .left)) !in d.generic_imports
			|| right !in rea_generic_types) {
			return
		}
	}
	d.declare_props(node, sibling_annotation, root)
}

fn rea_is_inside_class_body(t &estree.EsTree, node int) bool {
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if rea_typ(t, parent) == .class_body {
			return true
		}
		parent = t.nodes[parent].parent
	}
	return false
}

// --- DeclarePropTypesForTSTypeAnnotation ---

struct ReaTypeDeclaration {
	root int
mut:
	declared   &ReaProps
	found      []int
	seen       map[string]bool
	children   bool // shouldSpecifyOptionalChildrenProps
	class_name bool // shouldSpecifyClassNameProp
	ignore     bool
}

// declare_type declares the props of a type; it gives shouldIgnorePropTypes.
fn (mut d ReaDetect) declare_type(node int, mut declared ReaProps, root int) !bool {
	t := d.t
	mut r := ReaTypeDeclaration{
		root:     root
		declared: unsafe { &declared }
	}
	d.visit_type(node, mut r)!
	if r.children {
		declared.items['children'] = &ReaProp{
			name:      'children'
			full_name: 'children'
		}
	}
	if r.class_name {
		declared.items['className'] = &ReaProp{
			name:      'className'
			full_name: 'className'
		}
	}
	for member in r.found {
		if rea_typ(t, member) !in [.ts_property_signature, .ts_method_signature] {
			continue
		}
		key := rh_child(t, member, .key)
		name := if rea_typ(t, key) == .literal {
			if t.prop(key, .value) or { estree.Prop{} }.kind == .number {
				t.string_of(key, .raw) or { '' }
			} else {
				rea_value_text(t, key) or { 'null' }
			}
		} else {
			t.string_of(key, .name) or { 'undefined' }
		}
		declared.items[name] = &ReaProp{
			name:        name
			full_name:   name
			node:        member
			is_required: !(t.flag(member, .optional) or { false })
		}
	}
	return r.ignore
}

// visit_type is visitTSNode.
fn (mut d ReaDetect) visit_type(node int, mut r ReaTypeDeclaration) ! {
	t := d.t
	if node < 0 {
		return
	}
	match rea_typ(t, node) {
		.ts_type_annotation, .ts_type_alias_declaration {
			d.visit_type(rh_child(t, node, .type_annotation), mut r)!
		}
		.ts_type_reference, .ts_interface_heritage {
			d.search_type(node, mut r)!
		}
		.ts_type_literal {
			r.found << t.list(node, .members) or { []int{} }
		}
		.ts_intersection_type {
			for typ in t.list(node, .types) or { []int{} } {
				d.visit_type(typ, mut r)!
			}
		}
		.ts_type_parameter_instantiation {
			for param in t.list(node, .params) or { []int{} } {
				d.visit_type(param, mut r)!
			}
		}
		else {
			r.ignore = true
		}
	}
}

// rea_end_type_name is getLeftMostTypeName (with `left`) and getRightMostTypeName (with `right`).
fn rea_end_type_name(t &estree.EsTree, node int, side estree.Key) string {
	mut at := node
	for at >= 0 {
		name := rh_name(t, at)
		if name != '' {
			return name
		}
		at = rh_child(t, at, side)
	}
	return ''
}

// search_type is searchDeclarationByName: the interfaces and type aliases of the name at the top of
// the file, or the props given to a type of React.
fn (mut d ReaDetect) search_type(node int, mut r ReaTypeDeclaration) ! {
	t := d.t
	mut name := ''
	if rea_typ(t, node) == .ts_type_reference {
		type_name := rh_child(t, node, .type_name)
		name = rh_name(t, type_name)
		leftmost := rea_end_type_name(t, type_name, .left)
		arguments := rea_type_arguments(t, node)
		if leftmost in d.generic_imports && arguments >= 0 {
			// type PropsWithChildren<P> = P & { children?: ReactNode | undefined }
			r.children = true
			rightmost := rea_end_type_name(t, type_name, .right)
			if leftmost == 'React' && rightmost in ['HTMLAttributes', 'HTMLElement', 'HTMLProps'] {
				r.class_name = true
			}
			generic := if leftmost != rightmost {
				rightmost
			} else {
				d.local_to_imported[rightmost] or { '' }
			}
			if generic !in rea_generic_types {
				return
			}
			index := if generic in ['ForwardRefRenderFunction', 'forwardRef'] { 1 } else { 0 }
			params := t.list(arguments, .params) or { []int{} }
			if index < params.len {
				d.visit_type(params[index], mut r)!
			}
			return
		}
	} else {
		name = rh_name(t, rh_child(t, node, .expression))
	}
	if name == '' {
		r.ignore = true
		return
	}
	if name == 'ReturnType' {
		d.return_type(node, mut r)!
		return
	}
	// Prevent recursive inheritance.
	if name in r.seen {
		r.ignore = true
		return
	}
	r.seen[name] = true
	mut found := false
	for statement in t.list(t.root, .body) or { []int{} } {
		mut declaration := statement
		if rea_typ(t, statement) == .export_named_declaration {
			declaration = rh_child(t, statement, .declaration)
			if rh_is(t, declaration, .ts_type_alias_declaration)
				&& t.string_of(statement, .export_kind) or { '' } != 'type' {
				continue
			}
		}
		if declaration < 0 || rea_typ(t, declaration) !in [.ts_interface_declaration,
			.ts_type_alias_declaration]
			|| rh_name(t, rh_child(t, declaration, .id)) != name {
			continue
		}
		found = true
		if rea_typ(t, declaration) == .ts_interface_declaration {
			r.found << t.list(rh_child(t, declaration, .body), .body) or { []int{} }
		} else {
			d.visit_type(rh_child(t, declaration, .type_annotation), mut r)!
		}
		for heritage in t.list(declaration, .extends_) or { []int{} } {
			d.visit_type(heritage, mut r)!
		}
	}
	if !found {
		r.ignore = true
	}
}

// return_type is convertReturnTypeToPropTypes: `ReturnType<typeof mapStateToProps>`.
fn (mut d ReaDetect) return_type(node int, mut r ReaTypeDeclaration) ! {
	t := d.t
	params := t.list(rea_type_arguments(t, node), .params) or { []int{} }
	if params.len != 1 {
		r.ignore = true
		return
	}
	mut returned := params[0]
	if rea_typ(t, returned) == .ts_type_reference {
		returned = rh_child(t, returned, .type_name)
	}
	if rh_is(t, returned, .ts_type_query) {
		name := rh_name(t, rh_child(t, returned, .expr_name))
		mut functions := []int{}
		for statement in t.list(t.root, .body) or { []int{} } {
			if rea_typ(t, statement) != .variable_declaration {
				continue
			}
			declarations := t.list(statement, .declarations) or { []int{} }
			if declarations.any(rh_name(t, rh_child(t, it, .id)) == name) {
				functions << declarations.map(rh_child(t, it, .init))
			}
		}
		if functions.len == 0 {
			// Cannot find identifier in current scope. It might be an exported type.
			r.ignore = true
		}
		for function in functions {
			d.returned_props(function, mut r)!
		}
		return
	}
	// ReturnType<() => Props>
	if rh_is(t, returned, .ts_function_type) {
		annotation := rh_child(t, returned, .return_type)
		if rh_is(t, annotation, .ts_type_annotation) {
			d.visit_type(annotation, mut r)!
			return
		}
	}
	r.ignore = true
}

// returned_props declares what a function returns.
fn (mut d ReaDetect) returned_props(function int, mut r ReaTypeDeclaration) ! {
	t := d.t
	if !rea_is_function_expression(t, function) && !rh_is(t, function, .function_declaration) {
		return
	}
	mut result := rh_child(t, function, .body)
	if rh_is(t, result, .block_statement) {
		result = rh_child(t, rea_return_statement(t, function), .argument)
	}
	if rh_is(t, result, .call_expression) {
		arguments := rea_type_arguments(t, result)
		if arguments >= 0 {
			d.visit_type(arguments, mut r)!
		} else {
			r.ignore = true
		}
		return
	}
	if !rh_is(t, result, .object_expression) {
		return
	}
	for property in t.list(result, .properties) or { []int{} } {
		argument := rh_child(t, property, .argument)
		if rh_is(t, argument, .call_expression) {
			arguments := rea_type_arguments(t, argument)
			if arguments < 0 {
				r.ignore = true
				continue
			}
			d.visit_type(arguments, mut r)!
		}
		value := rh_child(t, property, .value)
		if value < 0 {
			r.ignore = true
			continue
		}
		d.declare_property(mut r.declared, property, value, r.root)!
	}
}

// --- defaultProps.js ---

// default_value is resolveNodeValue: the object given, through a variable and a prop wrapper; -1
// when it cannot be resolved.
fn (d &ReaDetect) default_value(node int) int {
	t := d.t
	if rh_is(t, node, .identifier) {
		return d.f.value_of_variable(node, rh_name(t, node))
	}
	if rh_is(t, node, .call_expression) {
		arguments := t.list(node, .arguments) or { []int{} }
		if arguments.len > 0
			&& rea_is_prop_wrapper(d.f.prop_wrappers, rh_name(t, rh_child(t, node, .callee))) {
			return d.default_value(arguments[0])
		}
	}
	return node
}

// add_defaults is addDefaultPropsToComponent(component, getDefaultPropsFromObjectExpression(object)).
fn (d &ReaDetect) add_defaults(mut component ReaComponent, object int) {
	if component.unresolved_defaults {
		return
	}
	component.touch()
	properties := d.t.list(object, .properties) or { []int{} }
	if properties.any(rea_typ(d.t, it) == .spread_element) {
		component.unresolved_defaults = true
		return
	}
	if component.defaults == unsafe { nil } {
		component.defaults = &ReaDefaults{}
	}
	for property in properties {
		component.defaults.nodes[rea_strip_quotes(d.f.text(rh_child(d.t, property, .key)))] = property
	}
}

// rea_strip_quotes is `text.replace(/^["']|["']$/g, '')`.
fn rea_strip_quotes(text string) string {
	mut out := text
	if out.len > 0 && out[0] in [`"`, `'`] {
		out = out[1..]
	}
	if out.len > 0 && out[out.len - 1] in [`"`, `'`] {
		out = out[..out.len - 1]
	}
	return out
}

// defaults_member is MemberExpression.
fn (mut d ReaDetect) defaults_member(node int) {
	t := d.t
	if !rea_is_default_props(t, node) {
		return
	}
	mut component := d.related_component(node) or { return }
	parent := t.nodes[node].parent
	if rea_typ(t, parent) == .assignment_expression {
		object := d.default_value(rh_child(t, parent, .right))
		if !rh_is(t, object, .object_expression) {
			d.set_unresolved_defaults(component.node)
			return
		}
		if component.unresolved_defaults {
			return
		}
		if mut updated := d.closest(component.node) {
			d.add_defaults(mut updated, object)
		}
		return
	}
	// MyComponent.defaultProps.baz = …
	grandparent := t.nodes[parent].parent
	if rea_typ(t, parent) == .member_expression && rh_is(t, grandparent, .assignment_expression) {
		if component.unresolved_defaults {
			return
		}
		if mut updated := d.closest(component.node) {
			updated.touch()
			if updated.defaults == unsafe { nil } {
				updated.defaults = &ReaDefaults{}
			}
			updated.defaults.nodes[rh_name(t, rh_child(t, parent, .property))] = grandparent
		}
	}
}

fn (mut d ReaDetect) set_unresolved_defaults(node int) {
	if mut component := d.closest(node) {
		component.touch()
		component.unresolved_defaults = true
	}
}

// defaults_method is MethodDefinition: `static get defaultProps() { return … }`.
fn (mut d ReaDetect) defaults_method(node int) {
	t := d.t
	if !(t.flag(node, .static_) or { false }) || t.string_of(node, .kind) or { '' } != 'get'
		|| !rea_is_default_props(t, node) {
		return
	}
	mut component := d.get(d.f.parent_es6_component(node)) or { return }
	argument := rh_child(t, rea_return_statement(t, node), .argument)
	object := d.default_value(argument)
	if rh_is(t, object, .object_expression) {
		d.add_defaults(mut component, object)
	}
}

// defaults_class_property is `ClassProperty, PropertyDefinition`.
fn (mut d ReaDetect) defaults_class_property(node int) {
	t := d.t
	value := rh_child(t, node, .value)
	if !(t.flag(node, .static_) or { false }) || value < 0 || !rea_is_default_props(t, node) {
		return
	}
	mut component := d.get(d.f.parent_es6_component(node)) or { return }
	object := d.default_value(value)
	if rh_is(t, object, .object_expression) {
		d.add_defaults(mut component, object)
	}
}

// defaults_object is ObjectExpression: `getDefaultProps` of createReactClass.
fn (mut d ReaDetect) defaults_object(node int) {
	t := d.t
	if !d.f.is_es5_component(node) {
		return
	}
	mut component := d.get(node) or { return }
	for property in t.list(node, .properties) or { []int{} } {
		if rea_typ(t, property) == .spread_element || !rea_is_default_props(t, property)
			|| !rh_is(t, rh_child(t, property, .value), .function_expression) {
			continue
		}
		object := rh_child(t, rea_return_statement(t, property), .argument)
		if rh_is(t, object, .object_expression) {
			d.add_defaults(mut component, object)
		}
	}
}
