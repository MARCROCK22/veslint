module rules

import estree

// Port of lib/util/Components.js of eslint-plugin-react 7.37.5: the detection of the components of
// a file. A rule made with `Components.detect` runs a ReaDetect beside its own handlers, node by
// node: `for step in t.steps() { d.step(step) … the rule's handlers … }`, as mergeRules does. The
// list of components is only complete at the end (`Program:exit`), but the rules may read it before.

// ReaUsedProp is a prop a component uses: its name, the path to it and its node.
struct ReaUsedProp {
	name      string
	all_names []string
	node      int
}

@[heap]
struct ReaUsedList {
mut:
	items []ReaUsedProp
}

// ReaProp is the declaration of a prop (DeclaredPropType): `typ` is 'shape', 'exact', 'object' or
// 'union', '' when the prop is declared without the need for further analysis. The children are
// `children` (by name) or, of a union, `members`.
@[heap]
struct ReaProp {
mut:
	typ         string
	name        string
	full_name   string
	node        int = -1
	is_required bool
	children    &ReaProps = unsafe { nil }
	members     []&ReaProp
}

@[heap]
struct ReaProps {
mut:
	items map[string]&ReaProp
}

// names are Object.keys of the props: the integers first, in order.
fn (p &ReaProps) names() []string {
	return rea_object_keys(p.items.keys())
}

fn (p &ReaProps) values() []&ReaProp {
	mut out := []&ReaProp{}
	for name in p.names() {
		out << p.items[name] or { continue }
	}
	return out
}

// rea_object_keys puts the keys of an object in JavaScript's order.
fn rea_object_keys(keys []string) []string {
	mut indexes := keys.filter(is_array_index_key(it))
	if indexes.len == 0 {
		return keys
	}
	indexes.sort_with_compare(fn (a &string, b &string) int {
		return int(a.u64() > b.u64()) - int(a.u64() < b.u64())
	})
	indexes << keys.filter(!is_array_index_key(it))
	return indexes
}

// ReaComponent is a component of the list, or a node that may be one: confidence 0 is banned, 1
// maybe, 2 yes.
@[heap]
struct ReaComponent {
	node  int
	index int // its place in ReaDetect.items, for what a rule keeps of it
mut:
	confidence    int
	used          &ReaUsedList = unsafe { nil } // usedPropTypes, nil for undefined
	ignore_unused bool // ignoreUnusedPropTypesValidation
	declared      &ReaProps = unsafe { nil } // declaredPropTypes, nil for undefined
	ignore_props  bool // ignorePropsValidation
	// defaultProps: nil for undefined; `unresolved` when they cannot be known.
	defaults            &ReaDefaults = unsafe { nil }
	unresolved_defaults bool
	// marks are the properties the rule sets in its components (those that are true).
	marks map[string]bool
}

@[heap]
struct ReaDefaults {
mut:
	nodes map[string]int // the node of each default, by name
}

@[heap]
struct ReaDetect {
	t                 &estree.EsTree
	custom_validators []string
mut:
	f     &ReaFile
	ids   map[u64]int // the place in `items` of a component, by the range of its node (getId)
	items []&ReaComponent
	// The default and named import specifiers of React.
	default_imports []int
	named_imports   []int
	// prop types (react_prop_types.v)
	class_expressions []int
	generic_imports   map[string]bool
	local_to_imported map[string]string
	resolving         int
	// used prop types (react_used_prop_types.v)
	async_safe bool
	variables  ReaPropVariables
	marking    int
	// stateless keeps getStatelessComponent of the nodes whose answer does not depend on the
	// components found so far (`asked_components`).
	stateless        map[int]int
	asked_components bool
	// failed: ESLint throws an exception, and the rule gives nothing.
	failed bool
}

fn new_rea_detect(f &ReaFile, custom_validators []string) &ReaDetect {
	return &ReaDetect{
		t:                 f.t
		f:                 unsafe { f }
		custom_validators: custom_validators
		async_safe:        f.version_at_least(16, 3, 0)
		variables:         new_rea_prop_variables()
	}
}

