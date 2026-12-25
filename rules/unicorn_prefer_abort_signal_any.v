module rules

import estree
import time

// Port of the `unicorn/prefer-abort-signal-any` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unevasa_messages = {
	'prefer-abort-signal-any':            'Prefer `AbortSignal.any()` over manually forwarding abort events between signals.'
	'prefer-abort-signal-any/suggestion': 'Replace with `AbortSignal.any()`.'
}

// UnevasaState is a boolean of the original that can be `undefined` too.
enum UnevasaState {
	yes
	no
	undefined
}

// UnevasaBridge are the statements that forward the abort events to the controller.
struct UnevasaBridge {
	abort_references []int
	replacement      string
	statements       []int
}

struct UnevasaListener {
	call          int
	source_signal int
}

// UnevasaRule is what the functions of the rule share.
struct UnevasaRule {
	root C.vt_node
	t    &estree.EsTree = unsafe { nil }
mut:
	types &UnbTypeContext = unsafe { nil }
}

fn (mut c Checker) lint_unicorn_prefer_abort_signal_any(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut r := UnevasaRule{
		root:  root
		t:     t
		types: &UnbTypeContext{
			root:     root
			abs_path: abs_path
			stats:    unsafe { &stats }
		}
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declarator {
			continue
		}
		stats.checked++
		if finding := c.unevasa_declarator(mut r, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevasa_declarator ports createProblem.
fn (mut c Checker) unevasa_declarator(mut r UnevasaRule, tokens &SourceTokens, declarator int) ?Finding {
	t := r.t
	if !c.unevents_is_abort_controller_declarator(r.root, t, declarator) {
		return none
	}
	declaration := t.nodes[declarator].parent
	name := t.string_of(t.node(declarator, .id)?, .name)?
	bridge := c.unevasa_for_of_bridge(mut r, declaration, name) or {
		c.unevasa_direct_bridge(mut r, declaration, name)?
	}
	members := c.unevents_signal_members(r.root, t, declarator, bridge.abort_references)?
	return c.unevents_abort_controller_problem(r.root, t, tokens, UneventsAbortProblem{
		declarator:     declarator
		statements:     bridge.statements
		replacement:    bridge.replacement
		signal_members: members
		message_id:     'prefer-abort-signal-any'
		suggestion_id:  'prefer-abort-signal-any/suggestion'
	})
}

// ---- types

// unevasa_abort_signal_type ports isAbortSignalType.
fn (mut c Checker) unevasa_abort_signal_type(typ TypeResponse, depth int) !UnevasaState {
	if depth > 50 || unc_is_unknown_type(typ) {
		return .undefined
	}
	if unc_is_nullish_type(typ) {
		return .no
	}
	if typ.flags & type_flag_union != 0 {
		mut states := []UnevasaState{}
		for part in c.members_of(typ)! {
			if !unc_is_nullish_type(part) {
				states << c.unevasa_abort_signal_type(part, depth + 1)!
			}
		}
		if states.len == 0 {
			return .no
		}
		if states.all(it == .yes) {
			return .yes
		}
		return if states.all(it == .no) { UnevasaState.no } else { UnevasaState.undefined }
	}
	if typ.flags & type_flag_intersection != 0 {
		mut states := []UnevasaState{}
		for part in c.members_of(typ)! {
			states << c.unevasa_abort_signal_type(part, depth + 1)!
		}
		if states.any(it == .yes) {
			return .yes
		}
		return if states.all(it == .no) { UnevasaState.no } else { UnevasaState.undefined }
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unevasa_abort_signal_type(constraint, depth + 1)
	}
	symbol := c.unb_type_symbol(typ)!
	if c.unc_is_default_library_symbol(symbol)! {
		return if symbol.name == 'AbortSignal' { UnevasaState.yes } else { UnevasaState.no }
	}
	mut states := []UnevasaState{}
	for base in c.unb_ts_base_types(typ)! {
		states << c.unevasa_abort_signal_type(base, depth + 1)!
	}
	if states.any(it == .yes) {
		return .yes
	}
	return if states.len > 0 && states.all(it == .no) {
		UnevasaState.no
	} else {
		UnevasaState.undefined
	}
}

// unevasa_is_readonly_array_type ports isReadonlyArrayType.
fn (mut c Checker) unevasa_is_readonly_array_type(typ TypeResponse, mut seen map[int]bool) !bool {
	if typ.is_null() || unc_is_unknown_type(typ) || unc_is_nullish_type(typ) || typ.id in seen {
		return false
	}
	seen[typ.id] = true
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		for part in c.members_of(typ)! {
			if c.unevasa_is_readonly_array_type(part, mut seen)! {
				return true
			}
		}
		return false
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unevasa_is_readonly_array_type(constraint, mut seen)
	}
	symbol := c.unb_type_symbol(typ)!
	if !symbol.is_null() && symbol.name == 'ReadonlyArray'
		&& c.unc_is_default_library_symbol(symbol)! {
		return true
	}
	text := c.type_string(typ)!
	if text.starts_with('readonly ') || text.starts_with('ReadonlyArray<') {
		return true
	}
	for base in c.unb_ts_base_types(typ)! {
		if c.unevasa_is_readonly_array_type(base, mut seen)! {
			return true
		}
	}
	return false
}

// ---- sources

// unevasa_is_static_call ports isAbortSignalStaticCall.
fn unevasa_is_static_call(t &estree.EsTree, node int, properties []string) bool {
	return un_is_call(t, node, optional: false)
		&& un_is_member(t, t.node(node, .callee) or { -1 },
		objects:    ['AbortSignal']
		properties: properties
		computed:   false
		optional:   false
	)
}

// unevasa_is_controller_signal ports isControllerSignal.
fn unevasa_is_controller_signal(t &estree.EsTree, from int, controller_name string) bool {
	node := un_unwrap_ts_expression(t, from)
	if !un_is_member(t, node, properties: ['signal'], computed: false, optional: false) {
		return false
	}
	object := t.node(node, .object) or { return false }
	return t.typ(object) == .identifier
		&& (t.string_of(object, .name) or { '' }) == controller_name
}

// unevasa_constant_initializer ports getConstantInitializer, -1 for none.
fn (mut c Checker) unevasa_constant_initializer(r &UnevasaRule, node int) int {
	return c.un_const_initializer(r.root, r.t, un_unwrap_ts_expression(r.t, node)) or { -1 }
}

// unevasa_is_possibly_mutated ports isPossiblyMutatedConstantArray: the constant is used between its
// initializer and the node.
fn (mut c Checker) unevasa_is_possibly_mutated(r &UnevasaRule, from int) bool {
	t := r.t
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) != .identifier {
		return false
	}
	v := c.unb_find_variable(r.root, t, node)
	if v < 0 {
		return false
	}
	tree := c.scope_tree(r.root)
	variable := tree.variables[v]
	if variable.defs.len != 1 || variable.defs[0].kind != .variable
		|| variable.defs[0].parent_kind != 'const' {
		return false
	}
	init := c.es_index_of(t, variable.defs[0].init or { return false }) or { return false }
	initializer_end, node_start := t.nodes[init].end, t.nodes[node].start
	for index in variable.references {
		reference := tree.references[index]
		if reference.init {
			continue
		}
		identifier := c.un_reference_node(t, reference.identifier) or { continue }
		start := t.nodes[identifier].start
		if identifier != node && start > initializer_end && start < node_start {
			return true
		}
	}
	return false
}

fn (mut c Checker) unevasa_is_array(mut r UnevasaRule, node int) bool {
	return c.unb_is_target(r.t, node, unb_array_options(), mut r.types)
}

// unevasa_is_array_static_call ports isArrayStaticCall.
fn (mut c Checker) unevasa_is_array_static_call(r &UnevasaRule, node int, property string) bool {
	t := r.t
	if !un_is_call(t, node, optional: false) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	return un_is_member(t, callee,
		objects:    ['Array']
		properties: [property]
		computed:   false
		optional:   false
	) && c.unb_is_global_identifier(r.root, t, t.node(callee, .object) or { return false })
}

// unevasa_is_array_constructor ports isArrayConstructorExpression.
fn (mut c Checker) unevasa_is_array_constructor(r &UnevasaRule, node int) bool {
	t := r.t
	return (un_is_call(t, node, names: ['Array'], optional: false)
		|| un_is_new(t, node, names: ['Array']))
		&& c.unb_is_global_identifier(r.root, t, t.node(node, .callee) or { return false })
}

// unevasa_has_unsupported_source ports hasUnsupportedSignalSource: the source can contain the
// controller's own signal or an already aborted signal. A source that cannot be resolved counts as
// one.
fn (mut c Checker) unevasa_has_unsupported_source(mut r UnevasaRule, from int, controller_name string, mut seen map[int]bool) bool {
	t := r.t
	node := un_unwrap_ts_expression(t, from)
	if node in seen {
		return false
	}
	seen[node] = true
	if t.typ(node) == .spread_element {
		return true
	}
	if t.typ(node) == .array_expression {
		return c.unevasa_any_unsupported(mut r, t.list(node, .elements) or { []int{} },
			controller_name, mut seen)
	}
	arguments := t.list(node, .arguments) or { []int{} }
	if c.unevasa_is_array_static_call(r, node, 'of') || c.unevasa_is_array_constructor(r, node) {
		return c.unevasa_any_unsupported(mut r, arguments, controller_name, mut seen)
	}
	if c.unevasa_is_array_static_call(r, node, 'from') {
		if arguments.len != 1 || t.typ(arguments[0]) == .spread_element {
			return true
		}
		source := arguments[0]
		initializer := c.unevasa_constant_initializer(r, source)
		if initializer >= 0 {
			if !c.unevasa_is_array(mut r, initializer) || c.unevasa_is_possibly_mutated(r, source) {
				return true
			}
			return c.unevasa_has_unsupported_source(mut r, initializer, controller_name, mut seen)
		}
		unwrapped := un_unwrap_ts_expression(t, source)
		return t.typ(unwrapped) != .array_expression
			|| c.unevasa_has_unsupported_source(mut r, unwrapped, controller_name, mut seen)
	}
	if unevasa_is_static_call(t, node, ['any']) {
		return arguments.len > 0
			&& c.unevasa_has_unsupported_source(mut r, arguments[0], controller_name, mut seen)
	}
	initializer := c.unevasa_constant_initializer(r, node)
	if initializer >= 0 {
		if c.unevasa_is_array(mut r, initializer) && c.unevasa_is_possibly_mutated(r, node) {
			return true
		}
		return c.unevasa_has_unsupported_source(mut r, initializer, controller_name, mut seen)
	}
	return unevasa_is_controller_signal(t, node, controller_name)
		|| unevasa_is_static_call(t, un_unwrap_ts_expression(t, node), ['abort'])
}

fn (mut c Checker) unevasa_any_unsupported(mut r UnevasaRule, elements []int, controller_name string, mut seen map[int]bool) bool {
	for element in elements {
		if element >= 0
			&& c.unevasa_has_unsupported_source(mut r, element, controller_name, mut seen) {
			return true
		}
	}
	return false
}

// unevasa_is_signal_like ports isSignalLikeExpression of an identifier.
fn (mut c Checker) unevasa_is_signal_like(mut r UnevasaRule, node int) bool {
	mut state := UnevasaState.undefined
	if typ := c.unb_type_of(r.t, node, r.types.abs_path, mut r.types.stats) {
		state = c.unevasa_abort_signal_type(typ, 0) or { UnevasaState.undefined }
	}
	if state != .undefined {
		return state == .yes
	}
	name := r.t.string_of(node, .name) or { return false }
	return !c.scope_setup.type_information && (name == 'signal' || name.ends_with('Signal'))
}

// unevasa_is_direct_source ports isDirectBridgeSource.
fn (mut c Checker) unevasa_is_direct_source(mut r UnevasaRule, from int) bool {
	t := r.t
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .identifier {
		return c.unevasa_is_signal_like(mut r, node)
	}
	return unevasa_is_static_call(t, node, ['any', 'timeout'])
		&& (t.list(node, .arguments) or { []int{} }).all(t.typ(it) != .spread_element
		&& !un_has_side_effect(t, it))
}

// unevasa_known_array_from_source ports getKnownArrayFromSource: the array of `Array.from(array)`,
// -1 for none.
fn (mut c Checker) unevasa_known_array_from_source(mut r UnevasaRule, node int) int {
	t := r.t
	if !c.unevasa_is_array_static_call(r, node, 'from') {
		return -1
	}
	arguments := t.list(node, .arguments) or { []int{} }
	if arguments.len != 1 || t.typ(arguments[0]) == .spread_element {
		return -1
	}
	unwrapped := un_unwrap_ts_expression(t, arguments[0])
	if t.typ(unwrapped) == .array_expression {
		return unwrapped
	}
	initializer := c.unevasa_constant_initializer(r, arguments[0])
	if initializer >= 0 && c.unevasa_is_array(mut r, initializer)
		&& !c.unevasa_is_possibly_mutated(r, arguments[0]) {
		return initializer
	}
	return -1
}

// unevasa_known_array_elements ports getKnownArrayElements.
fn (mut c Checker) unevasa_known_array_elements(mut r UnevasaRule, from int, mut seen map[int]bool) ?[]int {
	t := r.t
	node := un_unwrap_ts_expression(t, from)
	if node in seen {
		return none
	}
	seen[node] = true
	// Spread elements never get here, unevasa_has_unsupported_source already rejects them.
	if t.typ(node) == .array_expression {
		elements := t.list(node, .elements) or { []int{} }
		if elements.any(it < 0) {
			return none
		}
		return elements
	}
	if c.unevasa_is_array_static_call(r, node, 'of') || c.unevasa_is_array_constructor(r, node) {
		return t.list(node, .arguments) or { []int{} }
	}
	source := c.unevasa_known_array_from_source(mut r, node)
	if source >= 0 {
		return c.unevasa_known_array_elements(mut r, source, mut seen)
	}
	initializer := c.unevasa_constant_initializer(r, node)
	if initializer >= 0 && c.unevasa_is_array(mut r, initializer)
		&& !c.unevasa_is_possibly_mutated(r, node) {
		return c.unevasa_known_array_elements(mut r, initializer, mut seen)
	}
	return none
}

// unevasa_is_allowed_composition ports isAllowedArrayCompositionSource.
fn (mut c Checker) unevasa_is_allowed_composition(mut r UnevasaRule, node int) bool {
	mut seen := map[int]bool{}
	elements := c.unevasa_known_array_elements(mut r, node, mut seen) or { return true }
	if elements.len < 2 {
		return false
	}
	for element in elements {
		if !c.unevasa_is_direct_source(mut r, element) {
			return false
		}
	}
	return true
}

// unevasa_is_allowed_for_of_source ports isAllowedForOfArraySource.
fn (mut c Checker) unevasa_is_allowed_for_of_source(mut r UnevasaRule, from int, mut seen map[int]bool) bool {
	t := r.t
	node := un_unwrap_ts_expression(t, from)
	if node in seen {
		return false
	}
	seen[node] = true
	if t.typ(node) in [.identifier, .array_expression]
		|| c.unevasa_is_array_static_call(r, node, 'of')
		|| c.unevasa_is_array_constructor(r, node) {
		return true
	}
	source := c.unevasa_known_array_from_source(mut r, node)
	return source >= 0 && c.unevasa_is_allowed_for_of_source(mut r, source, mut seen)
}

// ---- type annotations

// unevasa_type_name ports getTypeName, '' for one without a name (`this`).
fn unevasa_type_name(t &estree.EsTree, reference int) string {
	type_name := t.node(reference, .type_name) or { return '' }
	if t.typ(type_name) == .ts_qualified_name {
		return t.string_of(t.node(type_name, .right) or { return '' }, .name) or { '' }
	}
	return t.string_of(type_name, .name) or { '' }
}

// unevasa_alias_annotation is the type annotation of the type alias that the first definition of a
// variable is, -1 for another definition.
fn (mut c Checker) unevasa_alias_annotation(r &UnevasaRule, v int) int {
	variable := c.scope_tree(r.root).variables[v]
	if variable.defs.len == 0 || variable.defs[0].kind != .type_definition {
		return -1
	}
	alias := c.es_index_of(r.t, variable.defs[0].node) or { return -1 }
	if r.t.typ(alias) != .ts_type_alias_declaration {
		return -1
	}
	return r.t.node(alias, .type_annotation) or { -1 }
}

// unevasa_type_variable is the variable of the name of a TSTypeReference that is an identifier.
fn (mut c Checker) unevasa_type_variable(r &UnevasaRule, reference int) int {
	return c.unb_find_variable(r.root, r.t, r.t.node(reference, .type_name) or { return -1 })
}

// unevasa_is_abort_signal_annotation ports isAbortSignalTypeAnnotation.
fn (mut c Checker) unevasa_is_abort_signal_annotation(r &UnevasaRule, annotation int, mut visited map[int]bool) bool {
	t := r.t
	if !un_is_type(t, annotation, .ts_type_reference) {
		return false
	}
	name := unevasa_type_name(t, annotation)
	if name == 'AbortSignal' {
		return true
	}
	if name == '' || !un_is_type(t, t.node(annotation, .type_name) or { -1 }, .identifier) {
		return false
	}
	v := c.unevasa_type_variable(r, annotation)
	if v < 0 || visited[v] {
		return false
	}
	visited[v] = true
	alias := c.unevasa_alias_annotation(r, v)
	is_abort_signal := alias >= 0 && c.unevasa_is_abort_signal_annotation(r, alias, mut visited)
	visited.delete(v)
	return is_abort_signal
}

fn unevasa_state(value bool) UnevasaState {
	return if value { UnevasaState.yes } else { UnevasaState.no }
}

// unevasa_array_annotation_state ports getAbortSignalArrayTypeAnnotationState.
fn (mut c Checker) unevasa_array_annotation_state(r &UnevasaRule, from int, mut visited map[int]bool) UnevasaState {
	t := r.t
	mut annotation := from
	if un_is_type(t, annotation, .ts_type_annotation) {
		annotation = t.node(annotation, .type_annotation) or { -1 }
	}
	if annotation < 0 {
		return .undefined
	}
	match t.typ(annotation) {
		.ts_type_operator {
			if (t.string_of(annotation, .operator) or { '' }) != 'readonly' {
				return .undefined
			}
			return c.unevasa_array_annotation_state(r, t.node(annotation, .type_annotation) or {
				return .undefined
			}, mut visited)
		}
		.ts_array_type {
			return unevasa_state(c.unevasa_is_abort_signal_annotation(r, t.node(annotation,
				.element_type) or { -1 }, mut visited))
		}
		.ts_tuple_type {
			types := t.list(annotation, .element_types) or { []int{} }
			for typ in types {
				element := if t.typ(typ) == .ts_named_tuple_member {
					t.node(typ, .element_type) or { -1 }
				} else {
					typ
				}
				if !c.unevasa_is_abort_signal_annotation(r, element, mut visited) {
					return .no
				}
			}
			return unevasa_state(types.len > 0)
		}
		.ts_type_reference {}
		else {
			return .undefined
		}
	}
	name := unevasa_type_name(t, annotation)
	if name in ['Array', 'ReadonlyArray'] {
		if type_arguments := t.node(annotation, .type_arguments) {
			params := t.list(type_arguments, .params) or { []int{} }
			if params.len == 1 {
				return unevasa_state(c.unevasa_is_abort_signal_annotation(r, params[0], mut
					visited))
			}
		}
	}
	if name == '' || !un_is_type(t, t.node(annotation, .type_name) or { -1 }, .identifier) {
		return .no
	}
	v := c.unevasa_type_variable(r, annotation)
	if v < 0 || visited[v] {
		return .undefined
	}
	visited[v] = true
	alias := c.unevasa_alias_annotation(r, v)
	mut state := UnevasaState.undefined
	if alias >= 0 {
		state = c.unevasa_array_annotation_state(r, alias, mut visited)
	}
	visited.delete(v)
	return state
}

// unevasa_is_readonly_annotation ports isReadonlyArrayTypeAnnotation.
fn (mut c Checker) unevasa_is_readonly_annotation(r &UnevasaRule, from int, mut visited map[int]bool) bool {
	t := r.t
	mut annotation := from
	if un_is_type(t, annotation, .ts_type_annotation) {
		annotation = t.node(annotation, .type_annotation) or { -1 }
	}
	if un_is_type(t, annotation, .ts_type_operator) {
		operand := t.node(annotation, .type_annotation) or { -1 }
		return (t.string_of(annotation, .operator) or { '' }) == 'readonly'
			&& (un_is_type(t, operand, .ts_array_type) || un_is_type(t, operand, .ts_tuple_type))
	}
	if !un_is_type(t, annotation, .ts_type_reference) {
		return false
	}
	if unevasa_type_name(t, annotation) == 'ReadonlyArray' {
		return true
	}
	if !un_is_type(t, t.node(annotation, .type_name) or { -1 }, .identifier) {
		return false
	}
	v := c.unevasa_type_variable(r, annotation)
	if v < 0 || visited[v] {
		return false
	}
	visited[v] = true
	alias := c.unevasa_alias_annotation(r, v)
	return alias >= 0 && c.unevasa_is_readonly_annotation(r, alias, mut visited)
}

// unevasa_is_wrapper tells whether the node is one of typeScriptArrayTypeExpressionWrappers.
fn unevasa_is_wrapper(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.ts_as_expression, .ts_type_assertion, .ts_satisfies_expression]
}

