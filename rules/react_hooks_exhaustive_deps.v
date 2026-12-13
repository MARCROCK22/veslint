module rules

import estree
import json2
import time

// Port of the `react-hooks/exhaustive-deps` rule of eslint-plugin-react-hooks 7.1.1
// (src/rules/ExhaustiveDeps.ts) with its options additionalHooks,
// enableDangerousAutofixThisMayCauseInfiniteLoops, experimental_autoDependenciesHooks and
// requireExplicitEffectDeps, and the setting `react-hooks`.additionalEffectHooks (without the first
// option): the list of dependencies of useEffect and the like has what its callback uses. Its
// reports have messages of their own (no messageId) and a suggestion, which is also the fix with
// the dangerous option.

const rhe_messages = map[string]string{}

// The codes of the errors rhe_property_chain gives: "Unsupported node type", which the rule
// catches where it reads the dependencies declared, and any other, which ESLint stops at.
const rhe_unsupported = 1
const rhe_throws = 2

struct RheOptions {
	additional    RhRegExp
	dangerous_fix bool
	auto_deps     []string
	explicit_deps bool
}

fn rhe_option_values(options []json2.Any) !OptionObject {
	return option_object(react_hooks_exhaustive_deps, options, ['additionalHooks',
		'enableDangerousAutofixThisMayCauseInfiniteLoops', 'experimental_autoDependenciesHooks',
		'requireExplicitEffectDeps'])!
}

fn rhe_check_options(options []json2.Any) ! {
	rhe_option_values(options)!
}

fn (mut c Checker) rhe_options() !RheOptions {
	o := rhe_option_values(c.rule_options(react_hooks_exhaustive_deps))!
	pattern := o.values['additionalHooks'] or { json2.Any('') }
	return RheOptions{
		additional:    if pattern is string && pattern != '' {
			c.rh_new_regexp(pattern)!
		} else {
			c.rh_additional_effect_hooks()!
		}
		dangerous_fix: o.bool_value('enableDangerousAutofixThisMayCauseInfiniteLoops')!
		auto_deps:     o.string_list('experimental_autoDependenciesHooks')!
		explicit_deps: o.bool_value('requireExplicitEffectDeps')!
	}
}

// RheRule is the state of the rule in a file: what its visitors share. An identifier is named by
// its range (rh_range_key), a variable and a reference by their index in the scope tree.
struct RheRule {
	t       &estree.EsTree
	tree    &ScopeTree
	options RheOptions
mut:
	findings []Finding
	// set_state_calls: setStateCallSites, the state (the first element of the pattern, -1 for a
	// hole) of each reference to its setter; state_variables, the references to the state.
	set_state_calls map[u64]int
	state_variables map[u64]bool
	effect_events   map[u64]bool
	// stable and pure_functions are the results isStableKnownHookValue and
	// isFunctionWithoutCapturedValues gave for a variable.
	stable         map[int]bool
	pure_functions map[int]bool
}

// RheDependency is an entry of the Map of dependencies, in its order.
struct RheDependency {
	key    string
	stable bool
mut:
	references []int
}

struct RheDependencies {
mut:
	list     []RheDependency
	index_of map[string]int
}

fn (d &RheDependencies) get(key string) ?RheDependency {
	k := d.index_of[key] or { return none }
	return d.list[k]
}

// RheCall is a call of a reactive Hook: its callback, its list of dependencies (-1 without one)
// and the Hook.
struct RheCall {
	deps      int
	hook      int
	hook_name string
	is_effect bool
	auto_deps bool
}

// RheScopes are the scopes of a callback: its own, the scope of the component (the closest
// function around it) and the ones that run again in each render, from the callback up to it.
struct RheScopes {
	scope     int
	component int
	pure      []int
}

// rhe_report is reportProblem.
fn (c &Checker) rhe_report(mut r RheRule, node int, message string, suggestions []Suggestion) {
	with_fix := r.options.dangerous_fix && suggestions.len > 0
	r.findings << Finding{
		stmt:        c.es_tree_position(r.t, node)
		text:        message
		has_fix:     with_fix
		fix:         if with_fix { suggestions[0].fix } else { Fix{} }
		suggestions: suggestions
	}
}

// rhe_identifier is the node of the identifier of a reference (the key of a shorthand property,
// which is the one fastFindReferenceWithParent finds first), -1 if there is none.
fn (mut c Checker) rhe_identifier(r &RheRule, reference int) int {
	return c.es_index_of(r.t, r.tree.references[reference].identifier) or { -1 }
}

// rhe_write_expr is `reference.writeExpr`, -1 for none. A pattern gives its identifier one
// reference for each default value around it, the outermost first, and then the one of the value it
// takes apart.
fn (mut c Checker) rhe_write_expr(r &RheRule, reference int) int {
	ref := r.tree.references[reference]
	if !ref.write {
		return -1
	}
	t := r.t
	mut node := c.rhe_identifier(r, reference)
	if node < 0 {
		return -1
	}
	if rh_is_shorthand_key(t, node) {
		node = rh_child(t, t.nodes[node].parent, .value)
		if rh_is(t, node, .assignment_pattern) {
			node = rh_child(t, node, .left)
		}
	}
	mut defaults := []int{} // the innermost first
	mut value := -1
	for {
		parent := t.nodes[node].parent
		if parent < 0 {
			break
		}
		typ := t.typ(parent)
		if typ == .assignment_pattern {
			defaults << rh_child(t, parent, .right)
		} else if typ == .variable_declarator {
			value = rh_child(t, parent, .init)
			if value < 0 {
				// for (const name of value)
				value = rh_child(t, t.nodes[t.nodes[parent].parent].parent, .right)
			}
			break
		} else if typ in [.assignment_expression, .for_in_statement, .for_of_statement] {
			value = rh_child(t, parent, .right)
			break
		} else if typ in [.update_expression, .function_declaration, .function_expression,
			.arrow_function_expression, .catch_clause] {
			break
		}
		node = parent
	}
	if defaults.len == 0 {
		return value
	}
	key := rh_reference_key(ref)
	mut nth := 0
	for other in r.tree.scopes[ref.from].references {
		if other == reference {
			break
		}
		if r.tree.references[other].write && rh_reference_key(r.tree.references[other]) == key {
			nth++
		}
	}
	return if nth < defaults.len { defaults[defaults.len - 1 - nth] } else { value }
}