// step runs the instructions of Components.detect on a node.
fn (mut d ReaDetect) step(step estree.Step) {
	node := step.node
	typ := rea_typ(d.t, node)
	if step.leave {
		match typ {
			.function_declaration, .arrow_function_expression, .function_expression {
				d.variables.pop_scope()
			}
			.program {
				d.props_program_exit()
				d.used_program_exit()
			}
			else {}
		}

		return
	}
	match typ {
		.call_expression {
			arguments := d.t.list(node, .arguments) or { []int{} }
			if d.is_wrapper(node) && arguments.len > 0
				&& rea_is_function_expression(d.t, arguments[0]) {
				d.add(node, 2)
			}
		}
		.class_expression, .class_declaration {
			if d.f.is_es6_component(node) {
				d.add(node, 2)
			}
			d.props_class(node)
		}
		.object_expression {
			if d.f.is_es5_component(node) {
				d.add(node, 2)
			}
			d.props_object(node)
			d.defaults_object(node)
		}
		.function_expression, .function_declaration, .arrow_function_expression {
			if typ != .arrow_function_expression && d.t.flag(node, .async) or { false }
				&& d.t.flag(node, .generator) or { false } {
				d.add(node, 0)
			} else {
				component := d.stateless_component(node)
				if component >= 0 {
					d.add(component, 2)
				}
			}
			if typ != .function_expression {
				d.props_function(node, -1)
			} else if !rh_is(d.t, d.t.nodes[node].parent, .method_definition) {
				d.props_function(node, node)
			}
			d.used_function(node)
		}
		.this_expression {
			// Ban functions accessing a property on a ThisExpression.
			component := d.parent_stateless_component(node)
			if component >= 0 && rea_typ(d.t, component) in [.function_declaration,
				.function_expression, .arrow_function_expression]
				&& rh_child(d.t, d.t.nodes[node].parent, .property) >= 0 {
				d.add(node, 0)
			}
		}
		.property_definition {
			d.props_class_property(node)
			d.defaults_class_property(node)
		}
		.import_declaration {
			if rea_string_value(d.t, rh_child(d.t, node, .source)) or { '' } == 'react' {
				d.react_import(node)
			}
		}
		.member_expression {
			d.props_member(node)
			d.defaults_member(node)
			d.used_member(node)
		}
		.method_definition {
			d.props_method(node)
			d.defaults_method(node)
		}
		.variable_declarator {
			d.used_declarator(node)
		}
		.jsx_spread_attribute {
			d.used_jsx_spread(node)
		}
		.object_pattern {
			d.used_object_pattern(node)
		}
		else {}
	}
}

// react_import are the instructions on an import of 'react'.
fn (mut d ReaDetect) react_import(node int) {
	for specifier in d.t.list(node, .specifiers) or { []int{} } {
		local := rh_name(d.t, rh_child(d.t, specifier, .local))
		match rea_typ(d.t, specifier) {
			.import_default_specifier {
				d.generic_imports[local] = true
				d.default_imports << specifier
			}
			.import_namespace_specifier {
				d.generic_imports[local] = true
			}
			.import_specifier {
				imported := rh_name(d.t, rh_child(d.t, specifier, .imported))
				if imported in rea_generic_types {
					d.generic_imports[local] = true
					d.local_to_imported[local] = imported
				}
				d.named_imports << specifier
			}
			else {}
		}
	}
}

// --- the list ---

// add is components.add.
fn (mut d ReaDetect) add(node int, confidence int) &ReaComponent {
	id := rh_node_key(d.t, node)
	if i := d.ids[id] {
		mut item := d.items[i]
		if confidence == 0 || item.confidence == 0 {
			item.confidence = 0
		} else if confidence > item.confidence {
			item.confidence = confidence
		}
		return item
	}
	item := &ReaComponent{
		node:       node
		index:      d.items.len
		confidence: confidence
	}
	d.ids[id] = d.items.len
	d.items << item
	return item
}

// get is components.get: the component of a node, unless it is banned.
fn (d &ReaDetect) get(node int) ?&ReaComponent {
	if node < 0 {
		return none
	}
	i := d.ids[rh_node_key(d.t, node)] or { return none }
	item := d.items[i]
	return if item.confidence >= 1 { item } else { none }
}

// closest is the component components.set(node, …) updates: the one of the node or of its closest
// ancestor with one.
fn (d &ReaDetect) closest(node int) ?&ReaComponent {
	mut at := node
	for at >= 0 {
		if component := d.get(at) {
			return component
		}
		at = d.t.nodes[at].parent
	}
	return none
}

// mark is components.set(node, { [name]: value }) of a rule.
fn (mut d ReaDetect) mark(node int, name string, value bool) {
	mut component := d.closest(node) or { return }
	component.touch()
	component.marks[name] = value
}

