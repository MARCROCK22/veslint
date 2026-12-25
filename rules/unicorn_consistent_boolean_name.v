module rules

import estree
import json2
import time
import tsgo { SignatureResponse, TypeResponse }

// Port of the `unicorn/consistent-boolean-name` rule of eslint-plugin-unicorn 81.0.2, with its options,
// its fix and its suggestions, and utils/get-boolean-wrapper-variable-state.js. The names of variables,
// parameters and functions (and of the members, with `checkMethods` and `checkFields`) whose value is
// a boolean start with one of the prefixes, and the names with one of them are of booleans.

const uncbn_messages = {
	'consistent-boolean-name': 'Boolean name `{{name}}` should start with {{prefixes}}.'
	'non-boolean-prefix':      '`{{name}}` starts with `{{prefix}}`, so it should be boolean.'
	'rename':                  'Rename to `{{replacement}}`.'
}

const uncbn_default_prefixes = ['is', 'are', 'has', 'have', 'can', 'should', 'was', 'were', 'does',
	'did', 'will', 'requires']

// The three states of a value or a type (as unb_combine_boolean_states has them).
const uncbn_boolean = 'boolean'
const uncbn_non_boolean = 'non-boolean'
const uncbn_unknown = 'unknown'

const uncbn_nullish_annotations = [estree.NodeType.ts_null_keyword, .ts_undefined_keyword]

const uncbn_unknown_annotations = [estree.NodeType.ts_any_keyword, .ts_never_keyword,
	.ts_unknown_keyword, .ts_conditional_type]

const uncbn_promise_names = ['Promise', 'PromiseLike']

const uncbn_non_boolean_expressions = [estree.NodeType.array_expression, .binary_expression,
	.object_expression, .class_expression, .new_expression, .template_literal, .unary_expression,
	.update_expression]

const uncbn_ts_wrappers = [estree.NodeType.ts_as_expression, .ts_type_assertion,
	.ts_satisfies_expression]

const uncbn_method_definitions = [estree.NodeType.method_definition, .ts_abstract_method_definition]

const uncbn_signatures = [estree.NodeType.ts_method_signature, .ts_property_signature]

// The nodes that have parameters: what `definition.node` of a parameter is.
const uncbn_parameter_owners = [estree.NodeType.arrow_function_expression, .function_declaration,
	.function_expression, .ts_declare_function, .ts_empty_body_function_expression, .ts_function_type,
	.ts_constructor_type, .ts_method_signature, .ts_call_signature_declaration,
	.ts_construct_signature_declaration]

// Where the stack of veslint is safe with nested expressions and constants.
const uncbn_max_depth = 200

// ObjectFlags.Mapped of TypeScript.
const uncbn_object_flag_mapped = u32(32)

// ---- options

enum UncbnMode {
	always
	prohibit
	never
}

struct UncbnOptions {
	variables UncbnMode
	arguments UncbnMode
	functions UncbnMode
	methods   UncbnMode
	fields    UncbnMode
	prefixes  []string
	wrappers  map[string]string
	options   OptionObject
}

fn uncbn_mode(o OptionObject, key string, missing UncbnMode) !UncbnMode {
	text := unnames_text(o, key, '')!
	return match text {
		'' { missing }
		'always' { UncbnMode.always }
		'prohibit' { UncbnMode.prohibit }
		'never' { UncbnMode.never }
		else { error('option `${key}` of `${o.rule}` must be "always", "prohibit" or "never"') }
	}
}

fn uncbn_options(options []json2.Any) !UncbnOptions {
	o := option_object(unicorn_consistent_boolean_name, options, ['checkVariables', 'checkArguments',
		'checkFunctions', 'checkMethods', 'checkFields', 'checkProperties', 'prefixes', 'wrappers',
		'ignore'])!
	if 'checkProperties' in o.values {
		return error('`checkProperties` was removed. Use `checkMethods` and `checkFields` instead.')
	}
	given := unnames_object(o, 'prefixes')!
	mut prefixes := []string{}
	for prefix in uncbn_default_prefixes {
		enabled := given[prefix] or { json2.Any(true) }
		if enabled.bool() {
			prefixes << prefix
		}
	}
	for prefix, enabled in given {
		if prefix !in uncbn_default_prefixes && enabled.bool() {
			prefixes << prefix
		}
	}
	mut wrappers := map[string]string{}
	for name, member in unnames_object(o, 'wrappers')! {
		wrappers[name] = member.str()
	}
	return UncbnOptions{
		variables: uncbn_mode(o, 'checkVariables', .always)!
		arguments: uncbn_mode(o, 'checkArguments', .always)!
		functions: uncbn_mode(o, 'checkFunctions', .always)!
		methods:   uncbn_mode(o, 'checkMethods', .never)!
		fields:    uncbn_mode(o, 'checkFields', .never)!
		prefixes:  prefixes
		wrappers:  wrappers
		options:   o
	}
}

// ---- names

fn uncbn_strip_underscores(name string) string {
	return name.trim_left('_')
}

// uncbn_is_screaming_case ports isScreamingCase: `/^[A-Z][\dA-Z_]*$/` without the first underscores.
fn uncbn_is_screaming_case(name string) bool {
	text := uncbn_strip_underscores(name)
	return text != '' && text[0].is_capital()
		&& text.bytes().all(it.is_capital() || it.is_digit() || it == `_`)
}

fn uncbn_has_react_reference_suffix(name string) bool {
	text := uncbn_strip_underscores(name)
	return text.ends_with('Ref') || text.ends_with('Reference')
}

// uncbn_prefix ports getBooleanPrefix.
fn uncbn_prefix(full string, prefixes []string) string {
	name := uncbn_strip_underscores(full)
	for prefix in prefixes {
		if name.starts_with(prefix.to_upper() + '_') {
			return prefix
		}
		if name.len > prefix.len && name.starts_with(prefix) {
			next := name[prefix.len]
			if next.is_digit() || next.is_capital() || next == `_` {
				return prefix
			}
		}
	}
	return ''
}

// uncbn_replacement ports getReplacementName.
fn uncbn_replacement(name string, prefix string) string {
	rest := uncbn_strip_underscores(name)
	underscores := name[..name.len - rest.len]
	return if unnames_is_upper_case(rest) {
		'${underscores}${prefix.to_upper()}_${rest}'
	} else {
		underscores + prefix + unnames_upper_first(rest)
	}
}

// uncbn_hook_replacement ports getReactHookReplacementName: `checked` is the name the prefix is looked
// for in, another one than the name of the variable for a React hook.
fn uncbn_hook_replacement(name string, checked string, prefix string) string {
	if name == checked {
		return uncbn_replacement(name, prefix)
	}
	hook := if uncbn_is_screaming_case(checked) {
		uncbn_replacement(checked, prefix)
	} else {
		prefix + unnames_upper_first(checked)
	}
	return 'use' + unnames_upper_first(hook)
}

fn uncbn_format_prefixes(prefixes []string) string {
	return prefixes.map('`' + it + '`').join(', ')
}

// ---- the context

// UncbnClone is a copy of a type node (`{...node, types}`), which resolveTypeParameterType makes with
// the type arguments of the references in place of the type parameters. It has the range of the node it
// copies, and no node of TypeScript.
struct UncbnClone {
	origin     int
	annotation int = -1
	types      []int
	arguments  []int
}

// UncbnContext is what the functions of the rule share: the ESTree, the clones of its type nodes
// (their index is that of the nodes and then that of `clones`) and what was asked of a node already.
@[heap]
struct UncbnContext {
	t        &estree.EsTree = unsafe { nil }
	root     C.vt_node
	typed    bool // parserServices.program exists
	prefixes []string
	wrappers map[string]string
	ignore   []UncRegexp
mut:
	types    UnbTypeContext
	clones   []UncbnClone
	depth    int
	returned map[int]string
	asked    map[int]TypeResponse
}

// has_type: the type node exists and has the type.
fn (x &UncbnContext) has_type(node int, typ estree.NodeType) bool {
	return node >= 0 && x.t.typ(x.origin(node)) == typ
}

fn (x &UncbnContext) origin(node int) int {
	return if node >= x.t.nodes.len { x.clones[node - x.t.nodes.len].origin } else { node }
}

fn (x &UncbnContext) annotation(node int) int {
	if node >= x.t.nodes.len {
		clone := x.clones[node - x.t.nodes.len]
		if clone.annotation >= 0 {
			return clone.annotation
		}
	}
	return unnames_child(x.t, x.origin(node), .type_annotation)
}

fn (x &UncbnContext) types_of(node int) []int {
	if node >= x.t.nodes.len {
		clone := x.clones[node - x.t.nodes.len]
		if clone.types.len > 0 {
			return clone.types
		}
	}
	return x.t.list(x.origin(node), .types) or { []int{} }
}

// arguments ports getTypeArguments.
fn (x &UncbnContext) arguments(node int) ?[]int {
	if node >= x.t.nodes.len {
		clone := x.clones[node - x.t.nodes.len]
		if clone.arguments.len > 0 {
			return clone.arguments
		}
	}
	return x.t.list(x.t.node(x.origin(node), .type_arguments)?, .params)
}

// name is getTypeName(node.typeName): '' when the node is no type reference.
fn (x &UncbnContext) name(node int) string {
	if !x.has_type(node, .ts_type_reference) {
		return ''
	}
	return unb_type_name(x.t, unnames_child(x.t, x.origin(node), .type_name)) or { '' }
}

fn (mut x UncbnContext) add_clone(clone UncbnClone) int {
	x.clones << clone
	return x.t.nodes.len + x.clones.len - 1
}

// children are the child nodes of a type node, without the node that holds the type arguments of a clone.
fn (x &UncbnContext) children(node int) []int {
	if node < x.t.nodes.len {
		return x.t.children(node)
	}
	if x.has_type(node, .ts_type_annotation) {
		return [x.annotation(node)]
	}
	if x.has_type(node, .ts_type_reference) {
		return x.arguments(node) or { []int{} }
	}
	return x.types_of(node)
}

// UncbnVisited are the type references a query is in.
@[heap]
struct UncbnVisited {
mut:
	nodes map[int]bool
}

// UncbnTypeState is the state of getTypeState: `ranges` are the type parameters resolved already, by
// the node whose range they have, and `types` the types of the type parameters.
struct UncbnTypeState {
	visited   &UncbnVisited = unsafe { nil }
	ranges    []int
	functions bool = true
	nullish   bool = true
	types     map[string]int
}

fn uncbn_state(functions bool, nullish bool) UncbnTypeState {
	return UncbnTypeState{
		visited:   &UncbnVisited{}
		functions: functions
		nullish:   nullish
	}
}

fn (s UncbnTypeState) with_functions(functions bool) UncbnTypeState {
	return UncbnTypeState{
		...s
		functions: functions
	}
}

fn (s UncbnTypeState) with_types(types map[string]int) UncbnTypeState {
	return UncbnTypeState{
		visited:   s.visited
		ranges:    s.ranges
		functions: s.functions
		nullish:   s.nullish
		types:     types.clone()
	}
}

// ---- functions and definitions

// uncbn_is_function ports isFunction. A wrapper of the lint code of a .svelte file stands for a Svelte
// node.
fn (c &Checker) uncbn_is_function(x &UncbnContext, node int) bool {
	return node >= 0 && x.t.typ(node) in unnames_functions && !c.svelte_wrapper_function(x.t, node)
}

// uncbn_function_value ports getFunctionValue: -1 when the value is no function.
fn (c &Checker) uncbn_function_value(x &UncbnContext, from int) int {
	mut node := from
	for node >= 0 && x.t.typ(node) in [.ts_non_null_expression, .ts_satisfies_expression] {
		node = unnames_child(x.t, node, .expression)
	}
	return if c.uncbn_is_function(x, node) { node } else { -1 }
}

// UncbnDefinition is a definition of a variable with its ESTree nodes, -1 for one the tree has not.
struct UncbnDefinition {
	kind        DefKind
	name        int
	node        int
	parent_kind string // `definition.parent.kind` of a variable
}

fn uncbn_closest(t &estree.EsTree, from int, types []estree.NodeType) int {
	mut node := unnames_parent(t, from)
	for node >= 0 && t.typ(node) !in types {
		node = t.nodes[node].parent
	}
	return node
}

fn (mut c Checker) uncbn_definitions(x &UncbnContext, v int) []UncbnDefinition {
	if v < 0 {
		return []
	}
	tree := c.scope_tree(x.root)
	mut out := []UncbnDefinition{}
	for def in tree.variables[v].defs {
		name := c.un_reference_node(x.t, def.name) or { -1 }
		out << UncbnDefinition{
			kind:        def.kind
			name:        name
			node:        match def.kind {
				.variable { uncbn_closest(x.t, name, [.variable_declarator]) }
				.parameter { uncbn_closest(x.t, name, uncbn_parameter_owners) }
				.function_name, .import_binding { unnames_parent(x.t, name) }
				else { c.es_index_of(x.t, def.node) or { -1 } }
			}
			parent_kind: def.parent_kind
		}
	}
	return out
}

// uncbn_is_setter ports isSetter.
fn uncbn_is_setter(t &estree.EsTree, node int) bool {
	return node >= 0 && ((t.string_of(node, .kind) or { '' }) == 'set'
		|| (t.nodes[node].parent >= 0
			&& (t.string_of(t.nodes[node].parent, .kind) or { '' }) == 'set'))
}

// uncbn_find_parameter ports findParameter: the parameter of the name, an AssignmentPattern with a
// default value; -1 for none.
fn uncbn_find_parameter(t &estree.EsTree, function int, name int) int {
	for parameter in t.list(function, .params) or { []int{} } {
		unwrapped := uncbn_unwrap_parameter(t, parameter)
		if un_same_range(t, uncbn_parameter_name(t, unwrapped), name) {
			return unwrapped
		}
	}
	return -1
}

fn uncbn_unwrap_parameter(t &estree.EsTree, node int) int {
	return if un_is_type(t, node, .ts_parameter_property) {
		unnames_child(t, node, .parameter)
	} else {
		node
	}
}

fn uncbn_parameter_name(t &estree.EsTree, parameter int) int {
	return if un_is_type(t, parameter, .assignment_pattern) {
		unnames_child(t, parameter, .left)
	} else {
		parameter
	}
}

// uncbn_parameter_property_name ports getParameterPropertyNameNode.
fn uncbn_parameter_property_name(t &estree.EsTree, node int) int {
	return uncbn_parameter_name(t, uncbn_unwrap_parameter(t, unnames_child(t, node, .parameter)))
}

// uncbn_is_destructured ports isDestructuredDefinition.
fn uncbn_is_destructured(t &estree.EsTree, definition UncbnDefinition) bool {
	mut node := definition.name
	for node >= 0 && node != definition.node {
		if t.typ(node) in [.object_pattern, .array_pattern] {
			return true
		}
		node = t.nodes[node].parent
	}
	return false
}