// rhe_def_node is the VariableDeclarator of the definition of a variable, or the function or the
// class it names; -1 for any other definition.
fn (mut c Checker) rhe_def_node(r &RheRule, def ScopeDefinition) int {
	if def.kind !in [.variable, .function_name, .class_name] {
		return -1
	}
	mut node := c.es_index_of(r.t, def.name) or { return -1 }
	node = r.t.nodes[node].parent
	for def.kind == .variable && node >= 0 && r.t.typ(node) != .variable_declarator {
		node = r.t.nodes[node].parent
	}
	return node
}

// rhe_is_stable is the memoized isStableKnownHookValue: a constant, a ref, the setter of a state…
fn (mut c Checker) rhe_is_stable(mut r RheRule, variable int) bool {
	if known := r.stable[variable] {
		return known
	}
	stable := c.rhe_compute_stable(mut r, variable)
	r.stable[variable] = stable
	return stable
}

fn (mut c Checker) rhe_compute_stable(mut r RheRule, variable int) bool {
	t := r.t
	v := &r.tree.variables[variable]
	if v.defs.len == 0 || v.defs[0].kind != .variable {
		return false
	}
	declarator := c.rhe_def_node(r, v.defs[0])
	mut init := rh_child(t, declarator, .init)
	if init < 0 {
		return false
	}
	for t.typ(init) == .ts_as_expression {
		init = rh_child(t, init, .expression)
	}
	if t.typ(init) == .literal
		&& t.string_of(t.nodes[declarator].parent, .kind) or { '' } == 'const' {
		value := t.get(init, .value)
		if value is string || value is f64 || value is estree.Null {
			return true
		}
	}
	if t.typ(init) != .call_expression {
		return false
	}
	mut callee := rh_child(t, init, .callee)
	if rh_is(t, callee, .member_expression) && !(t.flag(callee, .computed) or { false })
		&& rh_name(t, rh_child(t, callee, .object)) == 'React' {
		callee = rh_child(t, callee, .property)
	}
	if !rh_is(t, callee, .identifier) {
		return false
	}
	id := rh_child(t, declarator, .id)
	name := rh_name(t, callee)
	if name == 'useRef' && t.typ(id) == .identifier {
		return true
	}
	if name == 'useEffectEvent' && t.typ(id) == .identifier {
		for reference in v.references {
			r.effect_events[rh_reference_key(r.tree.references[reference])] = true
		}
		return true
	}
	if name !in ['useState', 'useReducer', 'useActionState', 'useTransition']
		|| t.typ(id) != .array_pattern {
		return false
	}
	elements := t.list(id, .elements) or { return false }
	if elements.len != 2 || v.identifiers.len == 0 {
		return false
	}
	first := c.es_index_of(t, v.identifiers[0]) or { return false }
	if elements[1] == first {
		if name == 'useState' {
			mut writes := 0
			for reference in v.references {
				ref := r.tree.references[reference]
				if ref.write {
					writes++
				}
				if writes > 1 {
					return false
				}
				r.set_state_calls[rh_reference_key(ref)] = elements[0]
			}
		}
		return true
	}
	if elements[0] == first && name == 'useState' {
		for reference in v.references {
			r.state_variables[rh_reference_key(r.tree.references[reference])] = true
		}
	}
	return false
}

// rhe_is_pure_function is the memoized isFunctionWithoutCapturedValues: a function of the
// component that uses nothing of a render, or only what is known to be stable.
fn (mut c Checker) rhe_is_pure_function(mut r RheRule, variable int, scopes &RheScopes) bool {
	if known := r.pure_functions[variable] {
		return known
	}
	pure_function := c.rhe_compute_pure_function(mut r, variable, scopes)
	r.pure_functions[variable] = pure_function
	return pure_function
}

fn (mut c Checker) rhe_compute_pure_function(mut r RheRule, variable int, scopes &RheScopes) bool {
	t := r.t
	defs := r.tree.variables[variable].defs
	if defs.len == 0 {
		return false
	}
	node := c.rhe_def_node(r, defs[0])
	if node < 0 || t.typ(node) !in [.function_declaration, .variable_declarator] {
		return false
	}
	mut function := -1
	for child in r.tree.scopes[scopes.component].children {
		block := c.es_index_of(t, r.tree.scopes[child].block) or { continue }
		found := if t.typ(node) == .function_declaration {
			block == node
		} else {
			t.nodes[block].parent == node
		}
		if found {
			function = child
			break
		}
	}
	if function < 0 {
		return false
	}
	for reference in r.tree.scopes[function].through {
		resolved := r.tree.references[reference].resolved
		if resolved >= 0 && r.tree.variables[resolved].scope in scopes.pure
			&& !c.rhe_is_stable(mut r, resolved) {
			return false
		}
	}
	return true
}