// touch: components.set leaves a list of used props, empty when there was none.
fn (mut c ReaComponent) touch() {
	if c.used == unsafe { nil } {
		c.used = &ReaUsedList{}
	}
}

fn rea_same_used(a ReaUsedProp, b ReaUsedProp) bool {
	return a.name == b.name && a.all_names.join('') == b.all_names.join('')
}

// rea_merge_used is mergeUsedPropTypes.
fn rea_merge_used(list &ReaUsedList, added []ReaUsedProp) &ReaUsedList {
	mut items := []ReaUsedProp{}
	if list != unsafe { nil } {
		items << list.items
	}
	known := items.len
	for prop in added {
		if !items[..known].any(rea_same_used(it, prop)) {
			items << prop
		}
	}
	return &ReaUsedList{
		items: items
	}
}

// list is components.list(): the components with confidence 2, with the props the less sure nodes
// inside them use.
fn (mut d ReaDetect) list() []&ReaComponent {
	mut used := map[u64]&ReaUsedList{}
	for item in d.items {
		if item.confidence >= 2 {
			continue
		}
		mut node := d.t.nodes[item.node].parent
		mut found := ?&ReaComponent(none)
		for node >= 0 && rea_typ(d.t, node) != .decorator {
			if component := d.get(node) {
				found = component
				break
			}
			node = d.t.nodes[node].parent
		}
		component := found or { continue }
		props := if item.used == unsafe { nil } {
			[]ReaUsedProp{}
		} else {
			item.used.items.filter(it.node < 0
				|| d.t.string_of(it.node, .kind) or { '' } != 'init')
		}
		id := rh_node_key(d.t, component.node)
		used[id] = rea_merge_used(used[id] or { unsafe { nil } }, props)
	}
	mut out := []&ReaComponent{}
	for mut item in d.items {
		if item.confidence < 2 {
			continue
		}
		if added := used[rh_node_key(d.t, item.node)] {
			item.used = rea_merge_used(item.used, added.items)
		}
		out << item
	}
	return out
}

// --- utils ---

// is_wrapper is isPragmaComponentWrapper: a call of `memo`, `forwardRef` or a function of the
// setting componentWrapperFunctions that does not wrap a component found before.
fn (mut d ReaDetect) is_wrapper(node int) bool {
	t := d.t
	if !rh_is(t, node, .call_expression) {
		return false
	}
	callee := rh_child(t, node, .callee)
	for wrapper in d.f.wrappers {
		if rh_is(t, callee, .member_expression) {
			if wrapper.object != '' && wrapper.object == rh_name(t, rh_child(t, callee, .object))
				&& wrapper.property == rh_name(t, rh_child(t, callee, .property))
				&& !d.wraps_component(node) {
				return true
			}
			continue
		}
		name := rh_name(t, callee)
		if name != '' && wrapper.property == name && (wrapper.object == ''
			|| (wrapper.object == d.f.pragma && d.f.from_pragma(node, name))) {
			return true
		}
	}
	return false
}

// wraps_component is nodeWrapsComponent: the function given renders a component found before.
fn (mut d ReaDetect) wraps_component(node int) bool {
	t := d.t
	d.asked_components = true
	mut child := ''
	arguments := t.list(node, .arguments) or { []int{} }
	if arguments.len > 0 {
		body := rh_child(t, arguments[0], .body)
		if rh_is(t, body, .jsx_element) {
			child = rea_jsx_name(t, body)
		} else if rh_is(t, body, .block_statement) {
			for statement in t.list(body, .body) or { []int{} } {
				if rea_typ(t, statement) == .return_statement {
					child = rea_jsx_name(t, rh_child(t, statement, .argument))
					break
				}
			}
		}
	}
	// getDetectedComponents: the classes and the arrow functions of a variable.
	mut found := false
	for component in d.list() {
		parent := t.nodes[component.node].parent
		name := if rea_typ(t, component.node) == .class_declaration {
			rh_name(t, rh_child(t, component.node, .id))
		} else if rea_typ(t, component.node) == .arrow_function_expression
			&& rh_is(t, parent, .variable_declarator) {
			rh_name(t, rh_child(t, parent, .id))
		} else {
			''
		}
		if child != '' && name == child {
			found = true
		}
	}
	return found
}