// uncbn_supported ports getSupportedVariableDefinition: the only definition of the variable, when it is
// a simple name.
fn uncbn_supported(t &estree.EsTree, definitions []UncbnDefinition) ?UncbnDefinition {
	if definitions.len != 1 {
		return none
	}
	definition := definitions[0]
	if !un_is_type(t, definition.name, .identifier)
		|| definition.kind !in [.variable, .parameter, .function_name]
		|| uncbn_is_destructured(t, definition)
		|| (definition.kind == .parameter && uncbn_is_setter(t, definition.node)) {
		return none
	}
	return definition
}

// uncbn_function_definitions ports getFunctionDefinitions: the overloads of a function with several
// definitions, or all of them; none for the other variables.
fn uncbn_function_definitions(t &estree.EsTree, definitions []UncbnDefinition) []UncbnDefinition {
	if definitions.len <= 1 || definitions.any(it.kind != .function_name) {
		return []
	}
	overloads := definitions.filter(un_is_type(t, it.node, .ts_declare_function))
	return if overloads.len > 0 { overloads } else { definitions }
}

// uncbn_has_generator ports hasGeneratorFunctionImplementation.
fn (c &Checker) uncbn_has_generator(x &UncbnContext, definitions []UncbnDefinition) bool {
	for definition in definitions {
		if c.uncbn_is_function(x, definition.node)
			&& unnames_flag(x.t, definition.node, .generator) {
			return true
		}
	}
	return false
}

fn uncbn_is_in_declare_context(t &estree.EsTree, from int) bool {
	mut node := from
	for node >= 0 {
		if unnames_flag(t, node, .declare_) {
			return true
		}
		node = t.nodes[node].parent
	}
	return false
}

fn (mut c Checker) uncbn_has_write(x &UncbnContext, v int) bool {
	return unb_has_write_after_initialization(c.scope_tree(x.root), v)
}

// ---- the types of TypeScript

// uncbn_type is getTypeAtLocation(node): none without type information, or for a node TypeScript has no
// counterpart of (a clone).
fn (mut c Checker) uncbn_type(mut x UncbnContext, node int) ?TypeResponse {
	if !x.typed || node < 0 || node >= x.t.nodes.len {
		return none
	}
	if typ := x.asked[node] {
		return if typ.is_null() { none } else { typ }
	}
	typ := c.uncbn_ask_type(mut x, node) or { TypeResponse{} }
	x.asked[node] = typ
	return if typ.is_null() { none } else { typ }
}

fn (mut c Checker) uncbn_ask_type(mut x UncbnContext, node int) ?TypeResponse {
	return c.unnames_type_of(x.t, node, x.types.abs_path, mut x.types.stats)
}

// uncbn_non_nullable is checker.getNonNullableType, not asked of what cannot be null.
fn (mut c Checker) uncbn_non_nullable(typ TypeResponse) !TypeResponse {
	if typ.flags & (type_flag_boolean_like | type_flag_string_like | type_flag_number_like | type_flag_object) != 0 {
		return typ
	}
	return c.unc_non_nullable_type(typ)
}

// uncbn_has_call_signatures is `withTypeInformation(node, context, ({type}) =>
// type.getCallSignatures().length > 0) ?? false`.
fn (mut c Checker) uncbn_has_call_signatures(mut x UncbnContext, node int) bool {
	typ := c.uncbn_type(mut x, node) or { return false }
	signatures := c.signatures_of(typ, signature_kind_call) or { return false }
	return signatures.len > 0
}

// uncbn_classify ports the `classify` of getTypeBooleanState. `active` are the types it is in.
fn (mut c Checker) uncbn_classify(typ TypeResponse, functions bool, active []int) !string {
	if unc_is_unknown_type(typ) || typ.flags & type_flag_never != 0 || typ.id in active {
		return uncbn_unknown
	}
	mut inside := active.clone()
	inside << typ.id
	if unc_is_type_parameter_type(typ) {
		constraint := c.base_constraint(typ)!
		return if constraint.is_null() {
			uncbn_unknown
		} else {
			c.uncbn_classify(constraint, functions, inside)!
		}
	}
	non_nullable := c.uncbn_non_nullable(typ)!
	if non_nullable.id != typ.id {
		return c.uncbn_classify(non_nullable, functions, inside)
	}
	if typ.flags & type_flag_union != 0 {
		mut states := []string{}
		for member in c.members_of(typ)! {
			if !unc_is_nullish_type(member) {
				states << c.uncbn_classify(member, functions, inside)!
			}
		}
		return unb_combine_boolean_states(states)
	}
	signatures := c.signatures_of(typ, signature_kind_call)!
	if signatures.len > 0 {
		if !functions {
			return uncbn_non_boolean
		}
		mut states := []string{}
		for signature in signatures {
			states << c.uncbn_classify(c.return_type(signature.id)!, false, inside)!
		}
		return unb_combine_boolean_states(states)
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.uncbn_classify(constraint, functions, inside)
	}
	if typ.flags & type_flag_boolean_like != 0 {
		return uncbn_boolean
	}
	return if c.properties(typ)!.len == 0 { uncbn_unknown } else { uncbn_non_boolean }
}

// uncbn_promised ports checker.getPromisedTypeOfPromise: the parts of the type a promise gives, none
// when the type is no promise.
fn (mut c Checker) uncbn_promised(typ TypeResponse, at SymbolLocation) ![]TypeResponse {
	if typ.flags & type_flag_object != 0 && typ.object_flags & object_flag_reference != 0
		&& typ.symbol != 0 {
		symbol := c.symbol_of(typ)!
		if symbol.name == 'Promise' && c.unc_is_default_library_symbol(symbol)! {
			arguments := c.type_args(typ)!
			return if arguments.len > 0 { [arguments[0]] } else { [] }
		}
	}
	if !c.unc_has_promised_type(typ, at)! {
		return []
	}
	then := c.property(c.apparent_of(typ)!, 'then')!
	mut out := []TypeResponse{}
	for signature in c.signatures_of(c.symbol_type_at(then, at)!, signature_kind_call)! {
		parameters := c.signature_parameters(signature)!
		if parameters.len == 0 {
			continue
		}
		callback := c.unc_non_nullable_type(c.parameter_type_at(parameters[0], at)!)!
		for part in c.constituents(callback)! {
			for fulfilled in c.signatures_of(part, signature_kind_call)! {
				if c.signature_parameters(fulfilled)!.len > 0 {
					promised := c.client.parameter_type(c.snapshot, c.project, fulfilled.id, 0)!
					if !out.any(it.id == promised.id) {
						out << promised
					}
				}
			}
		}
	}
	return out
}

// uncbn_possibly_promised ports getPossiblyPromisedTypeBooleanState.
fn (mut c Checker) uncbn_possibly_promised(typ TypeResponse, nullish bool, at SymbolLocation) !string {
	mut parts := []TypeResponse{}
	if typ.flags & type_flag_union != 0 {
		awaited := c.awaited_type(typ)!
		if awaited.found {
			parts << awaited.typ
		}
	} else {
		parts = c.uncbn_promised(typ, at)!
	}
	mut states := []string{}
	for part in parts {
		non_nullable := c.uncbn_non_nullable(part)!
		if !nullish && non_nullable.id != part.id {
			return uncbn_unknown
		}
		if parts.len > 1 && unc_is_nullish_type(part) {
			continue
		}
		states << c.uncbn_classify(non_nullable, false, [])!
	}
	return unb_combine_boolean_states(states)
}

// uncbn_type_information ports getTypeInformationBooleanState.
fn (mut c Checker) uncbn_type_information(mut x UncbnContext, node int, functions bool, nullish bool) string {
	typ := c.uncbn_type(mut x, node) or { return uncbn_unknown }
	if !nullish {
		non_nullable := c.uncbn_non_nullable(typ) or { return uncbn_unknown }
		if non_nullable.id != typ.id || c.uncbn_has_nullable_type(mut x, node) {
			return uncbn_unknown
		}
	}
	return c.uncbn_classify(typ, functions, []) or { uncbn_unknown }
}

// uncbn_has_nullable_type ports hasNullableType.
fn (mut c Checker) uncbn_has_nullable_type(mut x UncbnContext, node int) bool {
	if x.has_type(node, .ts_type_annotation) {
		return c.uncbn_has_nullable_type(mut x, x.annotation(node))
	}
	if x.has_type(node, .ts_union_type)
		&& x.types_of(node).any(x.t.typ(x.origin(it)) in uncbn_nullish_annotations) {
		return true
	}
	typ := c.uncbn_type(mut x, node) or { return false }
	at := c.symbol_location(x.t.ts_node(node) or { return false })
	mut visited := map[int]bool{}
	return c.uncbn_has_nullish(typ, at, mut visited) or { false }
}

fn (mut c Checker) uncbn_has_nullish(typ TypeResponse, at SymbolLocation, mut visited map[int]bool) !bool {
	if typ.is_null() || visited[typ.id] {
		return false
	}
	visited[typ.id] = true
	if c.uncbn_non_nullable(typ)!.id != typ.id {
		return true
	}
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if c.uncbn_has_nullish(member, at, mut visited)! {
				return true
			}
		}
	}
	for promised in c.uncbn_promised(typ, at)! {
		if c.uncbn_has_nullish(promised, at, mut visited)! {
			return true
		}
	}
	for signature in c.signatures_of(typ, signature_kind_call)! {
		if c.uncbn_has_nullish(c.return_type(signature.id)!, at, mut visited)! {
			return true
		}
	}
	return false
}

// uncbn_promised_information ports getPromisedTypeInformationBooleanState.
fn (mut c Checker) uncbn_promised_information(mut x UncbnContext, node int, nullish bool) string {
	typ := c.uncbn_type(mut x, node) or { return uncbn_unknown }
	non_nullable := c.uncbn_non_nullable(typ) or { return uncbn_unknown }
	if !nullish && (non_nullable.id != typ.id || c.uncbn_has_nullable_type(mut x, node)) {
		return uncbn_unknown
	}
	at := c.symbol_location(x.t.ts_node(node) or { return uncbn_unknown })
	return c.uncbn_possibly_promised(non_nullable, nullish, at) or { uncbn_unknown }
}

// uncbn_return_information ports getFunctionReturnTypeInformationBooleanState.
fn (mut c Checker) uncbn_return_information(mut x UncbnContext, from int, nullish bool) string {
	if !x.typed {
		return uncbn_unknown
	}
	mut node := from
	for x.has_type(node, .ts_type_annotation) {
		node = x.annotation(node)
	}
	if node < 0 || node >= x.t.nodes.len {
		return uncbn_unknown
	}
	key := 2 * node + int(nullish)
	if state := x.returned[key] {
		return state
	}
	state := c.uncbn_ask_return(mut x, node, nullish) or { uncbn_unknown }
	x.returned[key] = state
	return state
}

fn (mut c Checker) uncbn_ask_return(mut x UncbnContext, node int, nullish bool) !string {
	mut signatures := []SignatureResponse{}
	if c.uncbn_is_function(x, node) {
		span := c.unnames_span(x.t, node) or { return uncbn_unknown }
		c.resolve_spans([span], x.types.abs_path, mut x.types.stats)!
		if handle := c.nodes.handle(span.key) {
			signature := c.client.signature_from_declaration(c.snapshot, c.project, handle)!
			if signature.id != 0 {
				signatures << signature
			}
		}
	}
	if signatures.len == 0 {
		typ := c.uncbn_type(mut x, node) or { return uncbn_unknown }
		signatures = c.signatures_of(typ, signature_kind_call)!.clone()
	}
	at := c.symbol_location(x.t.ts_node(node) or { return uncbn_unknown })
	mut states := []string{}
	for signature in signatures {
		return_type := c.return_type(signature.id)!
		non_nullable := c.uncbn_non_nullable(return_type)!
		if !nullish && non_nullable.id != return_type.id {
			return uncbn_unknown
		}
		awaited := c.awaited_type(non_nullable)!
		if awaited.found && awaited.typ.id == non_nullable.id {
			states << c.uncbn_classify(non_nullable, false, [])!
			continue
		}
		if c.uncbn_has_unresolved(mut x, unnames_child(x.t, node, .return_type), uncbn_state(true,
			true), c.unb_scope_of(x.root, x.t, node), false) {
			return uncbn_unknown
		}
		states << c.uncbn_possibly_promised(non_nullable, nullish, at)!
	}
	return unb_combine_boolean_states(states)
}

// ---- the types of the source: references and type parameters

// uncbn_type_definitions ports getTypeDefinitions: the nodes of the types with the name.
fn (mut c Checker) uncbn_type_definitions(x &UncbnContext, name string, scope int) []int {
	if name == '' {
		return []
	}
	tree := c.scope_tree(x.root)
	v := tree.find_variable(scope, name, -1)
	if v < 0 {
		return []
	}
	mut out := []int{}
	for def in tree.variables[v].defs {
		if def.kind == .type_definition {
			// By the name: a type parameter without a constraint has the node of the source of it.
			out << unnames_parent(x.t, c.es_index_of(x.t, def.name) or { -1 })
		}
	}
	return out
}

fn uncbn_type_parameters(t &estree.EsTree, node int) []int {
	return t.list(unnames_child(t, node, .type_parameters), .params) or { []int{} }
}

fn uncbn_interface_members(t &estree.EsTree, node int) []int {
	return t.list(unnames_child(t, node, .body), .body) or { []int{} }
}

fn uncbn_call_signatures(t &estree.EsTree, members []int) []int {
	return members.filter(t.typ(it) == .ts_call_signature_declaration)
}

// uncbn_heritage ports what the loops over `interfaceNode.extends` ask first: the name of a heritage,
// '' for the ones they skip.
fn uncbn_heritage_name(t &estree.EsTree, heritage int) string {
	expression := unnames_child(t, heritage, .expression)
	return if un_is_type(t, expression, .identifier) { unnames_name(t, expression) } else { '' }
}

fn uncbn_heritage_arguments(t &estree.EsTree, heritage int) ?[]int {
	return t.list(t.node(heritage, .type_arguments)?, .params)
}

// uncbn_missing_arguments ports hasMissingRequiredTypeArguments.
fn (mut c Checker) uncbn_missing_arguments(x &UncbnContext, from int, scope int) bool {
	mut node := from
	for x.has_type(node, .ts_type_annotation) {
		node = x.annotation(node)
	}
	if !x.has_type(node, .ts_type_reference) {
		return false
	}
	given := (x.arguments(node) or { []int{} }).len
	for definition in c.uncbn_type_definitions(x, x.name(node), scope) {
		for index, parameter in uncbn_type_parameters(x.t, definition) {
			if index >= given && unnames_child(x.t, parameter, .default_) < 0 {
				return true
			}
		}
	}
	return false
}

struct UncbnResolution {
	typ   int
	state UncbnTypeState
}

// resolution ports getTypeParameterResolution: the type of the type parameter the reference names.
fn (x &UncbnContext) resolution(node int, state UncbnTypeState) ?UncbnResolution {
	if state.types.len == 0 {
		return none
	}
	mut current := node
	mut ranges := state.ranges.clone()
	for _ in 0 .. x.t.nodes.len {
		typ := state.types[x.name(current)] or { return none }
		if x.origin(typ) in ranges {
			return none
		}
		ranges << x.origin(typ)
		further := state.types[x.name(typ)] or { -1 }
		if further < 0 || x.origin(further) in ranges {
			return UncbnResolution{
				typ:   typ
				state: UncbnTypeState{
					...state
					ranges: ranges
				}
			}
		}
		current = typ
	}
	return none
}