// rhe_is_inside_cleanup is isInsideEffectCleanup: the reference is in the function the callback
// returns, or below it.
fn (mut c Checker) rhe_is_inside_cleanup(r &RheRule, reference int, callback int) bool {
	mut scope := r.tree.references[reference].from
	mut returned := false
	for scope >= 0 {
		block := c.es_index_of(r.t, r.tree.scopes[scope].block) or { -1 }
		if block == callback {
			break
		}
		if r.tree.scopes[scope].kind == .function && block >= 0 {
			returned = rh_is(r.t, r.t.nodes[block].parent, .return_statement)
		}
		scope = r.tree.scopes[scope].upper
	}
	return returned
}

// rhe_dependency_node is getDependency: the longest chain of members that starts at the node, but
// `.current`, a computed member and the method of a call.
fn rhe_dependency_node(t &estree.EsTree, start int) int {
	mut node := start
	for {
		parent := t.nodes[node].parent
		if rh_is(t, parent, .member_expression) && rh_child(t, parent, .object) == node
			&& !(t.flag(parent, .computed) or { false }) {
			property := rh_child(t, parent, .property)
			above := t.nodes[parent].parent
			if rh_name(t, property) != '' && rh_name(t, property) != 'current'
				&& !(rh_is(t, above, .call_expression) && rh_child(t, above, .callee) == parent) {
				node = parent
				continue
			}
		}
		if t.typ(node) == .member_expression && rh_is(t, parent, .assignment_expression)
			&& rh_child(t, parent, .left) == node {
			return rh_child(t, node, .object)
		}
		return node
	}
	return node
}

// RheChains are the optionalChains: whether all the uses of a path are optional.
struct RheChains {
mut:
	optional map[string]bool
}

// mark is markNode.
fn (mut o RheChains) mark(t &estree.EsTree, node int, path string) {
	if t.flag(node, .optional) or { false } {
		if path !in o.optional {
			o.optional[path] = true
		}
	} else {
		o.optional[path] = false
	}
}

// rhe_property_chain is analyzePropertyChain with the optionalChains: the path of a chain of
// members (`foo.bar.baz`).
fn rhe_property_chain(t &estree.EsTree, node int, mut chains RheChains) !string {
	if node < 0 {
		return error_with_code('Cannot read properties of undefined', rhe_throws)
	}
	mut member := node
	match t.typ(node) {
		.identifier, .jsx_identifier {
			name := rh_name(t, node)
			chains.optional[name] = false
			return name
		}
		.member_expression {
			if t.flag(node, .computed) or { false } {
				return error_with_code('Unsupported node type', rhe_unsupported)
			}
		}
		.chain_expression {
			member = rh_child(t, node, .expression)
			if t.typ(member) == .call_expression {
				return error_with_code('Unsupported node type', rhe_unsupported)
			}
		}
		else {
			return error_with_code('Unsupported node type', rhe_unsupported)
		}
	}
	object := rhe_property_chain(t, rh_child(t, member, .object), mut chains)!
	// The property is read without the optionalChains.
	mut none_of_them := RheChains{}
	property := rhe_property_chain(t, rh_child(t, member, .property), mut none_of_them)!
	path := '${object}.${property}'
	chains.mark(t, member, path)
	return path
}

// rhe_is_current_member: `node.current`, not computed, for the parent of an object.
fn rhe_is_current_member(t &estree.EsTree, member int) bool {
	property := rh_child(t, member, .property)
	return rh_is(t, member, .member_expression) && !(t.flag(member, .computed) or { false })
		&& rh_is(t, property, .identifier) && rh_name(t, property) == 'current'
}

// RheCleanupRef is an entry of currentRefsInEffectCleanup.
struct RheCleanupRef {
	key       string
	reference int
	node      int
}

// rhe_gather is gatherDependenciesRecursively: the dependencies are the references of the scope
// and of the ones inside it to what changes in a render.
fn (mut c Checker) rhe_gather(mut r RheRule, scope int, callback int, call &RheCall, scopes &RheScopes, mut deps RheDependencies, mut chains RheChains, mut cleanup []RheCleanupRef) ! {
	t := r.t
	for reference in r.tree.scopes[scope].references {
		resolved := r.tree.references[reference].resolved
		if resolved < 0 || r.tree.variables[resolved].scope !in scopes.pure {
			continue
		}
		identifier := c.rhe_identifier(r, reference)
		if identifier < 0 {
			continue
		}
		node := rhe_dependency_node(t, identifier)
		key := rhe_property_chain(t, node, mut chains)!
		parent := t.nodes[node].parent
		if call.is_effect && t.typ(node) == .identifier && rhe_is_current_member(t, parent)
			&& c.rhe_is_inside_cleanup(r, reference, callback) {
			entry := RheCleanupRef{
				key:       key
				reference: reference
				node:      node
			}
			mut known := false
			for k, other in cleanup {
				if other.key == key {
					cleanup[k] = entry
					known = true
					break
				}
			}
			if !known {
				cleanup << entry
			}
		}
		if rh_is(t, parent, .ts_type_query) || rh_is(t, parent, .ts_type_reference) {
			continue
		}
		defs := r.tree.variables[resolved].defs
		if defs.len == 0 {
			continue
		}
		// The function itself, which is not defined yet.
		if defs[0].kind == .variable {
			init := rh_child(t, c.rhe_def_node(r, defs[0]), .init)
			if init >= 0 && init == t.nodes[callback].parent {
				continue
			}
		}
		if k := deps.index_of[key] {
			deps.list[k].references << reference
			continue
		}
		stable := c.rhe_is_stable(mut r, resolved) || c.rhe_is_pure_function(mut r, resolved,
			scopes)
		deps.index_of[key] = deps.list.len
		deps.list << RheDependency{
			key:        key
			stable:     stable
			references: [reference]
		}
	}
	for child in r.tree.scopes[scope].children {
		c.rhe_gather(mut r, child, callback, call, scopes, mut deps, mut chains, mut cleanup)!
	}
}