// rea_jsx_name is getComponentNameFromJSXElement, '' for none.
fn rea_jsx_name(t &estree.EsTree, node int) string {
	if !rh_is(t, node, .jsx_element) {
		return ''
	}
	return rh_name(t, rh_child(t, rh_child(t, node, .opening_element), .name))
}

// component_wrapper is getPragmaComponentWrapper: the outermost of the calls that wrap a function,
// -1 for none.
fn (mut d ReaDetect) component_wrapper(node int) int {
	mut wrapper := -1
	mut at := d.t.nodes[node].parent
	for at >= 0 && d.is_wrapper(at) {
		wrapper = at
		at = d.t.nodes[at].parent
	}
	return wrapper
}

// parent_component is getParentComponent, -1 for none.
fn (mut d ReaDetect) parent_component(node int) int {
	es6 := d.f.parent_es6_component(node)
	if es6 >= 0 {
		return es6
	}
	es5 := d.f.parent_es5_component(node)
	return if es5 >= 0 { es5 } else { d.parent_stateless_component(node) }
}

// parent_stateless_component is getParentStatelessComponent, -1 for none.
fn (mut d ReaDetect) parent_stateless_component(node int) int {
	mut scope := d.f.scope_of(node)
	for scope >= 0 {
		block := d.f.blocks[scope]
		if block >= 0 {
			component := d.stateless_component(block)
			if component >= 0 {
				return component
			}
		}
		scope = d.f.upper(scope)
	}
	return -1
}

// stateless_component is getStatelessComponent: the function when it is a component, or the call
// that wraps it (`React.memo(…)`); -1 for none.
fn (mut d ReaDetect) stateless_component(node int) int {
	if rea_typ(d.t, node) !in [.function_declaration, .function_expression, .arrow_function_expression] {
		return -1
	}
	if known := d.stateless[node] {
		return known
	}
	asked := d.asked_components
	d.asked_components = false
	component := d.find_stateless_component(node)
	if !d.asked_components {
		d.stateless[node] = component
	}
	d.asked_components = d.asked_components || asked
	return component
}

// rea_if_capitalized gives the component of a function with that name.
fn rea_if_capitalized(name string, node int) int {
	return if rea_is_capitalized(name) { node } else { -1 }
}

fn (mut d ReaDetect) find_stateless_component(node int) int {
	t := d.t
	parent := t.nodes[node].parent
	id := rh_child(t, node, .id)
	if rea_typ(t, node) == .function_declaration {
		return if (id < 0 || rea_is_capitalized(rh_name(t, id)))
			&& d.f.returns_jsx_or_null(node, false) {
			node
		} else {
			-1
		}
	}
	left := rh_child(t, parent, .left)
	is_property_assignment := rh_is(t, parent, .assignment_expression)
		&& rh_is(t, left, .member_expression)
	is_module_exports := is_property_assignment
		&& rh_name(t, rh_child(t, left, .object)) == 'module'
		&& rh_name(t, rh_child(t, left, .property)) == 'exports'
	parent_type := rea_typ(t, parent)
	if parent_type == .export_default_declaration {
		return if d.f.is_returning_jsx(node, false) { node } else { -1 }
	}
	returns := d.f.returns_jsx_or_null(node, false)
	if parent_type == .variable_declarator && returns {
		return rea_if_capitalized(rh_name(t, rh_child(t, parent, .id)), node)
	}
	// case: const any = () => { return (props) => null }
	// case: const any = () => (props) => null
	if (parent_type == .return_statement || (parent_type == .arrow_function_expression
		&& t.flag(parent, .expression) or { false })) && !d.f.is_returning_jsx(node, false) {
		return -1
	}
	// case: any = () => { return => null }
	// case: any = () => null
	if parent_type == .assignment_expression && !is_property_assignment && returns {
		return rea_if_capitalized(rh_name(t, left), node)
	}
	grandparent := t.nodes[parent].parent
	// case: any = () => () => null
	if parent_type == .arrow_function_expression && returns {
		if rh_is(t, grandparent, .assignment_expression) {
			return rea_if_capitalized(rh_name(t, rh_child(t, grandparent, .left)), node)
		}
		// case: { any: () => () => null }
		if rh_is(t, grandparent, .property) {
			return rea_if_capitalized(rh_name(t, rh_child(t, grandparent, .key)), node)
		}
	}
	if parent_type == .return_statement {
		// case: any = function() {return function() {return null;};}
		if rea_is_capitalized(rh_name(t, id)) {
			return node
		}
		function := if grandparent >= 0 { t.nodes[grandparent].parent } else { -1 }
		holder := if function >= 0 { t.nodes[function].parent } else { -1 }
		if rh_is(t, holder, .assignment_expression) && returns {
			return rea_if_capitalized(rh_name(t, rh_child(t, holder, .left)), node)
		}
		// case: { any: function() {return function() {return null;};} }
		if rh_is(t, holder, .property) && returns {
			return rea_if_capitalized(rh_name(t, rh_child(t, holder, .key)), node)
		}
	}
	// for case abc = { [someobject.somekey]: props => { ... return not-jsx } }
	if rh_is(t, rh_child(t, parent, .key), .member_expression) && !d.f.is_returning_jsx(node, false)
		&& !rea_returns_only_null(t, node) {
		return -1
	}
	computed := t.flag(parent, .computed) or { false }
	// case: { f() { return ... } }
	// case: { f: () => ... }
	if parent_type == .property && !computed && (t.flag(parent, .method) or { false } || id < 0) {
		return if rea_is_capitalized(rh_name(t, rh_child(t, parent, .key)))
			&& d.f.is_returning_jsx(node, false) {
			node
		} else {
			-1
		}
	}
	// Case like `React.memo(() => <></>)` or `React.forwardRef(...)`
	wrapper := d.component_wrapper(node)
	if wrapper >= 0 && returns {
		return wrapper
	}
	if !returns || !d.is_allowed_position(node) || d.is_parent_not_stateless(node) {
		return -1
	}
	if id >= 0 {
		return rea_if_capitalized(rh_name(t, id), node)
	}
	if is_property_assignment && !is_module_exports
		&& !rea_is_capitalized(rh_name(t, rh_child(t, left, .property))) {
		return -1
	}
	if parent_type == .property && rea_returns_only_null(t, node) {
		return -1
	}
	return node
}