// resolve ports resolveTypeParameterType: the type with the types of the type parameters in place of
// them, a clone when there is one.
fn (mut x UncbnContext) resolve(node int, state UncbnTypeState, resolved []int, resolved_names []string, visited []int) int {
	if node < 0 || node in visited {
		return node
	}
	mut inside := visited.clone()
	inside << node
	if found := x.resolution(node, state) {
		name := x.name(node)
		if found.typ in resolved || name in resolved_names {
			return node
		}
		mut types := resolved.clone()
		types << found.typ
		mut known := resolved_names.clone()
		known << name
		return x.resolve(found.typ, found.state, types, known, inside)
	}
	if x.has_type(node, .ts_type_annotation) {
		annotation := x.annotation(node)
		result := x.resolve(annotation, state, resolved, resolved_names, inside)
		return if result == annotation {
			node
		} else {
			x.add_clone(origin: x.origin(node), annotation: result)
		}
	}
	is_reference := x.has_type(node, .ts_type_reference)
	mut parts := []int{}
	if x.has_type(node, .ts_union_type) || x.has_type(node, .ts_intersection_type) {
		parts = x.types_of(node)
	} else if is_reference {
		parts = x.arguments(node) or { return node }
	} else {
		return node
	}
	mut results := []int{cap: parts.len}
	for part in parts {
		results << x.resolve(part, state, resolved, resolved_names, inside)
	}
	if results == parts {
		return node
	}
	return if is_reference {
		x.add_clone(origin: x.origin(node), arguments: results)
	} else {
		x.add_clone(origin: x.origin(node), types: results)
	}
}

// parameter_types ports getTypeParameterTypes: the state with the types of the type parameters of a
// definition.
fn (mut x UncbnContext) parameter_types(definition int, arguments ?[]int, state UncbnTypeState) UncbnTypeState {
	parameters := uncbn_type_parameters(x.t, definition)
	if parameters.len == 0 {
		return state
	}
	given := arguments or { []int{} }
	mut types := state.types.clone()
	for index, parameter in parameters {
		name := unnames_name(x.t, unnames_child(x.t, parameter, .name))
		missing := unnames_child(x.t, parameter, .default_)
		if index < given.len {
			types[name] = x.resolve(given[index], state, [], [], [])
		} else if missing >= 0 {
			types[name] = x.resolve(missing, state.with_types(types), [], [], [])
		} else {
			types.delete(name)
		}
	}
	return state.with_types(types)
}

// has_reference ports hasTypeParameterReference.
fn (x &UncbnContext) has_reference(node int, name string) bool {
	if node < 0 {
		return false
	}
	if x.name(node) == name {
		return true
	}
	for child in x.children(node) {
		if x.has_reference(child, name) {
			return true
		}
	}
	return false
}

// uncbn_has_unresolved ports hasUnresolvedTypeParameterReference: the type names a type parameter with
// no type known. `itself` tells whether the node counts.
fn (mut c Checker) uncbn_has_unresolved(mut x UncbnContext, node int, state UncbnTypeState, scope int, itself bool) bool {
	if node < 0 {
		return false
	}
	if itself {
		name := x.name(node)
		if name != '' && x.resolution(node, state) == none
			&& c.uncbn_type_definitions(x, name, scope).any(un_is_type(x.t, it, .ts_type_parameter)) {
			return true
		}
	}
	for child in x.children(node) {
		if c.uncbn_has_unresolved(mut x, child, state, scope, true) {
			return true
		}
	}
	return false
}

// uncbn_can_ask ports canUseTypeInformationFallback.
fn (mut c Checker) uncbn_can_ask(mut x UncbnContext, node int, state UncbnTypeState, scope int, definitions []int) bool {
	for name, typ in state.types {
		if x.has_reference(node, name) || x.has_reference(typ, name) {
			return false
		}
	}
	if c.uncbn_has_unresolved(mut x, node, state, scope, true) {
		return false
	}
	return definitions.any(un_is_type(x.t, it, .ts_interface_declaration)
		|| un_is_type(x.t, it, .ts_type_alias_declaration)) || x.is_qualified(node)
}

fn (x &UncbnContext) is_qualified(node int) bool {
	return x.has_type(node, .ts_type_reference)
		&& un_is_type(x.t, unnames_child(x.t, x.origin(node), .type_name), .ts_qualified_name)
}

// ---- the types of the source: call signatures

// uncbn_return_types ports getCallSignatureReturnTypes: the return types of the call signatures of a
// type, -1 for one without annotation.
fn (mut c Checker) uncbn_return_types(mut x UncbnContext, node int, scope int, state UncbnTypeState, visited []int) []int {
	if node < 0 || c.uncbn_missing_arguments(x, node, scope) {
		return []
	}
	t := x.t
	mut out := []int{}
	match t.typ(x.origin(node)) {
		.ts_function_type {
			out << x.resolve(unnames_child(t, node, .return_type), state, [], [], [])
		}
		.ts_type_literal {
			for member in uncbn_call_signatures(t, t.list(node, .members) or { []int{} }) {
				out << x.resolve(unnames_child(t, member, .return_type), state, [], [], [])
			}
		}
		.ts_intersection_type {
			for typ in x.types_of(node) {
				out << c.uncbn_return_types(mut x, typ, scope, state, visited)
			}
		}
		.ts_interface_declaration {
			for member in uncbn_call_signatures(t, uncbn_interface_members(t, node)) {
				out << x.resolve(unnames_child(t, member, .return_type), state, [], [], [])
			}
			for heritage in t.list(node, .extends_) or { []int{} } {
				name := uncbn_heritage_name(t, heritage)
				if name == '' || heritage in visited {
					continue
				}
				mut inside := visited.clone()
				inside << heritage
				for definition in c.uncbn_type_definitions(x, name, scope) {
					out << c.uncbn_definition_return_types(mut x, definition, uncbn_heritage_arguments(t,
						heritage), state, inside)
				}
			}
		}
		.ts_type_reference {
			if x.origin(node) in visited {
				return []
			}
			mut inside := visited.clone()
			inside << x.origin(node)
			for definition in c.uncbn_type_definitions(x, x.name(node), scope) {
				out << c.uncbn_definition_return_types(mut x, definition, x.arguments(node), state,
					inside)
			}
		}
		else {}
	}
	return out
}

// uncbn_definition_return_types ports getCallSignatureReturnTypesFromDefinition.
fn (mut c Checker) uncbn_definition_return_types(mut x UncbnContext, definition int, arguments ?[]int, state UncbnTypeState, visited []int) []int {
	if definition < 0 {
		return []
	}
	scope := c.unb_scope_of(x.root, x.t, definition)
	inner := x.parameter_types(definition, arguments, state)
	return match x.t.typ(definition) {
		.ts_interface_declaration {
			c.uncbn_return_types(mut x, definition, scope, inner, visited)
		}
		.ts_type_alias_declaration {
			c.uncbn_return_types(mut x, x.annotation(definition), scope, inner, visited)
		}
		else {
			[]int{}
		}
	}
}

// UncbnReturnQuery is the `getReturnTypeBooleanState` of getInterfaceCallSignatureBooleanStates.
enum UncbnReturnQuery {
	existence // always unknown
	annotation
	promised
}

fn (mut c Checker) uncbn_query_return(mut x UncbnContext, query UncbnReturnQuery, node int, scope int, state UncbnTypeState) string {
	return match query {
		.existence {
			uncbn_unknown
		}
		.annotation {
			c.uncbn_annotation_state(mut x, node, scope, state.with_functions(false))
		}
		.promised {
			c.uncbn_promised_annotation_state(mut x, node, scope, state.with_functions(false))
		}
	}
}

// uncbn_interface_states ports getInterfaceCallSignatureBooleanStates.
fn (mut c Checker) uncbn_interface_states(mut x UncbnContext, node int, scope int, state UncbnTypeState, query UncbnReturnQuery, visited []int) []string {
	if node in visited {
		return []
	}
	t := x.t
	mut inside := visited.clone()
	inside << node
	mut states := []string{}
	signatures := uncbn_call_signatures(t, uncbn_interface_members(t, node))
	if state.functions {
		for member in signatures {
			states << c.uncbn_query_return(mut x, query, unnames_child(t, member, .return_type), scope,
				state)
		}
	} else if signatures.len > 0 {
		states << uncbn_non_boolean
	}
	for heritage in t.list(node, .extends_) or { []int{} } {
		name := uncbn_heritage_name(t, heritage)
		if name == '' {
			continue
		}
		for definition in c.uncbn_type_definitions(x, name, scope) {
			if definition < 0 {
				continue
			}
			inner_scope := c.unb_scope_of(x.root, t, definition)
			inner := x.parameter_types(definition, uncbn_heritage_arguments(t, heritage), state)
			if t.typ(definition) == .ts_interface_declaration {
				states << c.uncbn_interface_states(mut x, definition, inner_scope, inner, query, inside)
			} else if t.typ(definition) == .ts_type_alias_declaration {
				for return_type in c.uncbn_return_types(mut x, x.annotation(definition), inner_scope, inner, []) {
					states << c.uncbn_query_return(mut x, query, return_type, inner_scope, inner)
				}
			}
		}
	}
	return states
}

// uncbn_is_function_annotation ports isFunctionTypeAnnotation, for a clone too.
fn (mut c Checker) uncbn_is_function_annotation(mut x UncbnContext, node int) bool {
	if node < 0 {
		return false
	}
	if node < x.t.nodes.len {
		mut visited := map[int]bool{}
		return c.unb_is_function_type_annotation(x.t, node, mut x.types, mut visited)
	}
	if x.has_type(node, .ts_type_annotation) {
		return c.uncbn_is_function_annotation(mut x, x.annotation(node))
	}
	if x.has_type(node, .ts_union_type) {
		types := x.non_nullish_types(node)
		for typ in types {
			if !c.uncbn_is_function_annotation(mut x, typ) {
				return false
			}
		}
		return types.len > 0
	}
	return x.has_type(node, .ts_type_reference)
		&& c.uncbn_is_function_annotation(mut x, x.origin(node))
}

// non_nullish_types are the types of a union but `null` and `undefined`.
fn (x &UncbnContext) non_nullish_types(node int) []int {
	return x.types_of(node).filter(x.t.typ(x.origin(it)) !in uncbn_nullish_annotations)
}

// uncbn_is_callable ports isCallableTypeAnnotation.
fn (mut c Checker) uncbn_is_callable(mut x UncbnContext, node int, scope int, visited []int, state UncbnTypeState) bool {
	if node < 0 || c.uncbn_missing_arguments(x, node, scope) {
		return false
	}
	if found := x.resolution(node, state) {
		return c.uncbn_is_callable(mut x, found.typ, scope, visited, found.state)
	}
	if c.uncbn_is_function_annotation(mut x, node) {
		return true
	}
	match x.t.typ(x.origin(node)) {
		.ts_type_annotation {
			return c.uncbn_is_callable(mut x, x.annotation(node), scope, visited, state)
		}
		.ts_union_type {
			types := x.non_nullish_types(node)
			for typ in types {
				if !c.uncbn_is_callable(mut x, typ, scope, visited, state) {
					return false
				}
			}
			return types.len > 0
		}
		.ts_intersection_type {
			return c.uncbn_callable_types(mut x, node, scope, visited, state).len > 0
		}
		.ts_type_reference {}
		else {
			return false
		}
	}
	if x.is_qualified(node) {
		return c.uncbn_has_call_signatures(mut x, node)
	}
	name := x.name(node)
	if name == '' || node in visited {
		return false
	}
	mut inside := visited.clone()
	inside << node
	for definition in c.uncbn_type_definitions(x, name, scope) {
		if definition < 0 {
			continue
		}
		inner_scope := c.unb_scope_of(x.root, x.t, definition)
		inner := x.parameter_types(definition, x.arguments(node), state)
		if x.t.typ(definition) == .ts_interface_declaration {
			if c.uncbn_interface_states(mut x, definition, inner_scope, inner, .existence, []).len > 0 {
				return true
			}
		} else if x.t.typ(definition) == .ts_type_alias_declaration
			&& c.uncbn_is_callable(mut x, x.annotation(definition), inner_scope, inside, inner) {
			return true
		}
	}
	return false
}

// uncbn_callable_types are the types of an intersection that can be called.
fn (mut c Checker) uncbn_callable_types(mut x UncbnContext, node int, scope int, visited []int, state UncbnTypeState) []int {
	mut out := []int{}
	for typ in x.types_of(node) {
		if c.uncbn_is_callable(mut x, typ, scope, visited, state) {
			out << typ
		}
	}
	return out
}

// ---- the types of the source: promises

// uncbn_is_global_promise ports isGlobalPromiseTypeReference.
fn (mut c Checker) uncbn_is_global_promise(x &UncbnContext, node int, scope int) bool {
	name := x.name(node)
	return name in uncbn_promise_names && (x.arguments(node) or { []int{} }).len == 1
		&& c.uncbn_type_definitions(x, name, scope).len == 0
}

// uncbn_is_global_promise_annotation ports isGlobalPromiseTypeAnnotation.
fn (mut c Checker) uncbn_is_global_promise_annotation(x &UncbnContext, node int, scope int) bool {
	if x.has_type(node, .ts_type_annotation) {
		return c.uncbn_is_global_promise_annotation(x, x.annotation(node), scope)
	}
	if x.has_type(node, .ts_union_type) {
		types := x.non_nullish_types(node)
		for typ in types {
			if !c.uncbn_is_global_promise_annotation(x, typ, scope) {
				return false
			}
		}
		return types.len > 0
	}
	return c.uncbn_is_global_promise(x, node, scope)
}

// uncbn_interface_promised ports getPromisedInterfaceState: 1 when every call signature gives a promise,
// 0 when one does not, -1 without call signatures.
fn (mut c Checker) uncbn_interface_promised(mut x UncbnContext, node int, scope int, visited []int, state UncbnTypeState) int {
	t := x.t
	mut has_signature := false
	for member in uncbn_call_signatures(t, uncbn_interface_members(t, node)) {
		has_signature = true
		if !c.uncbn_is_promised(mut x, unnames_child(t, member, .return_type), scope, visited, state) {
			return 0
		}
	}
	for heritage in t.list(node, .extends_) or { []int{} } {
		name := uncbn_heritage_name(t, heritage)
		if name == '' || heritage in visited {
			continue
		}
		mut inside := visited.clone()
		inside << heritage
		for definition in c.uncbn_type_definitions(x, name, scope) {
			if definition < 0 {
				continue
			}
			inner_scope := c.unb_scope_of(x.root, t, definition)
			inner := x.parameter_types(definition, uncbn_heritage_arguments(t, heritage), state)
			if t.typ(definition) == .ts_interface_declaration {
				match c.uncbn_interface_promised(mut x, definition, inner_scope, inside, inner) {
					0 { return 0 }
					1 { has_signature = true }
					else {}
				}
			} else if t.typ(definition) == .ts_type_alias_declaration {
				for return_type in c.uncbn_return_types(mut x, x.annotation(definition), inner_scope, inner, []) {
					has_signature = true
					if !c.uncbn_is_promised(mut x, return_type, inner_scope, inside, inner) {
						return 0
					}
				}
			}
		}
	}
	return if has_signature { 1 } else { -1 }
}