// rhe_report_cleanup_refs warns about `ref.current` in the cleanup function of an effect, when
// React gives the ref its value (nothing assigns it).
fn (mut c Checker) rhe_report_cleanup_refs(mut r RheRule, cleanup []RheCleanupRef) {
	t := r.t
	for entry in cleanup {
		resolved := r.tree.references[entry.reference].resolved
		mut assigned := false
		for reference in r.tree.variables[resolved].references {
			identifier := c.rhe_identifier(r, reference)
			if identifier < 0 {
				continue
			}
			member := t.nodes[identifier].parent
			if rhe_is_current_member(t, member)
				&& rh_is(t, t.nodes[member].parent, .assignment_expression)
				&& rh_child(t, t.nodes[member].parent, .left) == member {
				assigned = true
				break
			}
		}
		if assigned {
			continue
		}
		key := entry.key
		c.rhe_report(mut r, rh_child(t, t.nodes[entry.node].parent, .property), "The ref value '${key}.current' will likely have changed by the time this effect cleanup function runs. If this ref points to a node rendered by React, copy '${key}.current' to a variable inside the effect, and use that variable in the cleanup function.",
			[])
	}
}

// RheTreeNode is a node of the tree of property paths of collectRecommendations.
struct RheTreeNode {
mut:
	used         bool
	satisfied    bool // isSatisfiedRecursively
	subtree_used bool
	children     map[string]int
}

struct RheTree {
mut:
	nodes []RheTreeNode
}

// node_at is getOrCreateNodeByPath.
fn (mut tree RheTree) node_at(path string) int {
	mut node := 0
	for key in path.split('.') {
		if child := tree.nodes[node].children[key] {
			node = child
			continue
		}
		tree.nodes << RheTreeNode{}
		child := tree.nodes.len - 1
		tree.nodes[node].children[key] = child
		node = child
	}
	return node
}

// RheRecommendations is what collectRecommendations gives: the sets in their order.
struct RheRecommendations {
mut:
	suggested   []string
	unnecessary []string
	missing     []string
	duplicate   []string
	satisfying  []string
}

// scan is scanTreeRecursively.
fn (tree &RheTree) scan(node int, path string, mut out RheRecommendations) {
	for key, child in tree.nodes[node].children {
		child_path := if path == '' { key } else { '${path}.${key}' }
		n := &tree.nodes[child]
		if n.satisfied {
			if n.subtree_used {
				out.satisfying << child_path
			}
			continue
		}
		if n.used {
			out.missing << child_path
			continue
		}
		tree.scan(child, child_path, mut out)
	}
}

// rhe_collect is collectRecommendations.
fn rhe_collect(deps &RheDependencies, declared []string, external []string, is_effect bool) RheRecommendations {
	mut tree := RheTree{
		nodes: [RheTreeNode{}]
	}
	for dependency in deps.list {
		mut node := 0
		last := tree.node_at(dependency.key)
		tree.nodes[last].used = true
		for key in dependency.key.split('.') {
			node = tree.nodes[node].children[key]
			tree.nodes[node].subtree_used = true
		}
	}
	for key in declared {
		node := tree.node_at(key)
		tree.nodes[node].satisfied = true
	}
	for dependency in deps.list {
		if dependency.stable {
			node := tree.node_at(dependency.key)
			tree.nodes[node].satisfied = true
		}
	}
	mut out := RheRecommendations{}
	tree.scan(0, '', mut out)
	for key in declared {
		if key in out.satisfying {
			if key !in out.suggested {
				out.suggested << key
			} else if key !in out.duplicate {
				out.duplicate << key
			}
		} else if is_effect && !key.ends_with('.current') && key !in external {
			if key !in out.suggested {
				out.suggested << key
			}
		} else if key !in out.unnecessary {
			out.unnecessary << key
		}
	}
	out.suggested << out.missing
	return out
}

// rhe_construction_type is getConstructionExpressionType: the name of an expression that gives a
// new value each time, '' for another one.
fn rhe_construction_type(t &estree.EsTree, node int) string {
	if node < 0 {
		return ''
	}
	return match t.typ(node) {
		.object_expression {
			'object'
		}
		.array_expression {
			'array'
		}
		.arrow_function_expression, .function_expression {
			'function'
		}
		.class_expression {
			'class'
		}
		.conditional_expression {
			if rhe_construction_type(t, rh_child(t, node, .consequent)) != ''
				|| rhe_construction_type(t, rh_child(t, node, .alternate)) != '' {
				'conditional'
			} else {
				''
			}
		}
		.logical_expression {
			if rhe_construction_type(t, rh_child(t, node, .left)) != ''
				|| rhe_construction_type(t, rh_child(t, node, .right)) != '' {
				'logical expression'
			} else {
				''
			}
		}
		.jsx_fragment {
			'JSX fragment'
		}
		.jsx_element {
			'JSX element'
		}
		.assignment_expression {
			if rhe_construction_type(t, rh_child(t, node, .right)) != '' {
				'assignment expression'
			} else {
				''
			}
		}
		.new_expression {
			'object construction'
		}
		.literal {
			if t.get(node, .value) is estree.RegExpValue { 'regular expression' } else { '' }
		}
		.ts_as_expression {
			rhe_construction_type(t, rh_child(t, node, .expression))
		}
		else {
			''
		}
	}
}