// unevasa_definition is the annotation of the name of the first definition of an identifier's
// variable, and the initializer of its declarator (-1 for none).
fn (mut c Checker) unevasa_definition(r &UnevasaRule, node int) (int, int) {
	t := r.t
	v := c.unb_find_variable(r.root, t, node)
	if v < 0 {
		return -1, -1
	}
	variable := c.scope_tree(r.root).variables[v]
	if variable.defs.len == 0 {
		return -1, -1
	}
	def := variable.defs[0]
	mut annotation := -1
	if name := c.es_index_of(t, def.name) {
		annotation = t.node(name, .type_annotation) or { -1 }
	}
	mut init := -1
	if def.kind == .variable {
		if initializer := def.init {
			init = c.es_index_of(t, initializer) or { -1 }
		}
	}
	return annotation, init
}

// unevasa_needs_copy ports needsArrayCopyForAbortSignalAny.
fn (mut c Checker) unevasa_needs_copy(mut r UnevasaRule, from int, mut seen map[int]bool) bool {
	t := r.t
	if from in seen {
		return false
	}
	seen[from] = true
	if unevasa_is_wrapper(t, from) {
		annotation := t.node(from, .type_annotation) or { -1 }
		if un_is_type(t, annotation, .ts_type_reference)
			&& unevasa_type_name(t, annotation) == 'const' {
			return true
		}
		mut visited := map[int]bool{}
		return c.unevasa_is_readonly_annotation(r, annotation, mut visited)
			|| c.unevasa_needs_copy(mut r, t.node(from, .expression) or { return false }, mut seen)
	}
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) != .identifier {
		return false
	}
	annotation, init := c.unevasa_definition(r, node)
	if annotation >= 0 {
		mut visited := map[int]bool{}
		if c.unevasa_is_readonly_annotation(r, annotation, mut visited) {
			return true
		}
	}
	if init >= 0 && c.unevasa_needs_copy(mut r, init, mut seen) {
		return true
	}
	typ := c.unb_type_of(t, node, r.types.abs_path, mut r.types.stats) or { return false }
	mut types_seen := map[int]bool{}
	return c.unevasa_is_readonly_array_type(typ, mut types_seen) or { false }
}