// uncbn_is_promised_reference ports isPromisedTypeReference.
fn (mut c Checker) uncbn_is_promised_reference(mut x UncbnContext, node int, scope int, visited []int, state UncbnTypeState) bool {
	if c.uncbn_is_global_promise(x, node, scope) {
		return true
	}
	if x.origin(node) in visited {
		return false
	}
	mut inside := visited.clone()
	inside << x.origin(node)
	mut has_promise := false
	for definition in c.uncbn_type_definitions(x, x.name(node), scope) {
		if definition < 0 {
			return false
		}
		inner_scope := c.unb_scope_of(x.root, x.t, definition)
		inner := x.parameter_types(definition, x.arguments(node), state)
		if x.t.typ(definition) == .ts_type_alias_declaration {
			if !c.uncbn_is_promised(mut x, x.annotation(definition), inner_scope, inside, inner) {
				return false
			}
			has_promise = true
		} else if x.t.typ(definition) == .ts_interface_declaration {
			match c.uncbn_interface_promised(mut x, definition, inner_scope, inside, inner) {
				0 { return false }
				1 { has_promise = true }
				else {}
			}
		} else {
			return false
		}
	}
	return has_promise
}

// uncbn_is_promised ports isPromisedTypeAnnotation.
fn (mut c Checker) uncbn_is_promised(mut x UncbnContext, node int, scope int, visited []int, state UncbnTypeState) bool {
	if node < 0 || c.uncbn_missing_arguments(x, node, scope) {
		return false
	}
	if found := x.resolution(node, state) {
		return c.uncbn_is_promised(mut x, found.typ, scope, visited, found.state)
	}
	match x.t.typ(x.origin(node)) {
		.ts_type_annotation {
			return c.uncbn_is_promised(mut x, x.annotation(node), scope, visited, state)
		}
		.ts_function_type {
			return_type := unnames_child(x.t, node, .return_type)
			return !c.uncbn_is_callable(mut x, return_type, scope, [], state)
				&& c.uncbn_is_promised(mut x, return_type, scope, visited, state)
		}
		.ts_intersection_type {
			callable := c.uncbn_callable_types(mut x, node, scope, [], state)
			if callable.len > 0 {
				return c.uncbn_all_promised(mut x, callable, scope, visited, state)
			}
			for typ in x.types_of(node) {
				if c.uncbn_is_promised(mut x, typ, scope, visited, state) {
					return true
				}
			}
			return false
		}
		.ts_type_literal {
			mut return_types := []int{}
			for member in uncbn_call_signatures(x.t, x.t.list(node, .members) or { []int{} }) {
				return_types << unnames_child(x.t, member, .return_type)
			}
			return c.uncbn_all_promised(mut x, return_types, scope, visited, state)
		}
		.ts_union_type {
			return c.uncbn_all_promised(mut x, x.non_nullish_types(node), scope, visited, state)
		}
		.ts_type_reference {
			return c.uncbn_is_promised_reference(mut x, node, scope, visited, state)
		}
		else {
			return false
		}
	}
}

// uncbn_all_promised: there are types, all of them of promises.
fn (mut c Checker) uncbn_all_promised(mut x UncbnContext, types []int, scope int, visited []int, state UncbnTypeState) bool {
	for typ in types {
		if !c.uncbn_is_promised(mut x, typ, scope, visited, state) {
			return false
		}
	}
	return types.len > 0
}

// ---- the types of the source: their state

// uncbn_members_state ports getTypeMembersBooleanState and getPromisedTypeMembersBooleanState.
fn (mut c Checker) uncbn_members_state(mut x UncbnContext, members []int, scope int, state UncbnTypeState, query UncbnReturnQuery) string {
	signatures := uncbn_call_signatures(x.t, members)
	if signatures.len > 0 {
		if !state.functions {
			return uncbn_non_boolean
		}
		mut states := []string{}
		for member in signatures {
			states << c.uncbn_query_return(mut x, query, unnames_child(x.t, member, .return_type),
				scope, state)
		}
		return unb_combine_boolean_states(states)
	}
	return if members.len > 0 { uncbn_non_boolean } else { uncbn_unknown }
}

// uncbn_reference_state ports getTypeReferenceBooleanState.
fn (mut c Checker) uncbn_reference_state(mut x UncbnContext, node int, scope int, state UncbnTypeState) string {
	if c.uncbn_is_global_promise(x, node, scope) {
		return uncbn_non_boolean
	}
	mut visited := unsafe { state.visited }
	if visited.nodes[node] {
		return uncbn_unknown
	}
	visited.nodes[node] = true
	definitions := c.uncbn_type_definitions(x, x.name(node), scope)
	interfaces := definitions.filter(un_is_type(x.t, it, .ts_interface_declaration))
	mut result := uncbn_unknown
	if interfaces.len > 0 {
		mut states := []string{}
		mut members := []int{}
		for definition in interfaces {
			inner := x.parameter_types(definition, x.arguments(node), state)
			states << c.uncbn_interface_states(mut x, definition, c.unb_scope_of(x.root, x.t, definition),
				inner, .annotation, [])
			members << uncbn_interface_members(x.t, definition)
		}
		result = if states.len > 0 {
			unb_combine_boolean_states(states)
		} else {
			c.uncbn_members_state(mut x, members, c.unb_scope_of(x.root, x.t, interfaces[0]), state,
				.annotation)
		}
	} else if definitions.len > 0 && un_is_type(x.t, definitions[0], .ts_type_alias_declaration) {
		definition := definitions[0]
		inner := x.parameter_types(definition, x.arguments(node), state)
		result = c.uncbn_direct_state(mut x, x.annotation(definition), c.unb_scope_of(x.root, x.t, definition),
			inner)
	}
	visited.nodes.delete(node)
	if result == uncbn_unknown && x.typed
		&& c.uncbn_can_ask(mut x, node, state, scope, definitions) {
		return c.uncbn_type_information(mut x, node, state.functions, state.nullish)
	}
	return result
}

// uncbn_simple_state ports getSimpleTypeAnnotationBooleanState.
fn (x &UncbnContext) simple_state(node int) string {
	if node < 0 {
		return uncbn_unknown
	}
	typ := x.t.typ(x.origin(node))
	if typ in uncbn_nullish_annotations || typ in uncbn_unknown_annotations {
		return uncbn_unknown
	}
	is_boolean := match typ {
		.ts_boolean_keyword { true }
		.ts_literal_type { x.t.get(unnames_child(x.t, node, .literal), .value) is bool }
		.ts_type_predicate { !unnames_flag(x.t, node, .asserts) }
		else { false }
	}
	return if is_boolean { uncbn_boolean } else { uncbn_non_boolean }
}

// uncbn_annotation_state ports getTypeAnnotationBooleanState.
fn (mut c Checker) uncbn_annotation_state(mut x UncbnContext, node int, scope int, state UncbnTypeState) string {
	if node < 0 || c.uncbn_missing_arguments(x, node, scope) {
		return uncbn_unknown
	}
	match x.t.typ(x.origin(node)) {
		.ts_type_annotation {
			return c.uncbn_annotation_state(mut x, x.annotation(node), scope, state)
		}
		.ts_type_reference {
			if found := x.resolution(node, state) {
				return c.uncbn_annotation_state(mut x, found.typ, scope, found.state)
			}
			return c.uncbn_reference_state(mut x, node, scope, state)
		}
		.ts_function_type {
			return if state.functions {
				c.uncbn_annotation_state(mut x, unnames_child(x.t, node, .return_type), scope,
					state.with_functions(false))
			} else {
				uncbn_non_boolean
			}
		}
		.ts_union_type {
			mut states := []string{}
			mut non_nullish := []string{}
			for typ in x.types_of(node) {
				result := c.uncbn_annotation_state(mut x, typ, scope, state)
				states << result
				if x.t.typ(x.origin(typ)) !in uncbn_nullish_annotations {
					non_nullish << result
				}
			}
			combined := unb_combine_boolean_states(non_nullish)
			return if state.nullish || combined == uncbn_non_boolean {
				combined
			} else {
				unb_combine_boolean_states(states)
			}
		}
		.ts_intersection_type {
			callable := c.uncbn_callable_types(mut x, node, scope, [], state)
			if callable.len == 0 || !state.functions {
				return uncbn_non_boolean
			}
			mut states := []string{}
			for typ in callable {
				states << c.uncbn_annotation_state(mut x, typ, scope, state)
			}
			return unb_combine_boolean_states(states)
		}
		.ts_type_literal {
			return c.uncbn_members_state(mut x, x.t.list(node, .members) or { []int{} }, scope, state,
				.annotation)
		}
		else {
			return x.simple_state(node)
		}
	}
}

// uncbn_promised_reference_state ports getPromisedTypeReferenceBooleanState.
fn (mut c Checker) uncbn_promised_reference_state(mut x UncbnContext, node int, scope int, state UncbnTypeState) string {
	if found := x.resolution(node, state) {
		return c.uncbn_promised_annotation_state(mut x, found.typ, scope, found.state)
	}
	if c.uncbn_is_global_promise(x, node, scope) {
		arguments := x.arguments(node) or { return uncbn_unknown }
		return c.uncbn_annotation_state(mut x, arguments[0], scope, state.with_functions(false))
	}
	name := x.name(node)
	mut visited := unsafe { state.visited }
	if name == '' || visited.nodes[node] {
		return uncbn_unknown
	}
	visited.nodes[node] = true
	definitions := c.uncbn_type_definitions(x, name, scope)
	interfaces := definitions.filter(un_is_type(x.t, it, .ts_interface_declaration))
	mut result := uncbn_unknown
	if interfaces.len > 0 {
		mut states := []string{}
		for definition in interfaces {
			inner := x.parameter_types(definition, x.arguments(node), state)
			states << c.uncbn_interface_states(mut x, definition, c.unb_scope_of(x.root, x.t, definition),
				inner, .promised, [])
		}
		result = unb_combine_boolean_states(states)
	} else if definitions.len > 0 && un_is_type(x.t, definitions[0], .ts_type_alias_declaration) {
		definition := definitions[0]
		inner := x.parameter_types(definition, x.arguments(node), state)
		result = c.uncbn_promised_annotation_state(mut x, x.annotation(definition), c.unb_scope_of(x.root,
			x.t, definition), inner)
	}
	visited.nodes.delete(node)
	if result == uncbn_unknown && x.typed
		&& c.uncbn_can_ask(mut x, node, state, scope, definitions) {
		return if c.uncbn_is_callable(mut x, node, scope, [], state) {
			c.uncbn_return_information(mut x, node, state.nullish)
		} else {
			c.uncbn_promised_information(mut x, node, state.nullish)
		}
	}
	return result
}

// uncbn_promised_states is combineBooleanStates of getPromisedTypeAnnotationBooleanState of the types.
fn (mut c Checker) uncbn_promised_states(mut x UncbnContext, types []int, scope int, state UncbnTypeState) string {
	mut states := []string{}
	for typ in types {
		states << c.uncbn_promised_annotation_state(mut x, typ, scope, state)
	}
	return unb_combine_boolean_states(states)
}

// uncbn_promised_annotation_state ports getPromisedTypeAnnotationBooleanState.
fn (mut c Checker) uncbn_promised_annotation_state(mut x UncbnContext, node int, scope int, state UncbnTypeState) string {
	if node < 0 || c.uncbn_missing_arguments(x, node, scope) {
		return uncbn_unknown
	}
	match x.t.typ(x.origin(node)) {
		.ts_type_annotation {
			return c.uncbn_promised_annotation_state(mut x, x.annotation(node), scope, state)
		}
		.ts_function_type {
			if !state.functions {
				return uncbn_non_boolean
			}
			return_type := unnames_child(x.t, node, .return_type)
			if c.uncbn_is_callable(mut x, return_type, scope, [], state) {
				return uncbn_unknown
			}
			return c.uncbn_promised_annotation_state(mut x, return_type, scope, state.with_functions(false))
		}
		.ts_union_type {
			types := if state.nullish { x.non_nullish_types(node) } else { x.types_of(node) }
			return c.uncbn_promised_states(mut x, types, scope, state)
		}
		.ts_intersection_type {
			callable := c.uncbn_callable_types(mut x, node, scope, [], state)
			if callable.len > 0 {
				return if state.functions {
					c.uncbn_promised_states(mut x, callable, scope, state)
				} else {
					uncbn_non_boolean
				}
			}
			mut promised := []int{}
			for typ in x.types_of(node) {
				if c.uncbn_is_promised(mut x, typ, scope, [], state) {
					promised << typ
				}
			}
			return c.uncbn_promised_states(mut x, promised, scope, state)
		}
		.ts_type_literal {
			return c.uncbn_members_state(mut x, x.t.list(node, .members) or { []int{} }, scope, state,
				.promised)
		}
		.ts_type_reference {
			return c.uncbn_promised_reference_state(mut x, node, scope, state)
		}
		else {
			return c.uncbn_annotation_state(mut x, node, scope, state.with_functions(false))
		}
	}
}

// uncbn_function_annotation_state ports getFunctionTypeAnnotationBooleanState.
fn (mut c Checker) uncbn_function_annotation_state(mut x UncbnContext, node int, scope int, state UncbnTypeState) string {
	if !state.functions || !c.uncbn_is_callable(mut x, node, scope, [], uncbn_state(true, true)) {
		return uncbn_unknown
	}
	result := c.uncbn_promised_annotation_state(mut x, node, scope, UncbnTypeState{
		...state
		nullish: false
	})
	if result != uncbn_unknown || !x.typed || c.uncbn_has_nullable_type(mut x, node)
		|| c.uncbn_has_unresolved(mut x, node, state, scope, false) {
		return result
	}
	return c.uncbn_return_information(mut x, node, false)
}

// uncbn_direct_state ports getDirectTypeAnnotationBooleanState.
fn (mut c Checker) uncbn_direct_state(mut x UncbnContext, node int, scope int, state UncbnTypeState) string {
	if node < 0 || c.uncbn_missing_arguments(x, node, scope) {
		return uncbn_unknown
	}
	if c.uncbn_is_global_promise_annotation(x, node, scope) {
		return uncbn_non_boolean
	}
	from_function := c.uncbn_function_annotation_state(mut x, node, scope, state)
	if from_function != uncbn_unknown {
		return from_function
	}
	if c.uncbn_is_callable(mut x, node, scope, [], uncbn_state(true, true)) {
		if c.uncbn_promised_annotation_state(mut x, node, scope, UncbnTypeState{
			...state
			nullish: true
		}) == uncbn_boolean {
			return uncbn_unknown
		}
		if c.uncbn_is_promised(mut x, node, scope, [], uncbn_state(true, true)) {
			return uncbn_unknown
		}
	}
	return c.uncbn_annotation_state(mut x, node, scope, state)
}