// rhe_is_used_outside is isUsedOutsideOfHook: something but the callback and the list of
// dependencies uses the variable.
fn (mut c Checker) rhe_is_used_outside(r &RheRule, variable int, deps int, scopes &RheScopes) bool {
	t := r.t
	mut written := false
	for reference in r.tree.variables[variable].references {
		if c.rhe_write_expr(r, reference) >= 0 {
			if written {
				return true
			}
			written = true
			continue
		}
		mut scope := r.tree.references[reference].from
		for scope >= 0 && scope != scopes.scope {
			scope = r.tree.scopes[scope].upper
		}
		if scope != scopes.scope {
			key := rh_reference_key(r.tree.references[reference])
			start := int(key >> 32)
			end := int(key & 0xffffffff)
			if !(t.nodes[deps].start <= start && t.nodes[deps].end >= end) {
				return true
			}
		}
	}
	return false
}

// rhe_report_constructions reports the dependencies that are a new value in each render
// (scanForConstructions).
fn (mut c Checker) rhe_report_constructions(mut r RheRule, call &RheCall, declared []string, scopes &RheScopes) {
	t := r.t
	for name in declared {
		variable := r.tree.own_variable(scopes.component, name)
		if variable < 0 || r.tree.variables[variable].defs.len == 0 {
			continue
		}
		def := r.tree.variables[variable].defs[0]
		node := c.rhe_def_node(r, def)
		if node < 0 {
			continue
		}
		init := rh_child(t, node, .init)
		typ := if def.kind == .variable {
			if rh_is(t, rh_child(t, node, .id), .identifier) {
				rhe_construction_type(t, init)
			} else {
				''
			}
		} else if def.kind == .function_name && t.typ(node) == .function_declaration {
			'function'
		} else if def.kind == .class_name && t.typ(node) == .class_declaration {
			'class'
		} else {
			''
		}
		if typ == '' {
			continue
		}
		used_outside := c.rhe_is_used_outside(r, variable, call.deps, scopes)
		wrapper := if typ == 'function' { 'useCallback' } else { 'useMemo' }
		construction := if typ == 'function' { 'definition' } else { 'initialization' }
		default_advice := "wrap the ${construction} of '${name}' in its own ${wrapper}() Hook."
		advice := if used_outside {
			'To fix this, ${default_advice}'
		} else {
			'Move it inside the ${call.hook_name} callback. Alternatively, ${default_advice}'
		}
		causation := if typ in ['conditional', 'logical expression'] {
			'could make'
		} else {
			'makes'
		}
		line, _ := t.line_column(t.nodes[call.deps].start)
		mut suggestions := []Suggestion{}
		if used_outside && def.kind == .variable && typ == 'function' {
			suggestions << Suggestion{
				desc: "Wrap the ${construction} of '${name}' in its own ${wrapper}() Hook."
				fix:  Fix{
					start: t.nodes[init].start
					end:   t.nodes[init].end
					text:  'useCallback(${rh_text(t, init)})'
				}
			}
		}
		c.rhe_report(mut r, node, "The '${name}' ${typ} ${causation} the dependencies of ${call.hook_name} Hook (at line ${line}) change on every render. ${advice}",
			suggestions)
	}
}

// rhe_join_english is joinEnglish.
fn rhe_join_english(items []string) string {
	mut s := ''
	for i, item in items {
		s += item
		if i == 0 && items.len == 2 {
			s += ' and '
		} else if i == items.len - 2 && items.len > 2 {
			s += ', and '
		} else if i < items.len - 1 {
			s += ', '
		}
	}
	return s
}

// rhe_sorted is `array.sort()`: by UTF-16 units.
fn rhe_sorted(items []string) []string {
	mut sorted := items.clone()
	sorted.sort_with_compare(fn (a &string, b &string) int {
		return pf_utf16_compare(*a, *b)
	})
	return sorted
}

// format is formatDependency: the path with `?.` where every use of it is optional.
fn (o &RheChains) format(path string) string {
	members := path.split('.')
	mut out := ''
	for i, member in members {
		if i != 0 {
			out += if o.optional[members[..i + 1].join('.')] { '?.' } else { '.' }
		}
		out += member
	}
	return out
}

// rhe_warning is getWarningMessage, '' for null.
fn rhe_warning(deps []string, chains &RheChains, single_prefix string, label string, fix_verb string) string {
	if deps.len == 0 {
		return ''
	}
	many := deps.len > 1
	prefix := if many { '' } else { single_prefix + ' ' }
	noun := if many { 'dependencies' } else { 'dependency' }
	them := if many { 'them' } else { 'it' }
	listed := rhe_join_english(rhe_sorted(deps).map("'" + chains.format(it) + "'"))
	return '${prefix}${label} ${noun}: ${listed}. Either ${fix_verb} ${them} or remove the dependency array.'
}