// is_allowed_position is isInAllowedPositionForComponent.
fn (d &ReaDetect) is_allowed_position(node int) bool {
	parent := d.t.nodes[node].parent
	return match rea_typ(d.t, parent) {
		.variable_declarator, .assignment_expression, .property, .return_statement,
		.export_default_declaration, .arrow_function_expression {
			true
		}
		.sequence_expression {
			d.is_allowed_position(parent)
				&& (d.t.list(parent, .expressions) or { []int{} }).last() == node
		}
		else {
			false
		}
	}
}

// is_parent_not_stateless is isParentComponentNotStatelessComponent: the method of an object in
// lower case, with parameters.
fn (d &ReaDetect) is_parent_not_stateless(node int) bool {
	key := rh_child(d.t, d.t.nodes[node].parent, .key)
	if !rh_is(d.t, key, .identifier) {
		return false
	}
	first := rh_name(d.t, key).runes()[0]
	return (first > 0xffff || vue_js_to_lower(first.str()) == first.str())
		&& (d.t.list(node, .params) or { []int{} }).len > 0
}

// related_component is getRelatedComponent: the component of `Component.propTypes`, by the
// references of its variable or by its declaration; none when there is none.
fn (mut d ReaDetect) related_component(node int) ?&ReaComponent {
	t := d.t
	mut path := []string{}
	mut at := node
	for at >= 0 {
		property := rh_child(t, at, .property)
		if rh_is(t, property, .identifier) {
			path << rh_name(t, property)
		}
		object := rh_child(t, at, .object)
		if rh_is(t, object, .identifier) {
			path << rh_name(t, object)
		}
		at = object
	}
	path.reverse_in_place()
	if path.len == 0 {
		return none
	}
	component_name := path[..path.len - 1].join('.')
	v := d.f.variable_named(node, path[0])
	if v < 0 {
		return none
	}
	mut component := -1
	for reference in d.f.tree.variables[v].references {
		mut id := d.f.node_of(d.f.tree.references[reference].identifier)
		if id < 0 {
			continue
		}
		mut parent := t.nodes[id].parent
		if rh_is(t, parent, .member_expression) {
			id = parent
			parent = t.nodes[id].parent
		}
		if d.f.text(id) != component_name {
			continue
		}
		if rea_typ(t, id) == .member_expression {
			component = rh_child(t, parent, .right)
		} else if rh_is(t, parent, .variable_declarator) {
			init := rh_child(t, parent, .init)
			if init >= 0 && rea_typ(t, init) != .identifier {
				component = init
			}
		}
		break
	}
	if component >= 0 {
		return d.add(component, 1)
	}
	for def in d.f.tree.variables[v].defs {
		if def.kind !in [.class_name, .function_name, .variable] {
			continue
		}
		component = d.f.def_node(def)
		init := rh_child(t, component, .init)
		if init >= 0 {
			component = init
		}
		break
	}
	if component < 0 {
		return none
	}
	for name in path[1..] {
		properties := t.list(component, .properties) or { continue }
		for property in properties {
			if rh_name(t, rh_child(t, property, .key)) == name {
				component = property
				break
			}
		}
		component = rh_child(t, component, .value)
		if component < 0 {
			return none
		}
	}
	return d.add(component, 1)
}