// uncbn_promised_return_state ports getPromisedReturnTypeBooleanState.
fn (mut c Checker) uncbn_promised_return_state(mut x UncbnContext, node int, scope int) string {
	if node < 0 || c.uncbn_has_unresolved(mut x, node, uncbn_state(true, true), scope, false) {
		return uncbn_unknown
	}
	if c.uncbn_is_callable(mut x, node, scope, [], uncbn_state(true, true)) {
		return uncbn_non_boolean
	}
	state := c.uncbn_promised_annotation_state(mut x, node, scope, uncbn_state(false, false))
	if state != uncbn_unknown {
		return state
	}
	return if c.uncbn_promised_annotation_state(mut x, node, scope, uncbn_state(false, true)) == uncbn_non_boolean {
		uncbn_non_boolean
	} else {
		uncbn_unknown
	}
}

// uncbn_is_boolean_annotation ports isBooleanTypeAnnotation.
fn (mut c Checker) uncbn_is_boolean_annotation(mut x UncbnContext, node int) bool {
	mut visited := map[int]bool{}
	return c.unb_is_boolean_type_annotation(x.t, node, mut x.types, mut visited)
}

// uncbn_is_boolean_returning_annotation ports isBooleanReturningFunctionTypeAnnotation.
fn (mut c Checker) uncbn_is_boolean_returning_annotation(mut x UncbnContext, node int, scope int) bool {
	return c.uncbn_function_annotation_state(mut x, node, scope, uncbn_state(true, true)) == uncbn_boolean
}

// uncbn_is_boolean_function_like ports isBooleanFunctionLikeTypeAnnotation.
fn (mut c Checker) uncbn_is_boolean_function_like(mut x UncbnContext, node int, scope int) bool {
	if node < 0 {
		return false
	}
	mut visited := map[int]bool{}
	return c.unb_is_boolean_function_type_annotation(x.t, node, mut x.types, mut visited)
		|| c.uncbn_is_boolean_returning_annotation(mut x, node, scope)
		|| (c.uncbn_is_callable(mut x, node, scope, [], uncbn_state(true, true))
			&& c.uncbn_direct_state(mut x, node, scope, uncbn_state(true, false)) == uncbn_boolean)
}

// ---- JSDoc

// uncbn_jsdoc_return ports getJSDocumentFunctionReturnType.
fn (mut c Checker) uncbn_jsdoc_return(x &UncbnContext, node int) ?UnbJsdocAnnotation {
	annotation := c.unb_jsdoc_return_type(x.root, x.t, node)?
	kind := c.unb_jsdoc_kind(annotation, UnbTypeOptions{
		target_type_names:           uncbn_promise_names
		treat_mixed_union_as_target: true
	})
	return if kind == .target { none } else { annotation }
}

// uncbn_jsdoc_value ports getJSDocumentValueTypeAnnotation.
fn (mut c Checker) uncbn_jsdoc_value(x &UncbnContext, node int) ?UnbJsdocAnnotation {
	annotation := c.unb_jsdoc_type_annotation(x.root, x.t, node)?
	parent := unnames_parent(x.t, node)
	function := c.uncbn_function_value(x, if un_is_type(x.t, parent, .variable_declarator)
		&& unnames_child(x.t, parent, .id) == node {
		unnames_child(x.t, parent, .init)
	} else {
		unnames_child(x.t, node, .value)
	})
	if function >= 0 && (unnames_flag(x.t, function, .generator)
		|| x.t.node(function, .return_type) != none)
		&& unb_jsdoc_callable_return_type(annotation.typ) != none {
		return none
	}
	return annotation
}

// ---- functions

// uncbn_has_boolean_return ports hasBooleanReturnType.
fn (mut c Checker) uncbn_has_boolean_return(mut x UncbnContext, node int) bool {
	return c.uncbn_promised_return_state(mut x, unnames_child(x.t, node, .return_type), c.unb_scope_of(x.root,
		x.t, node)) == uncbn_boolean
		|| c.uncbn_return_information(mut x, node, false) == uncbn_boolean
}

// uncbn_is_boolean_function_value ports isBooleanFunctionValue.
fn (mut c Checker) uncbn_is_boolean_function_value(mut x UncbnContext, node int) bool {
	if node < 0 || unnames_flag(x.t, node, .generator) {
		return false
	}
	is_async := unnames_flag(x.t, node, .async)
	if annotation := c.uncbn_jsdoc_return(x, node) {
		state := unb_jsdoc_boolean_state(annotation, false, false)
		return (!is_async && state == uncbn_boolean)
			|| (state == uncbn_unknown
				&& c.uncbn_return_information(mut x, node, false) == uncbn_boolean)
	}
	if c.uncbn_has_boolean_return(mut x, node) {
		return true
	}
	if is_async {
		return false
	}
	scope := c.unb_scope_of(x.root, x.t, node)
	return_type := unnames_child(x.t, node, .return_type)
	if return_type >= 0
		&& c.uncbn_annotation_state(mut x, return_type, scope, uncbn_state(false, true)) != uncbn_boolean
		&& c.uncbn_type_information(mut x, node, true, true) != uncbn_boolean {
		return false
	}
	if c.uncbn_direct_state(mut x, return_type, scope, uncbn_state(false, false)) == uncbn_boolean {
		return true
	}
	mut visited := map[int]bool{}
	return c.unb_is_boolean_function(x.t, node, 0, mut x.types, mut visited) or { false }
}

// uncbn_is_boolean_function_definition ports isBooleanFunctionDefinition.
fn (mut c Checker) uncbn_is_boolean_function_definition(mut x UncbnContext, definition UncbnDefinition) bool {
	return definition.kind == .function_name && c.uncbn_is_function(x, definition.node)
		&& c.uncbn_is_boolean_function_value(mut x, definition.node)
}

// uncbn_is_boolean_function_reference is isBooleanFunctionReference(node, context).
fn (mut c Checker) uncbn_is_boolean_function_reference(mut x UncbnContext, node int) bool {
	mut visited := map[int]bool{}
	return c.unb_is_boolean_function_reference(x.t, node, 0, mut x.types, mut visited) or { false }
}

// uncbn_is_boolean_returning_reference ports isBooleanReturningFunctionReference.
fn (mut c Checker) uncbn_is_boolean_returning_reference(mut x UncbnContext, node int) bool {
	if !un_is_type(x.t, node, .identifier) {
		return false
	}
	v := c.unb_find_variable(x.root, x.t, node)
	if v < 0 || c.uncbn_has_write(x, v) {
		return false
	}
	definitions := c.uncbn_definitions(x, v)
	functions := uncbn_function_definitions(x.t, definitions)
	if functions.len > 0 {
		if c.uncbn_has_generator(x, definitions) {
			return false
		}
		for definition in functions {
			if definition.node < 0 || !c.uncbn_has_boolean_return(mut x, definition.node) {
				return false
			}
		}
		return true
	}
	if definitions.len != 1 {
		return false
	}
	definition := definitions[0]
	annotation := unnames_child(x.t, definition.name, .type_annotation)
	if annotation >= 0 {
		return c.uncbn_is_boolean_returning_annotation(mut x, annotation, c.unb_scope_of(x.root, x.t,
			definition.name))
	}
	if definition.kind == .function_name {
		return definition.node >= 0 && !unnames_flag(x.t, definition.node, .generator)
			&& c.uncbn_has_boolean_return(mut x, definition.node)
	}
	init := unnames_child(x.t, definition.node, .init)
	return definition.kind == .variable && definition.parent_kind == 'const'
		&& c.uncbn_is_function(x, init) && !unnames_flag(x.t, init, .generator)
		&& c.uncbn_has_boolean_return(mut x, init)
}

// uncbn_function_state ports getFunctionBooleanState.
fn (mut c Checker) uncbn_function_state(mut x UncbnContext, node int, mut visited map[int]bool) string {
	if node < 0 || c.svelte_wrapper_function(x.t, node) {
		return uncbn_unknown
	}
	if unnames_flag(x.t, node, .generator) {
		return uncbn_non_boolean
	}
	is_async := unnames_flag(x.t, node, .async)
	if annotation := c.uncbn_jsdoc_return(x, node) {
		state := if is_async {
			uncbn_unknown
		} else {
			unb_jsdoc_boolean_state(annotation, true, false)
		}
		return if state == uncbn_unknown {
			c.uncbn_return_information(mut x, node, false)
		} else {
			state
		}
	}
	scope := c.unb_scope_of(x.root, x.t, node)
	return_type := unnames_child(x.t, node, .return_type)
	// A function can return a promise without being async.
	promised := c.uncbn_promised_return_state(mut x, return_type, scope)
	if promised != uncbn_unknown {
		return promised
	}
	if c.uncbn_has_unresolved(mut x, return_type, uncbn_state(true, true), scope, false) {
		return c.uncbn_return_information(mut x, node, true)
	}
	direct := if is_async {
		uncbn_unknown
	} else {
		c.uncbn_annotation_state(mut x, return_type, scope, uncbn_state(false, true))
	}
	if direct == uncbn_boolean {
		return uncbn_boolean
	}
	if c.uncbn_promised_annotation_state(mut x, return_type, scope, uncbn_state(false, true)) == uncbn_boolean {
		return uncbn_unknown
	}
	information := if is_async {
		uncbn_unknown
	} else {
		c.uncbn_type_information(mut x, node, true, true)
	}
	if information == uncbn_boolean {
		return uncbn_boolean
	}
	returned := c.uncbn_return_information(mut x, node, false)
	if returned != uncbn_unknown {
		return returned
	}
	nullable := c.uncbn_return_information(mut x, node, true)
	if nullable != uncbn_unknown {
		return if nullable == uncbn_non_boolean { uncbn_non_boolean } else { uncbn_unknown }
	}
	if direct != uncbn_unknown {
		return direct
	}
	if is_async && c.uncbn_has_nullable_type(mut x, node) {
		return uncbn_unknown
	}
	if information != uncbn_unknown {
		return information
	}
	return c.uncbn_body_state(mut x, node, mut visited)
}

// uncbn_body_state ports getFunctionBodyBooleanState.
fn (mut c Checker) uncbn_body_state(mut x UncbnContext, node int, mut visited map[int]bool) string {
	body := unnames_child(x.t, node, .body)
	if body < 0 {
		return uncbn_unknown
	}
	returned := unb_function_return_expression(x.t, node)
	if returned >= 0 {
		return c.uncbn_expression_state(mut x, returned, mut visited, false)
	}
	statements := x.t.list(body, .body) or { []int{} }
	return if statements.len == 0
		|| (statements.len == 1 && x.t.typ(statements[0]) == .return_statement) {
		uncbn_non_boolean
	} else {
		uncbn_unknown
	}
}

// ---- expressions

// uncbn_is_boolean_expression is isBooleanExpression(node, context, visitedVariables).
fn (mut c Checker) uncbn_is_boolean_expression(mut x UncbnContext, node int, mut visited map[int]bool) bool {
	return c.unb_isb_expression(x.t, node, 0, mut x.types, mut visited) or { false }
}

// uncbn_is_boolean_alone is isBooleanExpression(node, context).
fn (mut c Checker) uncbn_is_boolean_alone(mut x UncbnContext, node int) bool {
	mut visited := map[int]bool{}
	return c.uncbn_is_boolean_expression(mut x, node, mut visited)
}

// uncbn_is_boolean_value ports isBooleanValue.
fn (mut c Checker) uncbn_is_boolean_value(mut x UncbnContext, node int, mut visited map[int]bool) bool {
	if node < 0 {
		return false
	}
	function := c.uncbn_function_value(x, node)
	if function >= 0 {
		return c.uncbn_is_boolean_function_value(mut x, function)
	}
	if (c.uncbn_is_boolean_function_reference(mut x, node)
		|| c.uncbn_is_boolean_returning_reference(mut x, node)
		|| c.uncbn_return_information(mut x, node, false) == uncbn_boolean)
		&& c.uncbn_expression_state(mut x, node, mut visited, true) == uncbn_boolean {
		return true
	}
	return c.uncbn_is_boolean_alone(mut x, node)
}

// uncbn_known_identifier_state ports getKnownIdentifierBooleanState: none for a name whose variable the
// rule does not know.
fn (mut c Checker) uncbn_known_identifier_state(mut x UncbnContext, node int, mut visited map[int]bool, functions bool) ?string {
	v := c.unb_find_variable(x.root, x.t, node)
	definitions := c.uncbn_definitions(x, v)
	if uncbn_supported(x.t, definitions) == none
		&& uncbn_function_definitions(x.t, definitions).len == 0 {
		return none
	}
	return c.uncbn_variable_state(mut x, v, mut visited, functions)
}

// uncbn_static_state ports getStaticExpressionBooleanState.
fn (mut c Checker) uncbn_static_state(mut x UncbnContext, node int) string {
	if x.t.typ(node) == .identifier {
		return uncbn_unknown
	}
	value := c.unb_static_value_if_no_side_effects(x.root, x.t, node) or { return uncbn_unknown }
	if value.value.kind in [.undefined_, .null_]
		|| c.unb_has_jsdoc_type_reference(x.root, x.t, node) {
		return uncbn_unknown
	}
	return if value.value.kind == .boolean_ { uncbn_boolean } else { uncbn_non_boolean }
}

// uncbn_is_mutable ports hasPotentiallyMutableExpression.
fn (mut c Checker) uncbn_is_mutable(x &UncbnContext, node int) bool {
	if node < 0 {
		return false
	}
	name := if x.t.typ(node) == .member_expression {
		unnames_child(x.t, node, .object)
	} else {
		node
	}
	if !un_is_type(x.t, name, .identifier) {
		return false
	}
	definitions := c.uncbn_definitions(x, c.unb_find_variable(x.root, x.t, name))
	if definitions.len != 1 || definitions[0].kind != .variable {
		return false
	}
	init := unnames_child(x.t, definitions[0].node, .init)
	if name != node {
		return un_is_type(x.t, init, .object_expression)
	}
	return un_is_type(x.t, init, .member_expression) && c.uncbn_is_mutable(x, init)
}

// uncbn_derived_state ports getDerivedExpressionBooleanState.
fn (mut c Checker) uncbn_derived_state(mut x UncbnContext, node int, mut visited map[int]bool, functions bool) string {
	match x.t.typ(node) {
		.identifier {
			return c.uncbn_known_identifier_state(mut x, node, mut visited, functions) or {
				uncbn_unknown
			}
		}
		.await_expression {
			return c.uncbn_expression_state(mut x, unnames_child(x.t, node, .argument), mut visited,
				functions)
		}
		.ts_non_null_expression, .ts_as_expression, .ts_type_assertion, .ts_satisfies_expression {
			return c.uncbn_expression_state(mut x, unnames_child(x.t, node, .expression), mut visited,
				functions)
		}
		.assignment_expression {
			return if (x.t.string_of(node, .operator) or { '' }) == '=' {
				c.uncbn_expression_state(mut x, unnames_child(x.t, node, .right), mut visited, functions)
			} else {
				uncbn_unknown
			}
		}
		.sequence_expression {
			expressions := x.t.list(node, .expressions) or { return uncbn_unknown }
			return c.uncbn_expression_state(mut x, expressions[expressions.len - 1], mut visited,
				functions)
		}
		.conditional_expression {
			return unb_combine_boolean_states([
				c.uncbn_expression_state(mut x, unnames_child(x.t, node, .consequent), mut visited,
					functions),
				c.uncbn_expression_state(mut x, unnames_child(x.t, node, .alternate), mut visited,
					functions),
			])
		}
		else {
			return uncbn_unknown
		}
	}
}