// rhe_visit_function is visitFunctionWithDependencies; an error stops ESLint.
fn (mut c Checker) rhe_visit_function(mut r RheRule, callback int, call &RheCall) ! {
	t := r.t
	tree := r.tree
	if call.is_effect && t.flag(callback, .async) or { false } {
		c.rhe_report(mut r, callback, rhe_async_message, [])
	}
	own_scopes := tree.scopes_of_block(t.ts_node(callback) or { return }) or { return }
	scope := own_scopes[0]
	mut pure_scopes := []int{}
	mut component := tree.scopes[scope].upper
	for component >= 0 {
		pure_scopes << component
		if tree.scopes[component].kind == .function {
			break
		}
		component = tree.scopes[component].upper
	}
	if component < 0 {
		return
	}
	scopes := RheScopes{
		scope:     scope
		component: component
		pure:      pure_scopes
	}
	mut deps := RheDependencies{}
	mut chains := RheChains{}
	mut cleanup := []RheCleanupRef{}
	c.rhe_gather(mut r, scope, callback, call, scopes, mut deps, mut chains, mut cleanup)!
	c.rhe_report_cleanup_refs(mut r, cleanup)

	hook := rh_text(t, call.hook)
	mut stale := false
	for dependency in deps.list {
		for reference in dependency.references {
			write_expr := c.rhe_write_expr(r, reference)
			if write_expr >= 0 {
				stale = true
				c.rhe_report(mut r, write_expr, "Assignments to the '${dependency.key}' variable from inside React Hook ${hook} will be lost after each render. To preserve the value over time, store it in a useRef Hook and keep the mutable value in the '.current' property. Otherwise, you can move this variable directly inside ${hook}.",
					[])
				break
			}
		}
	}
	if stale {
		return
	}
	if call.deps < 0 {
		if !call.auto_deps {
			c.rhe_report_set_state(mut r, callback, call, deps)
		}
		return
	}
	if call.auto_deps && rhe_is_null(t, call.deps) {
		return
	}

	mut declared := []string{}
	mut external := []string{}
	array := if t.typ(call.deps) == .ts_as_expression {
		rh_child(t, call.deps, .expression)
	} else {
		call.deps
	}
	if !rh_is(t, array, .array_expression) {
		c.rhe_report(mut r, call.deps, "React Hook ${hook} was passed a dependency list that is not an array literal. This means we can't statically verify whether you've passed the correct dependencies.",
			[])
	} else {
		for element in t.list(array, .elements) or { []int{} } {
			if element >= 0 {
				c.rhe_read_declared(mut r, element, hook, deps, scopes, mut declared, mut external)!
			}
		}
	}

	found := rhe_collect(deps, declared, external, call.is_effect)
	if found.duplicate.len + found.missing.len + found.unnecessary.len == 0 {
		c.rhe_report_constructions(mut r, call, declared, scopes)
		return
	}
	mut suggested := found.suggested.clone()
	if !call.is_effect && found.missing.len > 0 {
		suggested = rhe_collect(deps, [], external, call.is_effect).suggested.clone()
	}
	if declared.join(',') == rhe_sorted(declared).join(',') {
		suggested = rhe_sorted(suggested)
	}

	mut extra := ''
	if found.unnecessary.len > 0 {
		refs := found.unnecessary.filter(it.ends_with('.current'))
		if refs.len > 0 {
			extra = " Mutable values like '${refs[0]}' aren't valid dependencies because mutating them doesn't re-render the component."
		} else if external.len > 0 && !tree.set_has(scope, external[0]) {
			extra = " Outer scope values like '${external[0]}' aren't valid dependencies because mutating them doesn't re-render the component."
		}
	}
	if extra == '' && 'props' in found.missing {
		props := deps.get('props') or { return }
		mut only_members := true
		for reference in props.references {
			identifier := c.rhe_identifier(r, reference)
			if identifier < 0 || !rh_is(t, t.nodes[identifier].parent, .member_expression) {
				only_members = false
				break
			}
		}
		if only_members {
			extra = " However, 'props' will change when *any* prop changes, so the preferred fix is to destructure the 'props' object outside of the ${call.hook_name} call and refer to those specific props inside ${hook}."
		}
	}
	if extra == '' && found.missing.len > 0 {
		extra = c.rhe_callback_warning(r, deps, found.missing, scopes)
	}
	if extra == '' && found.missing.len > 0 {
		extra = c.rhe_set_state_warning(r, deps, found.missing, scopes)
	}
	mut warning := rhe_warning(found.missing, chains, 'a', 'missing', 'include')
	if warning == '' {
		warning = rhe_warning(found.unnecessary, chains, 'an', 'unnecessary', 'exclude')
	}
	if warning == '' {
		warning = rhe_warning(found.duplicate, chains, 'a', 'duplicate', 'omit')
	}
	list := suggested.map(chains.format(it)).join(', ')
	c.rhe_report(mut r, call.deps, 'React Hook ${hook} has ${warning}${extra}', [
		rhe_array_suggestion(t, call.deps, list),
	])
}

// rhe_array_suggestion replaces the list of dependencies.
fn rhe_array_suggestion(t &estree.EsTree, deps int, list string) Suggestion {
	return Suggestion{
		desc: 'Update the dependencies array to be: [${list}]'
		fix:  Fix{
			start: t.nodes[deps].start
			end:   t.nodes[deps].end
			text:  '[${list}]'
		}
	}
}

// rhe_is_null: the literal `null`.
fn rhe_is_null(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .literal) && t.get(node, .value) is estree.Null
}

// rhe_report_set_state reports the call of a setter of state directly in an effect without a list
// of dependencies.
fn (mut c Checker) rhe_report_set_state(mut r RheRule, callback int, call &RheCall, deps &RheDependencies) {
	mut setter := ''
	for dependency in deps.list {
		for reference in dependency.references {
			ref := r.tree.references[reference]
			if rh_reference_key(ref) !in r.set_state_calls {
				continue
			}
			mut scope := ref.from
			for scope >= 0 && r.tree.scopes[scope].kind != .function {
				scope = r.tree.scopes[scope].upper
			}
			if scope < 0 {
				continue
			}
			block := c.es_index_of(r.t, r.tree.scopes[scope].block) or { -1 }
			if block == callback {
				setter = dependency.key
				break
			}
		}
		if setter != '' {
			break
		}
	}
	if setter == '' {
		return
	}
	list := rhe_collect(deps, [], [], true).suggested.join(', ')
	name := call.hook_name
	end := r.t.nodes[callback].end
	c.rhe_report(mut r, call.hook, "React Hook ${name} contains a call to '${setter}'. Without a list of dependencies, this can lead to an infinite chain of updates. To fix this, pass [${list}] as a second argument to the ${name} Hook.",
		[
			Suggestion{
				desc: 'Add dependencies array: [${list}]'
				fix:  Fix{
					start: end
					end:   end
					text:  ', [${list}]'
				}
			},
		])
}