// unevasa_is_for_of_array ports isForOfArray.
fn (mut c Checker) unevasa_is_for_of_array(mut r UnevasaRule, from int, mut seen map[int]bool) bool {
	t := r.t
	if from in seen {
		return false
	}
	seen[from] = true
	if unevasa_is_wrapper(t, from) {
		mut visited := map[int]bool{}
		state := c.unevasa_array_annotation_state(r, t.node(from, .type_annotation) or { -1 }, mut
			visited)
		if state != .undefined {
			return state == .yes
		}
		return c.unevasa_is_for_of_array(mut r, t.node(from, .expression) or { return false }, mut
			seen)
	}
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .identifier {
		annotation, init := c.unevasa_definition(r, node)
		if annotation >= 0 {
			mut visited := map[int]bool{}
			state := c.unevasa_array_annotation_state(r, annotation, mut visited)
			if state != .undefined {
				return state == .yes
			}
		}
		if init >= 0 && c.unevasa_is_for_of_array(mut r, init, mut seen) {
			return true
		}
	}
	return c.unevasa_is_array(mut r, node)
}

// unevasa_argument_text ports getAbortSignalAnyArgumentText.
fn (mut c Checker) unevasa_argument_text(mut r UnevasaRule, node int) string {
	mut seen := map[int]bool{}
	text := c.un_text(r.t, node)
	if !c.unevasa_needs_copy(mut r, node, mut seen) {
		return text
	}
	unwrapped := un_unwrap_ts_expression(r.t, node)
	if r.t.typ(unwrapped) == .array_expression {
		return c.un_text(r.t, unwrapped)
	}
	return if unwrapped == node { '[...${text}]' } else { '[...(${text})]' }
}