// is_hook_name is USE_HOOK_PREFIX_REGEX.
fn rea_is_hook_name(name string) bool {
	return name.len > 3 && name.starts_with('use') && name[3] >= `A` && name[3] <= `Z`
}

// is_react_hook_call is isReactHookCall: a call of one of those hooks, imported from 'react'.
fn (d &ReaDetect) is_react_hook_call(node int, expected []string) bool {
	t := d.t
	if !rh_is(t, node, .call_expression) {
		return false
	}
	callee := rh_child(t, node, .callee)
	property := rh_child(t, callee, .property)
	object := rh_child(t, callee, .object)
	scope := d.f.scope_of(node)
	if d.default_imports.len > 0 {
		react := rh_name(t, rh_child(t, d.default_imports[0], .local))
		if rh_is(t, callee, .member_expression) && rh_is(t, object, .identifier)
			&& rh_name(t, object) == react && rh_is(t, property, .identifier)
			&& rea_is_hook_name(rh_name(t, property)) {
			for reference in d.f.tree.scopes[scope].references {
				ref := d.f.tree.references[reference]
				if ref.name != react {
					continue
				}
				if ref.resolved >= 0
					&& d.f.tree.variables[ref.resolved].defs.any(it.kind != .import_binding) {
					return false
				}
				break
			}
			return rea_expected_hook(t, d.named_imports, rh_name(t, property)) in expected
		}
	}
	name := rh_name(t, callee)
	if d.named_imports.len == 0 || !rh_is(t, callee, .identifier) || !rea_is_hook_name(name) {
		return false
	}
	for reference in d.f.tree.scopes[scope].references {
		ref := d.f.tree.references[reference]
		if !d.named_imports.any(rea_is_hook_name(rh_name(t, rh_child(t, it, .imported)))
			&& rh_name(t, rh_child(t, it, .local)) == ref.name) {
			continue
		}
		if ref.resolved >= 0 {
			for def in d.f.tree.variables[ref.resolved].defs {
				if rh_name(t, d.f.node_of(def.name)) == name && def.kind != .import_binding {
					return false
				}
			}
		}
		return rea_expected_hook(t, d.named_imports, name) in expected
	}
	return false
}

// rea_expected_hook is the hook a local name is imported from, or the name.
fn rea_expected_hook(t &estree.EsTree, imports []int, name string) string {
	mut hook := name
	for specifier in imports {
		imported := rh_name(t, rh_child(t, specifier, .imported))
		if rea_is_hook_name(imported) && rh_name(t, rh_child(t, specifier, .local)) == name {
			hook = imported
		}
	}
	return hook
}

// rea_detected is the detection of the whole file, for the rules that only read it at the end: it is
// made once per file for the rules without customValidators. None when ESLint throws.
fn (mut c Checker) rea_detected(root C.vt_node, abs_path string, custom_validators []string) ?&ReaDetect {
	mut f := c.rea_file(root, abs_path)?
	mut d := f.detected
	if d == unsafe { nil } || custom_validators.len > 0 {
		d = new_rea_detect(f, custom_validators)
		for step in f.t.steps() {
			d.step(step)
		}
		if custom_validators.len == 0 {
			f.detected = d
		}
	}
	return if d.failed { none } else { d }
}

// rea_components is components.list() at the end of the file.
fn (mut c Checker) rea_components(root C.vt_node, abs_path string, custom_validators []string) ?[]&ReaComponent {
	mut d := c.rea_detected(root, abs_path, custom_validators)?
	return d.list()
}