// rhe_read_declared reads an element of the list of dependencies.
fn (mut c Checker) rhe_read_declared(mut r RheRule, element int, hook string, deps &RheDependencies, scopes &RheScopes, mut declared []string, mut external []string) ! {
	t := r.t
	typ := t.typ(element)
	if typ == .spread_element {
		c.rhe_report(mut r, element, "React Hook ${hook} has a spread element in its dependency array. This means we can't statically verify whether you've passed the correct dependencies.",
			[])
		return
	}
	if typ == .identifier && rh_node_key(t, element) in r.effect_events {
		text := rh_text(t, element)
		c.rhe_report(mut r, element, 'Functions returned from `useEffectEvent` must not be included in the dependency array. Remove `${text}` from the list.',
			[
				Suggestion{
					desc: 'Remove the dependency `${text}`'
					fix:  fix_remove_range(t.nodes[element].start, t.nodes[element].end)
				},
			])
	}
	mut unused := RheChains{}
	key := rhe_property_chain(t, element, mut unused) or {
		if err.code() != rhe_unsupported {
			return err
		}
		if typ == .literal {
			raw := t.string_of(element, .raw) or { '' }
			value := t.get(element, .value)
			if value is string && value in deps.index_of {
				c.rhe_report(mut r, element, 'The ${raw} literal is not a valid dependency because it never changes. Did you mean to include ${value} in the array instead?',
					[])
			} else {
				c.rhe_report(mut r, element, 'The ${raw} literal is not a valid dependency because it never changes. You can safely remove it.',
					[])
			}
		} else {
			c.rhe_report(mut r, element, 'React Hook ${hook} has a complex expression in the dependency array. Extract it to a separate variable so it can be statically checked.',
				[])
		}
		return
	}
	mut id := element
	for id >= 0 && t.typ(id) in [.member_expression, .chain_expression] {
		if t.typ(id) == .chain_expression {
			id = rh_child(t, id, .expression)
		}
		id = rh_child(t, id, .object)
	}
	id_key := rh_node_key(t, id)
	outside := r.tree.scopes[scopes.component].through.any(rh_reference_key(r.tree.references[it]) == id_key)
	declared << key
	if outside && key !in external {
		external << key
	}
}

// rhe_callback_warning is the advice for a missing prop that is called, '' for none.
fn (mut c Checker) rhe_callback_warning(r &RheRule, deps &RheDependencies, missing []string, scopes &RheScopes) string {
	t := r.t
	for key in missing {
		variable := r.tree.own_variable(scopes.component, key)
		used := deps.get(key) or { continue }
		if variable < 0 || r.tree.references[used.references[0]].resolved != variable {
			continue
		}
		defs := r.tree.variables[variable].defs
		if defs.len == 0 || defs[0].kind != .parameter {
			continue
		}
		for reference in used.references {
			identifier := c.rhe_identifier(r, reference)
			if identifier < 0 {
				continue
			}
			parent := t.nodes[identifier].parent
			if rh_is(t, parent, .call_expression) && rh_child(t, parent, .callee) == identifier {
				return " If '${key}' changes too often, find the parent component that defines it and wrap that definition in useCallback."
			}
		}
	}
	return ''
}

// rhe_set_state_warning is the advice for a missing dependency in the call of a setter of state,
// '' for none.
fn (mut c Checker) rhe_set_state_warning(r &RheRule, deps &RheDependencies, missing []string, scopes &RheScopes) string {
	t := r.t
	component := c.es_index_of(t, r.tree.scopes[scopes.component].block) or { -1 }
	for key in missing {
		used := deps.get(key) or { continue }
		for reference in used.references {
			ref := r.tree.references[reference]
			identifier := c.rhe_identifier(r, reference)
			if identifier < 0 {
				continue
			}
			mut call := t.nodes[identifier].parent
			for call >= 0 && call != component {
				if t.typ(call) != .call_expression {
					call = t.nodes[call].parent
					continue
				}
				callee := rh_child(t, call, .callee)
				state := if rh_is(t, callee, .identifier) {
					r.set_state_calls[rh_node_key(t, callee)] or { -1 }
				} else {
					-1
				}
				if state < 0 {
					call = t.nodes[call].parent
					continue
				}
				setter := rh_name(t, callee)
				if rh_name(t, state) == key {
					first := key.runes()[0]
					// The first unit of the name (half of a pair is written as U+FFFD).
					letter := if first > 0xffff { '�' } else { first.str() }
					return " You can also do a functional update '${setter}(${letter} => ...)' if you only need '${key}' in the '${setter}' call."
				}
				if rh_reference_key(ref) in r.state_variables {
					return " You can also replace multiple useState variables with useReducer if '${setter}' needs the current value of '${key}'."
				}
				defs := r.tree.variables[ref.resolved].defs
				if defs.len > 0 && defs[0].kind == .parameter {
					return " If '${setter}' needs the current value of '${key}', you can also switch to useReducer instead of useState and read '${key}' in the reducer."
				}
				break
			}
		}
	}
	return ''
}