// ---- listeners

// unevasa_is_allowed_options ports isAllowedListenerOptions, -1 for no options.
fn unevasa_is_allowed_options(t &estree.EsTree, from int) bool {
	if from < 0 {
		return true
	}
	node := un_unwrap_ts_expression(t, from)
	if unevasa_is_boolean(t, node) {
		return true
	}
	if t.typ(node) != .object_expression {
		return false
	}
	for property in t.list(node, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.flag(property, .computed) or { false })
			|| (t.string_of(property, .kind) or { '' }) != 'init'
			|| (t.flag(property, .method) or { false })
			|| (t.flag(property, .shorthand) or { false })
			|| !unevasa_is_boolean(t, t.node(property, .value) or { return false }) {
			return false
		}
		key := t.node(property, .key) or { return false }
		name := if t.typ(key) == .identifier {
			t.string_of(key, .name) or { '' }
		} else {
			t.string_of(key, .value) or { '' }
		}
		if name !in ['capture', 'once', 'passive'] {
			return false
		}
	}
	return true
}

fn unevasa_is_boolean(t &estree.EsTree, node int) bool {
	if t.typ(node) != .literal {
		return false
	}
	value := t.get(node, .value) or { return false }
	return value is bool
}

// unevasa_listener ports getAbortEventListenerCall: the `source.addEventListener('abort', …)` a
// statement is.
fn unevasa_listener(t &estree.EsTree, statement int) ?UnevasaListener {
	if !un_is_type(t, statement, .expression_statement) {
		return none
	}
	call := t.node(statement, .expression)?
	if !un_is_call(t, call, minimum_arguments: 2, maximum_arguments: 3, optional: false) {
		return none
	}
	callee := t.node(call, .callee)?
	if !un_is_member(t, callee,
		properties: ['addEventListener']
		computed:   false
		optional:   false
	) {
		return none
	}
	arguments := t.list(call, .arguments)?
	if (un_static_string_value(t, un_unwrap_ts_expression(t, arguments[0])) or { '' }) != 'abort'
		|| !unevasa_is_allowed_options(t, if arguments.len > 2 { arguments[2] } else { -1 }) {
		return none
	}
	return UnevasaListener{
		call:          call
		source_signal: t.node(callee, .object)?
	}
}