// uncbn_expression_state ports getExpressionBooleanState.
fn (mut c Checker) uncbn_expression_state(mut x UncbnContext, node int, mut visited map[int]bool, functions bool) string {
	if node < 0 || x.depth >= uncbn_max_depth {
		return uncbn_unknown
	}
	x.depth++
	defer {
		x.depth--
	}
	if c.uncbn_is_function(x, node) {
		return if functions {
			c.uncbn_function_state(mut x, node, mut visited)
		} else {
			uncbn_non_boolean
		}
	}
	if x.t.typ(node) == .identifier && (c.unb_has_jsdoc_type_reference(x.root, x.t, node)
		|| c.uncbn_has_call_signatures(mut x, node)) {
		if state := c.uncbn_known_identifier_state(mut x, node, mut visited, functions) {
			return state
		}
	}
	scope := c.unb_scope_of(x.root, x.t, node)
	annotation := unnames_child(x.t, node, .type_annotation)
	if !c.uncbn_has_unresolved(mut x, annotation, uncbn_state(true, true), scope, false) {
		if functions {
			state := c.uncbn_return_information(mut x, node, false)
			if state != uncbn_unknown {
				return state
			}
			if c.uncbn_return_information(mut x, node, true) == uncbn_boolean {
				return uncbn_unknown
			}
		}
		state := c.uncbn_type_information(mut x, node, functions, true)
		if state != uncbn_unknown {
			return state
		}
	}
	from_annotation := c.uncbn_direct_state(mut x, annotation, scope, uncbn_state(functions, true))
	if from_annotation != uncbn_unknown {
		return from_annotation
	}
	if !c.uncbn_is_mutable(x, node) && c.uncbn_is_boolean_expression(mut x, node, mut visited) {
		return uncbn_boolean
	}
	from_value := c.uncbn_static_state(mut x, node)
	if from_value != uncbn_unknown {
		return from_value
	}
	if x.t.typ(node) in uncbn_non_boolean_expressions {
		return uncbn_non_boolean
	}
	return c.uncbn_derived_state(mut x, node, mut visited, functions)
}

// uncbn_fresh_expression_state is getExpressionBooleanState with a new set of visited variables.
fn (mut c Checker) uncbn_fresh_expression_state(mut x UncbnContext, node int, functions bool) string {
	mut visited := map[int]bool{}
	return c.uncbn_expression_state(mut x, node, mut visited, functions)
}

// ---- variables

// uncbn_is_boolean_annotated_value ports isBooleanTypeAnnotatedValue.
fn (mut c Checker) uncbn_is_boolean_annotated_value(mut x UncbnContext, node int) bool {
	annotation := unnames_child(x.t, node, .type_annotation)
	if annotation < 0 {
		documented := c.uncbn_jsdoc_value(x, node) or { return false }
		state := unb_jsdoc_boolean_state(UnbJsdocAnnotation{
			typ: documented.typ
		}, false, true)
		return state == uncbn_boolean || (state == uncbn_unknown
			&& c.uncbn_type_information(mut x, node, true, false) == uncbn_boolean)
	}
	scope := c.unb_scope_of(x.root, x.t, node)
	if c.uncbn_missing_arguments(x, annotation, scope) {
		return false
	}
	return c.uncbn_is_boolean_annotation(mut x, annotation)
		|| c.uncbn_is_boolean_function_like(mut x, annotation, scope)
		|| (!c.uncbn_is_function_annotation(mut x, annotation)
			&& c.uncbn_direct_state(mut x, annotation, scope, uncbn_state(true, false)) == uncbn_boolean)
}

// uncbn_is_boolean_variable ports isBooleanVariable.
fn (mut c Checker) uncbn_is_boolean_variable(mut x UncbnContext, v int, mut visited map[int]bool) bool {
	definitions := c.uncbn_definitions(x, v)
	functions := uncbn_function_definitions(x.t, definitions)
	if functions.len > 0 {
		if c.uncbn_has_generator(x, definitions) {
			return false
		}
		for definition in functions {
			if !c.uncbn_is_boolean_function_definition(mut x, definition) {
				return false
			}
		}
		return true
	}
	definition := uncbn_supported(x.t, definitions) or { return false }
	name := definition.name
	if x.t.node(name, .type_annotation) != none || c.uncbn_jsdoc_value(x, name) != none {
		return c.uncbn_is_boolean_annotated_value(mut x, name)
	}
	if definition.kind == .parameter {
		// A parameter of a Svelte block is of no function.
		if !c.uncbn_is_function(x, definition.node) {
			return false
		}
		parameter := uncbn_find_parameter(x.t, definition.node, name)
		return un_is_type(x.t, parameter, .assignment_pattern)
			&& c.uncbn_is_boolean_alone(mut x, unnames_child(x.t, parameter, .right))
	}
	if !c.uncbn_is_mutable(x, name) && c.uncbn_is_boolean_alone(mut x, name) {
		return true
	}
	if definition.kind == .variable {
		init := unnames_child(x.t, definition.node, .init)
		return !c.uncbn_is_mutable(x, init) && c.uncbn_is_boolean_value(mut x, init, mut visited)
	}
	return c.uncbn_is_boolean_function_definition(mut x, definition)
}

// uncbn_definition_state ports getDefinitionBooleanState.
fn (mut c Checker) uncbn_definition_state(mut x UncbnContext, definition UncbnDefinition, mut visited map[int]bool, functions bool) string {
	if annotation := c.uncbn_jsdoc_value(x, definition.name) {
		state := unb_jsdoc_boolean_state(annotation, true, functions)
		return if state == uncbn_unknown {
			c.uncbn_type_information(mut x, definition.name, functions, true)
		} else {
			state
		}
	}
	from_annotation := c.uncbn_direct_state(mut x, unnames_child(x.t, definition.name, .type_annotation),
		c.unb_scope_of(x.root, x.t, definition.name), uncbn_state(functions, true))
	if from_annotation != uncbn_unknown {
		return from_annotation
	}
	if definition.kind == .parameter {
		if !c.uncbn_is_function(x, definition.node) {
			return uncbn_unknown
		}
		parameter := uncbn_find_parameter(x.t, definition.node, definition.name)
		return if un_is_type(x.t, parameter, .assignment_pattern) {
			c.uncbn_expression_state(mut x, unnames_child(x.t, parameter, .right), mut visited,
				functions)
		} else {
			uncbn_unknown
		}
	}
	if definition.kind == .variable {
		if un_is_type(x.t, unnames_parent(x.t, unnames_parent(x.t, definition.node)), .for_in_statement) {
			return uncbn_non_boolean
		}
		return c.uncbn_expression_state(mut x, unnames_child(x.t, definition.node, .init), mut
			visited, functions)
	}
	return if functions {
		c.uncbn_function_state(mut x, definition.node, mut visited)
	} else {
		uncbn_non_boolean
	}
}

// uncbn_has_write_expression tells whether `reference.writeExpr` has a value: the write of an update has
// none, nor those the parsers of Svelte and Vue add.
fn uncbn_has_write_expression(t &estree.EsTree, reference ScopeReference, identifier int) bool {
	if !reference.write || reference.virtual || reference.vue_template || reference.svelte_bind {
		return false
	}
	mut parent := unnames_parent(t, identifier)
	for parent >= 0 && (t.typ(parent) in uncbn_ts_wrappers || t.typ(parent) == .ts_non_null_expression) {
		parent = t.nodes[parent].parent
	}
	return !un_is_type(t, parent, .update_expression)
}

// uncbn_write_state ports getReferenceWriteBooleanState.
fn (mut c Checker) uncbn_write_state(mut x UncbnContext, identifier int, mut visited map[int]bool, functions bool) string {
	parent := unnames_parent(x.t, identifier)
	if parent < 0 {
		return uncbn_unknown
	}
	operator := x.t.string_of(parent, .operator) or { '' }
	is_assignment := x.t.typ(parent) == .assignment_expression
	if x.t.typ(parent) in [.for_in_statement, .update_expression]
		|| (is_assignment && operator !in ['=', '&&=', '||=', '??=']) {
		return uncbn_non_boolean
	}
	return if is_assignment {
		c.uncbn_expression_state(mut x, unnames_child(x.t, parent, .right), mut visited, functions)
	} else {
		uncbn_unknown
	}
}

// uncbn_variable_state ports getVariableBooleanState.
fn (mut c Checker) uncbn_variable_state(mut x UncbnContext, v int, mut visited map[int]bool, functions bool) string {
	if v < 0 || visited[v] {
		return uncbn_unknown
	}
	visited[v] = true
	defer {
		visited.delete(v)
	}
	definitions := c.uncbn_definitions(x, v)
	overloads := uncbn_function_definitions(x.t, definitions)
	mut result := uncbn_unknown
	if overloads.len > 0 {
		if !functions || c.uncbn_has_generator(x, definitions) {
			result = uncbn_non_boolean
		} else {
			mut states := []string{}
			for definition in overloads {
				states << c.uncbn_function_state(mut x, definition.node, mut visited)
			}
			result = unb_combine_boolean_states(states)
		}
	} else {
		definition := uncbn_supported(x.t, definitions) or { return uncbn_unknown }
		result = c.uncbn_definition_state(mut x, definition, mut visited, functions)
	}
	tree := c.scope_tree(x.root)
	mut write_states := []string{}
	for r in tree.variables[v].references {
		reference := tree.references[r]
		identifier := c.un_reference_node(x.t, reference.identifier) or { continue }
		parent := unnames_parent(x.t, identifier)
		if uncbn_has_write_expression(x.t, reference, identifier)
			|| un_is_type(x.t, parent, .for_in_statement)
			|| un_is_type(x.t, parent, .update_expression) {
			write_states << c.uncbn_write_state(mut x, identifier, mut visited, functions)
		}
	}
	if write_states.len > 0 {
		write_states << result
		result = if uncbn_non_boolean in write_states {
			uncbn_non_boolean
		} else {
			unb_combine_boolean_states(write_states)
		}
	}
	if result == uncbn_unknown && functions
		&& c.uncbn_is_boolean_variable(mut x, v, mut visited) {
		return uncbn_boolean
	}
	return result
}

// uncbn_fresh_variable_state is getVariableBooleanState(variable, context).
fn (mut c Checker) uncbn_fresh_variable_state(mut x UncbnContext, v int) string {
	mut visited := map[int]bool{}
	return c.uncbn_variable_state(mut x, v, mut visited, true)
}

// ---- React and Vue

fn uncbn_is_hook_name(name string) bool {
	return name == 'use'
		|| (name.len > 3 && name.starts_with('use') && (name[3].is_digit() || name[3].is_capital()))
}

fn uncbn_is_function_jsdoc(typ UnbJsdocType) bool {
	return typ.kind == 'function'
}

// uncbn_is_hook ports isReactHookFunctionBinding.
fn (mut c Checker) uncbn_is_hook(mut x UncbnContext, name string, definitions []UncbnDefinition) bool {
	if name == 'use' || !uncbn_is_hook_name(name) {
		return false
	}
	if uncbn_function_definitions(x.t, definitions).len > 0 {
		return true
	}
	definition := uncbn_supported(x.t, definitions) or { return false }
	if definition.kind == .function_name {
		return c.uncbn_is_function(x, definition.node)
	}
	if definition.kind != .variable {
		return false
	}
	init := unnames_child(x.t, definition.node, .init)
	if c.uncbn_function_value(x, init) >= 0 || c.uncbn_is_boolean_function_reference(mut x, init)
		|| c.uncbn_is_boolean_returning_reference(mut x, init)
		|| c.uncbn_is_callable(mut x, unnames_child(x.t, definition.name, .type_annotation), c.unb_scope_of(x.root, x.t, definition.name), [], uncbn_state(true, true)) {
		return true
	}
	if annotation := c.unb_jsdoc_type_annotation(x.root, x.t, definition.name) {
		if c.unb_jsdoc_kind(annotation, UnbTypeOptions{
			allow_nullish_in_mixed_union: true
			target_jsdoc_hook:            uncbn_is_function_jsdoc
		}) == .target {
			return true
		}
	}
	return c.uncbn_has_call_signatures(mut x, definition.name)
}

// uncbn_checked_name ports getNameForPrefixCheck.
fn (mut c Checker) uncbn_checked_name(mut x UncbnContext, name string, definitions []UncbnDefinition) string {
	if !c.uncbn_is_hook(mut x, name, definitions) {
		return name
	}
	hook := name[3..]
	return if uncbn_is_screaming_case(hook) { hook } else { unnames_lower_first(hook) }
}

// uncbn_is_use_ref_call ports isReactUseReferenceCall.
fn uncbn_is_use_ref_call(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .call_expression) {
		return false
	}
	callee := unnames_child(t, node, .callee)
	if un_is_type(t, callee, .identifier) {
		return unnames_name(t, callee) == 'useRef'
	}
	object := unnames_child(t, callee, .object)
	property := unnames_child(t, callee, .property)
	return un_is_type(t, callee, .member_expression) && !unnames_flag(t, callee, .computed)
		&& !unnames_flag(t, callee, .optional) && un_is_type(t, object, .identifier)
		&& unnames_name(t, object) == 'React' && un_is_type(t, property, .identifier)
		&& unnames_name(t, property) == 'useRef'
}

// uncbn_is_boolean_react_reference ports isBooleanReactReferenceVariable.
fn (mut c Checker) uncbn_is_boolean_react_reference(mut x UncbnContext, v int, name string, definitions []UncbnDefinition) bool {
	definition := uncbn_supported(x.t, definitions) or { return false }
	init := unnames_child(x.t, definition.node, .init)
	if definition.kind != .variable || c.uncbn_has_write(x, v)
		|| !uncbn_has_react_reference_suffix(name) || !uncbn_is_use_ref_call(x.t, init) {
		return false
	}
	return c.uncbn_fresh_expression_state(mut x, uncbn_first_argument(x.t, init), false) == uncbn_boolean
}

fn uncbn_first_argument(t &estree.EsTree, call int) int {
	arguments := t.list(call, .arguments) or { return -1 }
	return if arguments.len > 0 { arguments[0] } else { -1 }
}

// uncbn_is_vue_function ports isDirectVueFunctionReference: `ref` or `computed` imported from vue, or a
// global.
fn (mut c Checker) uncbn_is_vue_function(x &UncbnContext, node int) bool {
	t := x.t
	for definition in c.uncbn_definitions(x, c.unb_find_variable(x.root, t, node)) {
		declaration := unnames_parent(t, definition.node)
		imported := unnames_child(t, definition.node, .imported)
		if definition.kind == .import_binding
			&& un_is_type(t, definition.node, .import_specifier)
			&& un_is_type(t, declaration, .import_declaration)
			&& (t.string_of(unnames_child(t, declaration, .source), .value) or { '' }) == 'vue'
			&& un_is_type(t, imported, .identifier) && unnames_name(t, imported) == unnames_name(t, node) {
			continue
		}
		if !uncbn_is_in_declare_context(t, definition.node) {
			return false
		}
	}
	return true
}