const rhe_async_message = "Effect callbacks are synchronous to prevent race conditions. Put the async function inside:

useEffect(() => {
  async function fetchData() {
    // You can await here
    const response = await MyAPI.getData(someId);
    // ...
  }
  fetchData();
}, [someId]); // Or [] if effect doesn't need props or state

Learn more about data fetching with Hooks: https://react.dev/link/hooks-data-fetching"

// rhe_is_effect_name is `/Effect($|[^a-z])/.test(name)`.
fn rhe_is_effect_name(name string) bool {
	mut from := 0
	for {
		at := name.index_after('Effect', from) or { return false }
		end := at + 'Effect'.len
		if end == name.len || name[end] < `a` || name[end] > `z` {
			return true
		}
		from = at + 1
	}
	return false
}

// rhe_callback_index is getReactiveHookCallbackIndex: which argument of a Hook is its callback, -1
// for another function.
fn (r &RheRule) rhe_callback_index(callee int) int {
	t := r.t
	node := rhr_without_react_namespace(t, callee)
	if !rh_is(t, node, .identifier) {
		return -1
	}
	name := rh_name(t, node)
	return match name {
		'useEffect', 'useLayoutEffect', 'useCallback', 'useMemo' { 0 }
		'useImperativeHandle' { 1 }
		else {
			if node == callee && r.options.additional.test(name) { 0 } else { -1 }
		}
	}
}

// rhe_visit_call is visitCallExpression.
fn (mut c Checker) rhe_visit_call(mut r RheRule, node int) ! {
	t := r.t
	hook := rh_child(t, node, .callee)
	index := r.rhe_callback_index(hook)
	if index < 0 {
		return
	}
	arguments := t.list(node, .arguments) or { []int{} }
	name := rh_name(t, rhr_without_react_namespace(t, hook))
	second := if index + 1 < arguments.len { arguments[index + 1] } else { -1 }
	deps := if rh_is(t, second, .identifier) && rh_name(t, second) == 'undefined' {
		-1
	} else {
		second
	}
	is_effect := rhe_is_effect_name(name)
	if index >= arguments.len {
		c.rhe_report(mut r, hook, 'React Hook ${name} requires an effect callback. Did you forget to pass a callback to the hook?',
			[])
		return
	}
	if second < 0 && is_effect && r.options.explicit_deps {
		c.rhe_report(mut r, hook, 'React Hook ${name} always requires dependencies. Please add a dependency array or an explicit `undefined`',
			[])
	}
	call := RheCall{
		deps:      deps
		hook:      hook
		hook_name: name
		is_effect: is_effect
		auto_deps: name in r.options.auto_deps
	}
	without_deps := deps < 0 || (call.auto_deps && rhe_is_null(t, deps))
	if without_deps && !is_effect {
		if name in ['useMemo', 'useCallback'] {
			c.rhe_report(mut r, hook, 'React Hook ${name} does nothing when called with only one argument. Did you forget to pass an array of dependencies?',
				[])
		}
		return
	}
	mut callback := arguments[index]
	for t.typ(callback) == .ts_as_expression {
		callback = rh_child(t, callback, .expression)
	}
	match t.typ(callback) {
		.function_expression, .arrow_function_expression {
			c.rhe_visit_function(mut r, callback, call)!
			return
		}
		.identifier {
			if without_deps {
				return
			}
			callback_name := rh_name(t, callback)
			if rh_is(t, deps, .array_expression) {
				elements := t.list(deps, .elements) or { []int{} }
				if elements.any(rh_is(t, it, .identifier) && rh_name(t, it) == callback_name) {
					return
				}
			}
			ts := t.ts_node(callback) or { return }
			variable := r.tree.own_variable(r.tree.get_scope(ts), callback_name)
			if variable < 0 {
				return
			}
			defs := r.tree.variables[variable].defs
			if defs.len > 0 {
				if defs[0].kind == .parameter {
					c.rhe_report(mut r, hook, rhe_unknown_dependencies(name), [])
					return
				}
				if defs[0].kind in [.variable, .function_name] {
					def_node := c.rhe_def_node(r, defs[0])
					if rh_is(t, def_node, .function_declaration) {
						c.rhe_visit_function(mut r, def_node, call)!
						return
					}
					init := rh_child(t, def_node, .init)
					if rh_is(t, def_node, .variable_declarator)
						&& (rh_is(t, init, .arrow_function_expression)
							|| rh_is(t, init, .function_expression)) {
						c.rhe_visit_function(mut r, init, call)!
						return
					}
				}
			}
			c.rhe_report(mut r, hook, "React Hook ${name} has a missing dependency: '${callback_name}'. Either include it or remove the dependency array.",
				[rhe_array_suggestion(t, deps, callback_name)])
		}
		else {
			c.rhe_report(mut r, hook, rhe_unknown_dependencies(name), [])
		}
	}
}

// rhe_unknown_dependencies is getUnknownDependenciesMessage.
fn rhe_unknown_dependencies(name string) string {
	return 'React Hook ${name} received a function whose dependencies are unknown. Pass an inline function instead.'
}

fn (mut c Checker) lint_react_hooks_exhaustive_deps(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rhe_options()!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return [] }
	mut r := RheRule{
		t:       t
		tree:    c.scope_tree(root)
		options: options
	}
	for step in t.steps() {
		if !step.leave && t.typ(step.node) == .call_expression {
			stats.checked++
			// ESLint stops linting when the rule throws.
			c.rhe_visit_call(mut r, step.node) or { return [] }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