// unevasa_direct_bridge ports getDirectBridge: two or more listeners after the declaration.
fn (mut c Checker) unevasa_direct_bridge(mut r UnevasaRule, declaration int, controller_name string) ?UnevasaBridge {
	t := r.t
	mut statements := []int{}
	mut sources := []string{}
	mut abort_references := []int{}
	mut statement := unevents_next_statement(t, declaration)
	for statement >= 0 {
		listener := unevasa_listener(t, statement) or { break }
		mut seen := map[int]bool{}
		if c.unevasa_has_unsupported_source(mut r, listener.source_signal, controller_name, mut
			seen) || !c.unevasa_is_direct_source(mut r, listener.source_signal) {
			break
		}
		callback := (t.list(listener.call, .arguments)?)[1]
		reference := c.unevents_abort_reference(r.root, t, callback, controller_name,
			listener.source_signal)
		if reference < 0 {
			break
		}
		statements << statement
		sources << c.un_text(t, listener.source_signal)
		abort_references << reference
		statement = unevents_next_statement(t, statement)
	}
	if statements.len < 2 {
		return none
	}
	return UnevasaBridge{
		abort_references: abort_references
		replacement:      'AbortSignal.any([${sources.join(', ')}])'
		statements:       statements
	}
}

// unevasa_for_of_bridge ports getForOfBridge: a `for (const signal of signals)` after the declaration.
fn (mut c Checker) unevasa_for_of_bridge(mut r UnevasaRule, declaration int, controller_name string) ?UnevasaBridge {
	t := r.t
	statement := unevents_next_statement(t, declaration)
	if !un_is_type(t, statement, .for_of_statement) || (t.flag(statement, .await_) or { false }) {
		return none
	}
	right := t.node(statement, .right)?
	mut seen := map[int]bool{}
	if !c.unevasa_is_allowed_for_of_source(mut r, right, mut seen)
		|| c.unevasa_is_possibly_mutated(r, right) {
		return none
	}
	seen = map[int]bool{}
	if c.unevasa_has_unsupported_source(mut r, right, controller_name, mut seen) {
		return none
	}
	seen = map[int]bool{}
	if !c.unevasa_is_for_of_array(mut r, right, mut seen)
		|| !c.unevasa_is_allowed_composition(mut r, right) {
		return none
	}
	// getForOfVariable
	left := t.node(statement, .left)?
	if t.typ(left) != .variable_declaration || (t.string_of(left, .kind) or { '' }) != 'const' {
		return none
	}
	declarations := t.list(left, .declarations)?
	if declarations.len == 0 {
		return none
	}
	signal := t.node(declarations[0], .id)?
	if t.typ(signal) != .identifier || !c.unevasa_is_signal_like(mut r, signal) {
		return none
	}
	listener := unevasa_listener(t, un_single_statement(t, t.node(statement, .body)?))?
	if !c.un_is_same_reference(t, un_unwrap_ts_expression(t, listener.source_signal), signal) {
		return none
	}
	callback := (t.list(listener.call, .arguments)?)[1]
	reference := c.unevents_abort_reference(r.root, t, callback, controller_name, signal)
	if reference < 0 {
		return none
	}
	return UnevasaBridge{
		abort_references: [reference]
		replacement:      'AbortSignal.any(${c.unevasa_argument_text(mut r, right)})'
		statements:       [statement]
	}
}