// uncbn_is_boolean_vue_reference ports isBooleanVueReferenceVariable.
fn (mut c Checker) uncbn_is_boolean_vue_reference(mut x UncbnContext, v int, definitions []UncbnDefinition) bool {
	t := x.t
	definition := uncbn_supported(t, definitions) or { return false }
	call := unnames_child(t, definition.node, .init)
	callee := unnames_child(t, call, .callee)
	if definition.kind != .variable || !un_is_type(t, call, .call_expression)
		|| !un_is_type(t, callee, .identifier) || !c.uncbn_is_vue_function(x, callee)
		|| c.uncbn_has_write(x, v) {
		return false
	}
	argument := uncbn_first_argument(t, call)
	name := unnames_name(t, callee)
	if name == 'ref' {
		return c.uncbn_fresh_expression_state(mut x, argument, false) == uncbn_boolean
	}
	if name != 'computed' {
		return false
	}
	mut getter := argument
	for getter >= 0 && (t.typ(getter) in uncbn_ts_wrappers || t.typ(getter) == .ts_non_null_expression) {
		getter = unnames_child(t, getter, .expression)
	}
	if !(c.uncbn_is_function(x, getter) && !unnames_flag(t, getter, .async)
		&& !unnames_flag(t, getter, .generator))
		&& !c.uncbn_is_boolean_function_reference(mut x, getter) {
		return false
	}
	return c.uncbn_getter_state(mut x, getter) == uncbn_boolean
		&& c.uncbn_fresh_expression_state(mut x, argument, true) == uncbn_boolean
}

// ---- wrappers

// uncbn_member_name ports getConfiguredMemberName: the member of the wrapper type that has its value.
fn (mut c Checker) uncbn_member_name(x &UncbnContext, typ TypeResponse, mut visited map[int]bool) !string {
	if typ.is_null() {
		return ''
	}
	non_nullable := c.uncbn_non_nullable(typ)!
	if non_nullable.id != typ.id {
		return c.uncbn_member_name(x, non_nullable, mut visited)
	}
	if visited[typ.id] {
		return ''
	}
	visited[typ.id] = true
	mut symbols := []string{}
	if typ.symbol != 0 {
		symbols << c.symbol_of(typ)!.name
	}
	if typ.alias_symbol != 0 {
		symbols << c.alias_symbol_of(typ)!.name
	}
	if typ.object_flags & object_flag_reference != 0 && typ.target != 0 {
		target := c.target_of(typ)!
		if target.symbol != 0 {
			symbols << c.symbol_of(target)!.name
		}
	}
	for symbol in symbols {
		if member := x.wrappers[symbol] {
			return member
		}
	}
	mut others := []TypeResponse{}
	if unc_is_type_parameter_type(typ) {
		return c.uncbn_member_name(x, c.base_constraint(typ)!, mut visited)
	}
	if typ.flags & type_flag_intersection != 0 {
		others << c.members_of(typ)!
	}
	if typ.object_flags & uncbn_object_flag_mapped != 0 && typ.alias_symbol != 0 {
		others << c.client.alias_type_arguments_of_type(c.snapshot, c.project, typ.id)!
	}
	others << c.unb_ts_base_types(typ)!
	for other in others {
		member := c.uncbn_member_name(x, other, mut visited)!
		if member != '' {
			return member
		}
	}
	return ''
}

// uncbn_wrapped_value_state ports getBooleanValueState.
fn (mut c Checker) uncbn_wrapped_value_state(typ TypeResponse, at SymbolLocation) !string {
	non_nullable := c.uncbn_non_nullable(typ)!
	mut states := [c.uncbn_classify(non_nullable, false, [])!]
	promised := c.uncbn_promised(non_nullable, at)!
	mut promised_states := []string{}
	for part in promised {
		if promised.len == 1 || !unc_is_nullish_type(part) {
			promised_states << c.uncbn_classify(part, false, [])!
		}
	}
	states << unb_combine_boolean_states(promised_states)
	return if uncbn_boolean in states {
		uncbn_boolean
	} else if uncbn_non_boolean in states {
		uncbn_non_boolean
	} else {
		uncbn_unknown
	}
}

// uncbn_wrapper_state ports getBooleanWrapperTypeState and getBooleanWrapperMemberState.
fn (mut c Checker) uncbn_wrapper_state(x &UncbnContext, typ TypeResponse, at SymbolLocation) !string {
	non_nullable := c.uncbn_non_nullable(typ)!
	if non_nullable.id != typ.id {
		return c.uncbn_wrapper_state(x, non_nullable, at)
	}
	if typ.flags & type_flag_union != 0 {
		mut states := []string{}
		for member in c.members_of(typ)! {
			states << c.uncbn_wrapper_state(x, member, at)!
		}
		return unb_combine_boolean_states(states)
	}
	mut visited := map[int]bool{}
	member := c.uncbn_member_name(x, typ, mut visited)!
	if member == '' {
		return uncbn_unknown
	}
	property := c.property(typ, member)!
	if property.is_null() {
		return uncbn_non_boolean
	}
	member_type := c.symbol_type(property.id)!
	signatures := c.signatures_of(member_type, signature_kind_call)!
	if signatures.len == 0 {
		return c.uncbn_wrapped_value_state(member_type, at)
	}
	mut states := []string{}
	for signature in signatures {
		states << c.uncbn_wrapped_value_state(c.return_type(signature.id)!, at)!
	}
	return unb_combine_boolean_states(states)
}

// uncbn_wrapper_variable_state ports getBooleanWrapperVariableState.
fn (mut c Checker) uncbn_wrapper_variable_state(mut x UncbnContext, v int, definitions []UncbnDefinition) string {
	definition := uncbn_supported(x.t, definitions) or { return uncbn_unknown }
	if x.wrappers.len == 0 || definition.kind !in [.variable, .parameter]
		|| c.uncbn_has_write(x, v) {
		return uncbn_unknown
	}
	typ := c.uncbn_type(mut x, definition.name) or { return uncbn_unknown }
	at := c.symbol_location(x.t.ts_node(definition.name) or { return uncbn_unknown })
	return c.uncbn_wrapper_state(x, typ, at) or { uncbn_unknown }
}

// ---- members

// uncbn_property_name ports getBooleanPropertyName.
fn (mut c Checker) uncbn_property_name(x &UncbnContext, node int) string {
	t := x.t
	if t.typ(node) == .ts_parameter_property {
		name := uncbn_parameter_property_name(t, node)
		return if un_is_type(t, name, .identifier) { unnames_name(t, name) } else { '' }
	}
	key := unnames_child(t, node, .key)
	if key < 0 {
		return ''
	}
	if !unnames_flag(t, node, .computed) && t.typ(key) in [.identifier, .private_identifier] {
		return unnames_name(t, key)
	}
	if t.typ(key) == .literal {
		if value := t.string_of(key, .value) {
			return value
		}
	}
	if t.typ(node) !in [.property, .method_definition, .property_definition] {
		return ''
	}
	return c.un_property_name_in(t, node) or { '' }
}

// uncbn_getter_state ports getGetterBooleanState.
fn (mut c Checker) uncbn_getter_state(mut x UncbnContext, node int) string {
	if x.t.typ(node) == .identifier {
		return c.uncbn_fresh_variable_state(mut x, c.unb_find_variable(x.root, x.t, node))
	}
	scope := c.unb_scope_of(x.root, x.t, node)
	return_type := unnames_child(x.t, node, .return_type)
	if x.t.typ(node) == .ts_method_signature {
		return c.uncbn_direct_state(mut x, return_type, scope, uncbn_state(false, false))
	}
	mut is_documented := false
	mut state := uncbn_unknown
	if annotation := c.unb_jsdoc_return_type(x.root, x.t, node) {
		is_documented = true
		state = unb_jsdoc_boolean_state(annotation, true, false)
	} else {
		state = c.uncbn_annotation_state(mut x, return_type, scope, uncbn_state(false, true))
	}
	if state != uncbn_unknown {
		return state
	}
	state = c.uncbn_getter_information(mut x, node) or { uncbn_unknown }
	if state != uncbn_unknown || is_documented {
		return state
	}
	mut visited := map[int]bool{}
	return c.uncbn_body_state(mut x, node, mut visited)
}

fn (mut c Checker) uncbn_getter_information(mut x UncbnContext, node int) !string {
	if !x.typed {
		return uncbn_unknown
	}
	span := c.unnames_span(x.t, node) or { return uncbn_unknown }
	c.resolve_spans([span], x.types.abs_path, mut x.types.stats)!
	handle := c.nodes.handle(span.key) or { return uncbn_unknown }
	signature := c.client.signature_from_declaration(c.snapshot, c.project, handle)!
	return if signature.id == 0 {
		uncbn_unknown
	} else {
		c.uncbn_classify(c.return_type(signature.id)!, false, [])!
	}
}

fn uncbn_kind(t &estree.EsTree, node int) string {
	return t.string_of(node, .kind) or { '' }
}

// uncbn_member_value is `node.value ?? node`.
fn uncbn_member_value(t &estree.EsTree, node int) int {
	value := unnames_child(t, node, .value)
	return if value >= 0 { value } else { node }
}

fn uncbn_is_object_property(t &estree.EsTree, node int) bool {
	return t.typ(node) == .property && un_is_type(t, unnames_parent(t, node), .object_expression)
}

// uncbn_is_boolean_property ports isBooleanProperty.
fn (mut c Checker) uncbn_is_boolean_property(mut x UncbnContext, node int) bool {
	t := x.t
	mut visited := map[int]bool{}
	if t.typ(node) == .ts_parameter_property {
		return c.uncbn_is_boolean_variable(mut x, c.unb_find_variable(x.root, t, uncbn_parameter_property_name(t,
			node)), mut visited)
	}
	if uncbn_kind(t, node) == 'get' {
		return c.uncbn_getter_state(mut x, uncbn_member_value(t, node)) == uncbn_boolean
	}
	if t.typ(node) == .property && !uncbn_is_object_property(t, node) {
		return false
	}
	if t.typ(node) == .property || t.typ(node) in unnames_property_definitions {
		return if t.node(node, .type_annotation) != none || c.uncbn_jsdoc_value(x, node) != none {
			c.uncbn_is_boolean_annotated_value(mut x, node)
		} else {
			c.uncbn_is_boolean_value(mut x, unnames_child(t, node, .value), mut visited)
		}
	}
	if t.typ(node) in uncbn_method_definitions {
		return uncbn_kind(t, node) !in ['constructor', 'set']
			&& c.uncbn_is_boolean_function_value(mut x, unnames_child(t, node, .value))
	}
	if t.typ(node) == .ts_property_signature {
		return c.uncbn_is_boolean_annotated_value(mut x, node)
	}
	scope := c.unb_scope_of(x.root, t, node)
	return_type := unnames_child(t, node, .return_type)
	return c.uncbn_direct_state(mut x, return_type, scope, uncbn_state(false, false)) == uncbn_boolean
		|| c.uncbn_promised_return_state(mut x, return_type, scope) == uncbn_boolean
}

// uncbn_explicit_property_state ports getExplicitPropertyBooleanState.
fn (mut c Checker) uncbn_explicit_property_state(mut x UncbnContext, node int) string {
	t := x.t
	if t.typ(node) == .ts_parameter_property {
		return c.uncbn_fresh_variable_state(mut x, c.unb_find_variable(x.root, t, uncbn_parameter_property_name(t,
			node)))
	}
	if uncbn_kind(t, node) == 'get' {
		return c.uncbn_getter_state(mut x, uncbn_member_value(t, node))
	}
	if t.typ(node) == .property && !uncbn_is_object_property(t, node) {
		return uncbn_unknown
	}
	scope := c.unb_scope_of(x.root, t, node)
	if t.typ(node) == .property || t.typ(node) in unnames_property_definitions {
		if annotation := c.uncbn_jsdoc_value(x, node) {
			state := unb_jsdoc_boolean_state(annotation, true, true)
			return if state == uncbn_unknown {
				c.uncbn_type_information(mut x, node, true, true)
			} else {
				state
			}
		}
		value := unnames_child(t, node, .value)
		if unnames_flag(t, node, .shorthand) {
			return c.uncbn_fresh_variable_state(mut x, c.unb_find_variable(x.root, t, value))
		}
		annotation := unnames_child(t, node, .type_annotation)
		return if annotation >= 0 {
			c.uncbn_direct_state(mut x, annotation, scope, uncbn_state(true, true))
		} else {
			c.uncbn_fresh_expression_state(mut x, value, true)
		}
	}
	if t.typ(node) in uncbn_method_definitions {
		if uncbn_kind(t, node) in ['constructor', 'set'] {
			return uncbn_unknown
		}
		mut visited := map[int]bool{}
		return c.uncbn_function_state(mut x, unnames_child(t, node, .value), mut visited)
	}
	if t.typ(node) == .ts_property_signature {
		return c.uncbn_direct_state(mut x, unnames_child(t, node, .type_annotation), scope, uncbn_state(true,
			false))
	}
	return_type := unnames_child(t, node, .return_type)
	promised := c.uncbn_promised_return_state(mut x, return_type, scope)
	if promised == uncbn_unknown
		&& !c.uncbn_has_unresolved(mut x, return_type, uncbn_state(true, true), scope, false)
		&& c.uncbn_promised_annotation_state(mut x, return_type, scope, uncbn_state(false, true)) != uncbn_boolean
		&& !c.uncbn_is_promised(mut x, return_type, scope, [], uncbn_state(true, true)) {
		return c.uncbn_annotation_state(mut x, return_type, scope, uncbn_state(false, false))
	}
	return promised
}

// uncbn_property_state ports getPropertyBooleanState.
fn (mut c Checker) uncbn_property_state(mut x UncbnContext, node int) string {
	state := c.uncbn_explicit_property_state(mut x, node)
	return if state == uncbn_unknown && c.uncbn_is_boolean_property(mut x, node) {
		uncbn_boolean
	} else {
		state
	}
}

struct UncbnModuleName {
	name        string
	kind        string
	is_declared bool
}

fn uncbn_name_parts(t &estree.EsTree, node int) []string {
	if node < 0 {
		return []
	}
	if t.typ(node) == .identifier {
		return [unnames_name(t, node)]
	}
	if t.typ(node) == .literal {
		return [t.string_of(node, .value) or { '' }]
	}
	mut out := uncbn_name_parts(t, unnames_child(t, node, .left))
	out << uncbn_name_parts(t, unnames_child(t, node, .right))
	return out
}

// uncbn_module_path ports getTypeScriptModulePath: the modules and namespaces around a node, the outer
// one first.
fn uncbn_module_path(t &estree.EsTree, from int) []UncbnModuleName {
	mut path := []UncbnModuleName{}
	mut node := from
	for node >= 0 {
		if t.typ(node) == .ts_module_declaration {
			id := unnames_child(t, node, .id)
			kind := if unnames_flag(t, node, .global_) {
				'global'
			} else if un_is_type(t, id, .literal) {
				'module'
			} else {
				'namespace'
			}
			is_declared := unnames_flag(t, node, .declare_)
			mut parts := uncbn_name_parts(t, id).map(UncbnModuleName{it, kind, is_declared})
			parts << path
			path = parts.clone()
		}
		node = t.nodes[node].parent
	}
	return path
}

// uncbn_member_key is what tells the reports of the members with the same name in the same class,
// object or interface: getMemberReportIdentity and getMemberReportKey. The declarations of an interface
// are one.
fn (mut c Checker) uncbn_member_key(x &UncbnContext, node int, name string) string {
	t := x.t
	parent := unnames_parent(t, node)
	mut owner := 'n${parent}'
	mut qualified := ''
	declaration := unnames_parent(t, parent)
	if t.typ(node) in uncbn_signatures && un_is_type(t, declaration, .ts_interface_declaration) {
		interface_name := unnames_name(t, unnames_child(t, declaration, .id))
		holder := unnames_parent(t, declaration)
		path := uncbn_module_path(t, holder)
		if path.len > 0 && !un_is_type(t, holder, .export_named_declaration)
			&& path.all(it.kind == 'namespace' && !it.is_declared) {
			owner = 'n${holder}'
			qualified = interface_name
		} else {
			mut lexical := -1
			if path.all(it.kind == 'namespace') {
				tree := c.scope_tree(x.root)
				lexical = tree.find_variable(c.unb_scope_of(x.root, t, node), if path.len > 0 {
					path[0].name
				} else {
					interface_name
				}, -1)
			}
			if lexical >= 0 || path.len > 0 {
				owner = if lexical >= 0 {
					'v${lexical}'
				} else {
					'p' + path.map('${it.kind}:${it.name}').join('/')
				}
				mut parts := path.map(it.name)
				parts << interface_name
				qualified = parts.join('.')
			}
		}
	}
	is_static := unnames_flag(t, node, .static_)
	is_private := un_is_type(t, unnames_child(t, node, .key), .private_identifier)
	return '${owner} ${qualified}:${name}:${is_static}:${is_private}'
}

// UncbnMemberReport joins the overloads and declarations of a member.
struct UncbnMemberReport {
mut:
	is_reported bool
	states      []string
	nodes       []int
}

// ---- the fix and the suggestions

// uncbn_is_exported ports the isExportedIdentifier of the rule.
fn uncbn_is_exported(t &estree.EsTree, identifier int) bool {
	parent := unnames_parent(t, identifier)
	if parent < 0 || unnames_child(t, parent, .id) != identifier {
		return false
	}
	holder := unnames_parent(t, parent)
	if t.typ(parent) == .variable_declarator {
		return un_is_type(t, holder, .variable_declaration)
			&& un_is_type(t, unnames_parent(t, holder), .export_named_declaration)
	}
	return t.typ(parent) == .function_declaration && un_is_type(t, holder, .export_named_declaration)
}

// uncbn_is_parameter_property ports isParameterPropertyDefinition.
fn uncbn_is_parameter_property(t &estree.EsTree, definition UncbnDefinition) bool {
	return definition.kind == .parameter
		&& (t.list(definition.node, .params) or { []int{} }).any(t.typ(it) == .ts_parameter_property
			&& un_same_range(t, uncbn_parameter_property_name(t, it), definition.name))
}

// uncbn_suggestions ports getSuggestions: a new name for each prefix; none when the variable cannot be
// renamed.
fn (mut c Checker) uncbn_suggestions(mut x UncbnContext, v int, name string, checked string, definition UncbnDefinition, identifiers []int) ![]Suggestion {
	tree := c.scope_tree(x.root)
	if identifiers.any(uncbn_is_exported(x.t, it) || x.t.typ(it) == .jsx_identifier)
		|| tree.variables[v].references.any(tree.references[it].vue_template)
		|| uncbn_is_parameter_property(x.t, definition) {
		return []
	}
	mut scopes := []int{}
	for reference in tree.variables[v].references {
		if tree.references[reference].from !in scopes {
			scopes << tree.references[reference].from
		}
	}
	if tree.variables[v].scope !in scopes {
		scopes << tree.variables[v].scope
	}
	name_range := if definition.kind == .parameter {
		c.unb_jsdoc_parameter_name_range(x.t, c.un_tokens(x.t), definition.name)
	} else {
		?UnbRange(none)
	}
	mut out := []Suggestion{}
	for prefix in x.prefixes {
		replacement := un_available_variable_name(tree, uncbn_hook_replacement(name, checked, prefix),
			scopes, unnames_any_name) or { continue }
		mut fixes := c.unnames_rename(x.t, identifiers, replacement)
		if place := name_range {
			fixes << fix_replace_range(place.start, place.end, replacement)
		}
		_, fix := c.merge_fixes(fixes)!
		out << Suggestion{
			message_id: 'rename'
			data:       {
				'replacement': replacement
			}
			fix:        fix
		}
	}
	return out
}

// uncbn_can_fix ports isAutofixableVariable.
fn (mut c Checker) uncbn_can_fix(mut x UncbnContext, v int, definition UncbnDefinition, identifiers []int) bool {
	t := x.t
	tree := c.scope_tree(x.root)
	init := unnames_child(t, definition.node, .init)
	if tree.scopes[tree.variables[v].scope].kind == .global || definition.kind != .variable
		|| uncbn_is_in_declare_context(t, definition.node)
		|| c.uncbn_function_value(x, init) >= 0 {
		return false
	}
	for identifier in identifiers {
		parent := unnames_parent(t, identifier)
		if uncbn_is_exported(t, identifier)
			|| (un_is_type(t, parent, .export_default_declaration)
				&& unnames_child(t, parent, .declaration) == identifier)
			|| (un_is_type(t, parent, .export_specifier)
				&& unnames_child(t, parent, .local) == identifier) {
			return false
		}
	}
	if annotation := c.unb_jsdoc_type_annotation(x.root, t, definition.name) {
		if unb_jsdoc_boolean_state(annotation, false, true) == uncbn_boolean
			&& unb_jsdoc_boolean_state(annotation, false, false) != uncbn_boolean {
			return false
		}
	}
	return !c.uncbn_is_boolean_function_like(mut x, unnames_child(t, definition.name, .type_annotation), c.unb_scope_of(x.root, t, definition.name))
		&& !c.uncbn_is_boolean_function_reference(mut x, init)
		&& !c.uncbn_is_boolean_returning_reference(mut x, init)
		&& c.uncbn_return_information(mut x, init, false) != uncbn_boolean
}

// ---- the rule

// uncbn_check_variable ports checkVariable.
fn (mut c Checker) uncbn_check_variable(mut x UncbnContext, v int, opts UncbnOptions) ?Finding {
	t := x.t
	tree := c.scope_tree(x.root)
	name := tree.variables[v].name
	definitions := c.uncbn_definitions(x, v)
	if definitions.len == 0
		|| (tree.scopes[tree.variables[v].scope].kind == .function_type
			&& uncbn_strip_underscores(name) == '') || unc_matches_any_regexp(name, x.ignore)
		|| definitions.all(uncbn_is_destructured(t, it)) {
		return none
	}
	mode := if uncbn_function_definitions(t, definitions).len > 0 {
		opts.functions
	} else if definition := uncbn_supported(t, definitions) {
		match definition.kind {
			.variable { opts.variables }
			.parameter { opts.arguments }
			else { opts.functions }
		}
	} else {
		UncbnMode.never
	}
	if mode == .never {
		return none
	}
	definition := definitions[0]
	checked := c.uncbn_checked_name(mut x, name, definitions)
	prefix := uncbn_prefix(checked, x.prefixes)
	if prefix != '' {
		mut state := c.uncbn_fresh_variable_state(mut x, v)
		if state != uncbn_boolean {
			wrapped := c.uncbn_wrapper_variable_state(mut x, v, definitions)
			if wrapped != uncbn_unknown {
				state = wrapped
			}
		}
		if state != uncbn_non_boolean
			|| c.uncbn_is_boolean_react_reference(mut x, v, name, definitions)
			|| c.uncbn_is_boolean_vue_reference(mut x, v, definitions) {
			return none
		}
		return Finding{
			stmt:       c.es_tree_position(t, definition.name)
			message_id: 'non-boolean-prefix'
			data:       {
				'name':   checked
				'prefix': prefix
			}
		}
	}
	mut visited := map[int]bool{}
	if mode != .always || !c.uncbn_is_boolean_variable(mut x, v, mut visited)
		|| c.uncbn_fresh_variable_state(mut x, v) == uncbn_non_boolean {
		return none
	}
	identifiers := c.unc_variable_identifiers(x.root, t, v)
	suggestions := c.uncbn_suggestions(mut x, v, name, checked, definition, identifiers) or {
		[]Suggestion{}
	}
	mut finding := Finding{
		stmt:        c.es_tree_position(t, definition.name)
		message_id:  'consistent-boolean-name'
		data:        {
			'name':     checked
			'prefixes': uncbn_format_prefixes(x.prefixes)
		}
		suggestions: suggestions
	}
	if suggestions.len > 0 && c.uncbn_can_fix(mut x, v, definition, identifiers) {
		replacement := uncbn_hook_replacement(name, checked, x.prefixes[0])
		for suggestion in suggestions {
			if suggestion.data['replacement'] == replacement {
				finding = Finding{
					...finding
					has_fix: true
					fix:     suggestion.fix
				}
				break
			}
		}
	}
	return finding
}

// uncbn_member_mode is the option a member is checked with, .never for the nodes that are no member.
fn uncbn_member_mode(t &estree.EsTree, node int, opts UncbnOptions) UncbnMode {
	return match t.typ(node) {
		.property {
			if unnames_flag(t, node, .method) || uncbn_kind(t, node) in ['get', 'set'] {
				opts.methods
			} else {
				opts.fields
			}
		}
		.method_definition, .ts_abstract_method_definition, .ts_method_signature {
			opts.methods
		}
		.property_definition, .accessor_property, .ts_abstract_property_definition,
		.ts_abstract_accessor_property, .ts_parameter_property, .ts_property_signature {
			opts.fields
		}
		else {
			UncbnMode.never
		}
	}
}

fn (mut c Checker) lint_unicorn_consistent_boolean_name(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := uncbn_options(c.rule_options(unicorn_consistent_boolean_name))!
	ignore := c.unc_option_regexps(opts.options, 'ignore')!
	if opts.prefixes.len == 0 {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	mut x := &UncbnContext{
		t:        t
		root:     root
		typed:    c.scope_setup.type_information && c.vue_wrap_text.snippet == unsafe { nil }
		prefixes: opts.prefixes
		wrappers: opts.wrappers.clone()
		ignore:   ignore
		types:    UnbTypeContext{
			root:     root
			abs_path: abs_path
			stats:    unsafe { &stats }
		}
	}
	tree := c.scope_tree(root)
	mut variables := []int{}
	for scope in un_scopes(tree, 0) {
		for v in tree.scopes[scope].variables {
			if tree.variables[v].defs.len > 0 {
				variables << v
			}
		}
	}
	c.uncbn_request_types(x, variables, mut stats)
	for v in variables {
		stats.checked++
		if finding := c.uncbn_check_variable(mut x, v, opts) {
			findings << finding
		}
	}
	if opts.methods == .never && opts.fields == .never {
		stats.eval_ms += ms(sw.elapsed())
		return findings
	}
	mut reports := map[string]UncbnMemberReport{}
	for node in 0 .. t.nodes.len {
		mode := uncbn_member_mode(t, node, opts)
		if mode == .never || uncbn_is_setter(t, node) {
			continue
		}
		stats.checked++
		name := c.uncbn_property_name(x, node)
		if name == '' || unc_matches_any_regexp(name, ignore) {
			continue
		}
		prefix := uncbn_prefix(name, opts.prefixes)
		joined := t.typ(node) in uncbn_method_definitions || t.typ(node) in uncbn_signatures
			|| (t.typ(node) == .property
				&& (unnames_flag(t, node, .method) || uncbn_kind(t, node) == 'get'))
		key := if joined { c.uncbn_member_key(x, node, name) } else { '' }
		if prefix != '' {
			if c.uncbn_property_state(mut x, node) != uncbn_non_boolean {
				continue
			}
			if joined {
				if reports[key].is_reported {
					continue
				}
				reports[key].is_reported = true
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, uncbn_member_name_node(t, node))
				message_id: 'non-boolean-prefix'
				data:       {
					'name':   name
					'prefix': prefix
				}
			}
			continue
		}
		if mode != .always {
			continue
		}
		if joined {
			reports[key].states << c.uncbn_property_state(mut x, node)
			reports[key].nodes << node
			continue
		}
		if c.uncbn_is_boolean_property(mut x, node)
			&& c.uncbn_explicit_property_state(mut x, node) != uncbn_non_boolean {
			findings << c.uncbn_member_finding(t, node, name, opts.prefixes)
		}
	}
	for _, report in reports {
		if report.nodes.len == 0 {
			continue
		}
		// The signatures of an overloaded method count, and not its implementation.
		mut implementations := []int{}
		mut has_overload := false
		for index, node in report.nodes {
			if t.typ(node) in uncbn_method_definitions {
				if un_is_type(t, unnames_child(t, node, .value), .ts_empty_body_function_expression) {
					has_overload = true
				} else {
					implementations << index
				}
			}
		}
		mut states := []string{}
		for index, state in report.states {
			if !has_overload || index !in implementations {
				states << state
			}
		}
		if unb_combine_boolean_states(states) == uncbn_boolean {
			node := report.nodes[0]
			findings << c.uncbn_member_finding(t, node, c.uncbn_property_name(x, node), opts.prefixes)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn uncbn_member_name_node(t &estree.EsTree, node int) int {
	key := unnames_child(t, node, .key)
	return if key >= 0 { key } else { uncbn_parameter_property_name(t, node) }
}

fn (mut c Checker) uncbn_member_finding(t &estree.EsTree, node int, name string, prefixes []string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, uncbn_member_name_node(t, node))
		message_id: 'consistent-boolean-name'
		data:       {
			'name':     name
			'prefixes': uncbn_format_prefixes(prefixes)
		}
	}
}

// uncbn_request_types asks tsgo at once for the types the rule needs of every variable: those of the
// names without annotation, of their initializers and of the functions.
fn (mut c Checker) uncbn_request_types(x &UncbnContext, variables []int, mut stats Stats) {
	if !x.typed {
		return
	}
	mut spans := []Span{}
	for v in variables {
		for definition in c.uncbn_definitions(x, v) {
			if definition.name < 0 || definition.kind !in [.variable, .parameter, .function_name] {
				continue
			}
			mut nodes := []int{}
			if x.t.node(definition.name, .type_annotation) == none {
				nodes << definition.name
			}
			if definition.kind == .function_name {
				nodes << definition.node
			} else if definition.kind == .variable {
				nodes << unnames_child(x.t, definition.node, .init)
			}
			for node in nodes {
				if node < 0 {
					continue
				}
				if unnames_has_own_span(x.t.typ(node)) {
					spans << c.unnames_span(x.t, node) or { continue }
				} else {
					spans << node_span(x.t.ts_node(node) or { continue })
				}
			}
		}
	}
	c.resolve_spans(spans, x.types.abs_path, mut stats) or {}
}
