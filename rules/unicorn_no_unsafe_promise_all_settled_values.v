module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-unsafe-promise-all-settled-values` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options).

const unupas_messages = {
	'no-unsafe-promise-all-settled-values': 'Do not read `.value` from `Promise.allSettled()` results without checking that the result is fulfilled.'
}

const unupas_unsafe_types = ['PromiseSettledResult', 'PromiseRejectedResult']
const unupas_fulfilled_types = ['PromiseFulfilledResult']

struct UnupasState {
	t &estree.EsTree
mut:
	x        UnexitsContext
	stats    &Stats
	findings []Finding
}

// UnupasRead is what a callback calls the result: its name and variable, those of its destructured
// `status` and the variable of its `value` (-1 for none).
struct UnupasRead {
	entry_name      string
	entry_variable  int = -1
	status_name     string
	status_variable int = -1
	value_variable  int = -1
}

fn (mut c Checker) lint_unicorn_no_unsafe_promise_all_settled_values(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	tokens := c.un_tokens(t)
	mut x := c.unexits_context(root, t, tokens, abs_path)
	x.asks_branch_exit = true
	mut s := UnupasState{
		t:     unsafe { t }
		x:     x
		stats: unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !c.unupas_check_then(mut s, node) {
			c.unupas_check_map(mut s, node, false)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.findings
}

fn unupas_is_all_settled(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, un_unwrap_chain_and_ts_expression(t, node),
		objects:          ['Promise']
		methods:          ['allSettled']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

fn unupas_is_filter(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, un_unwrap_chain_and_ts_expression(t, node),
		methods:           ['filter']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	)
}

fn unupas_is_map(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:           ['map']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	)
}

// unupas_receiver is `node.callee.object` (-1 for none).
fn unupas_receiver(t &estree.EsTree, call int) int {
	return t.node(t.node(call, .callee) or { return -1 }, .object) or { -1 }
}

// unupas_callback is the first argument of the call, if it is a function with parameters, or -1.
fn unupas_callback(t &estree.EsTree, call int) int {
	arguments := t.list(call, .arguments) or { return -1 }
	if arguments.len == 0 || !unb_is_function(t, arguments[0]) {
		return -1
	}
	return if (t.list(arguments[0], .params) or { []int{} }).len > 0 { arguments[0] } else { -1 }
}

fn unupas_first_parameter(t &estree.EsTree, function int) int {
	parameters := t.list(function, .params) or { return -1 }
	return if parameters.len > 0 { parameters[0] } else { -1 }
}

// unupas_element_annotation ports getArrayElementTypeAnnotation.
fn unupas_element_annotation(t &estree.EsTree, from int) int {
	mut node := from
	if un_is_type(t, node, .ts_type_annotation) {
		node = t.node(node, .type_annotation) or { return -1 }
	}
	for un_is_type(t, node, .ts_type_operator) {
		node = t.node(node, .type_annotation) or { return -1 }
	}
	if un_is_type(t, node, .ts_array_type) {
		return t.node(node, .element_type) or { -1 }
	}
	if un_is_type(t, node, .ts_type_reference) {
		name := t.node(node, .type_name) or { return -1 }
		if t.typ(name) == .identifier && t.string_of(name, .name) or { '' } in ['Array', 'ReadonlyArray'] {
			parameters := t.list(t.node(node, .type_arguments) or { return -1 }, .params) or {
				return -1
			}
			return if parameters.len > 0 { parameters[0] } else { -1 }
		}
	}
	return -1
}

fn unupas_type_name(t &estree.EsTree, reference int) string {
	mut name := t.node(reference, .type_name) or { return '' }
	if t.typ(name) == .ts_qualified_name {
		name = t.node(name, .right) or { return '' }
	}
	return t.string_of(name, .name) or { '' }
}

// unupas_is_unsafe_annotation ports isUnsafePromiseSettledResultTypeAnnotation.
fn unupas_is_unsafe_annotation(t &estree.EsTree, node int) bool {
	if un_is_type(t, node, .ts_type_reference) {
		return unupas_type_name(t, node) in unupas_unsafe_types
	}
	return un_is_type(t, node, .ts_union_type)
		&& (t.list(node, .types) or { []int{} }).any(unupas_is_unsafe_annotation(t, it))
}

// unupas_is_fulfilled_annotation ports isPromiseFulfilledResultTypeAnnotation.
fn unupas_is_fulfilled_annotation(t &estree.EsTree, node int) bool {
	if un_is_type(t, node, .ts_type_reference) {
		return unupas_type_name(t, node) in unupas_fulfilled_types
	}
	return un_is_type(t, node, .ts_union_type)
		&& (t.list(node, .types) or { []int{} }).all(unupas_is_fulfilled_annotation(t, it))
}

fn unupas_is_array_annotation(t &estree.EsTree, node int, fulfilled bool) bool {
	element := unupas_element_annotation(t, node)
	return if fulfilled {
		unupas_is_fulfilled_annotation(t, element)
	} else {
		unupas_is_unsafe_annotation(t, element)
	}
}

// unupas_is_type ports isPromiseFulfilledResultType and isUnsafePromiseSettledResultType.
fn (mut c Checker) unupas_is_type(typ TypeResponse, fulfilled bool) !bool {
	if typ.flags & type_flag_union != 0 {
		for member in c.constituents(typ)! {
			if c.unupas_is_type(member, fulfilled)! != fulfilled {
				return !fulfilled
			}
		}
		return fulfilled
	}
	symbol := if typ.alias_symbol != 0 { c.alias_symbol_of(typ)! } else { c.symbol_of(typ)! }
	return symbol.name in if fulfilled { unupas_fulfilled_types } else { unupas_unsafe_types }
}

// unupas_element_types ports getArrayElementType: the element types of the arrays and tuples of the
// type; none of them if a type of the union is another thing.
fn (mut c Checker) unupas_element_types(from TypeResponse) ![]TypeResponse {
	typ := c.unc_non_nullable_type(from)!
	if typ.flags & type_flag_union != 0 {
		mut out := []TypeResponse{}
		for member in c.constituents(typ)! {
			types := c.unupas_element_types(member)!
			if types.len == 0 {
				return []
			}
			out << types
		}
		return out
	}
	if !c.is_array(typ)! && !c.is_tuple(typ)! {
		return []
	}
	arguments := c.type_args(typ)!
	return if arguments.len > 0 { [arguments[0]] } else { [] }
}

// unupas_is_array_type: the elements of the array are fulfilled results, or settled ones.
fn (mut c Checker) unupas_is_array_type(mut s UnupasState, node int, fulfilled bool) bool {
	typ := c.unb_type_of(s.t, node, s.x.abs_path, mut s.stats) or { return false }
	types := c.unupas_element_types(typ) or { return false }
	// The union of them: `any` or `unknown` is all of it, and `never` is left out.
	if types.len == 0 || types.any(it.flags & (type_flag_any | type_flag_unknown) != 0) {
		return false
	}
	members := types.filter(it.flags & type_flag_never == 0)
	if members.len == 0 {
		return false
	}
	for member in members {
		if c.unupas_is_type(member, fulfilled) or { return false } != fulfilled {
			return !fulfilled
		}
	}
	return fulfilled
}

// unupas_is_variable ports isPromiseResultVariable, for isKnownFulfilledResultArray (`fulfilled`) and
// isPromiseSettledResultArray.
fn (mut c Checker) unupas_is_variable(mut s UnupasState, node int, fulfilled bool, mut visited map[int]bool) bool {
	v := c.unb_find_variable(s.x.root, s.t, node)
	if v < 0 || v in visited {
		return false
	}
	def := c.unb_single_definition(s.x.root, v) or { return false }
	if name := c.es_index_of(s.t, def.name) {
		if unupas_is_array_annotation(s.t, s.t.node(name, .type_annotation) or { -1 }, fulfilled) {
			return true
		}
	}
	init := c.unb_definition_initializer_of(s.t, def, 'const') or { return false }
	visited[v] = true
	defer {
		visited.delete(v)
	}
	return if fulfilled {
		c.unupas_is_fulfilled_array(mut s, init, mut visited)
	} else {
		c.unupas_is_settled_array(mut s, init, mut visited)
	}
}

fn unupas_is_assertion(t &estree.EsTree, node int, fulfilled bool) bool {
	return (un_is_type(t, node, .ts_as_expression) || un_is_type(t, node, .ts_type_assertion))
		&& unupas_is_array_annotation(t, t.node(node, .type_annotation) or { -1 }, fulfilled)
}

// unupas_is_settled_array ports isPromiseSettledResultArray.
fn (mut c Checker) unupas_is_settled_array(mut s UnupasState, from int, mut visited map[int]bool) bool {
	t := s.t
	if unupas_is_assertion(t, from, false) {
		return true
	}
	node := un_unwrap_chain_and_ts_expression(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) == .await_expression
		&& unupas_is_all_settled(t, t.node(node, .argument) or { return false }) {
		return true
	}
	if unupas_is_array_annotation(t, t.node(node, .type_annotation) or { -1 }, false)
		|| c.unupas_is_array_type(mut s, node, false) {
		return true
	}
	if unupas_is_filter(t, node) {
		return c.unupas_is_settled_array(mut s, unupas_receiver(t, node), mut visited)
	}
	return t.typ(node) == .identifier && c.unupas_is_variable(mut s, node, false, mut visited)
}

// unupas_is_fulfilled_array ports isKnownFulfilledResultArray.
fn (mut c Checker) unupas_is_fulfilled_array(mut s UnupasState, from int, mut visited map[int]bool) bool {
	t := s.t
	if unupas_is_assertion(t, from, true) {
		return true
	}
	node := un_unwrap_chain_and_ts_expression(t, from)
	if node < 0 {
		return false
	}
	if c.unupas_is_array_type(mut s, node, true) {
		return true
	}
	if t.typ(node) == .identifier {
		return c.unupas_is_variable(mut s, node, true, mut visited)
	}
	if !unupas_is_filter(t, node) || !c.unupas_has_fulfilled_filter(t, node) {
		return false
	}
	mut own := map[int]bool{}
	return c.unupas_is_settled_array(mut s, node, mut own)
}

// unupas_property ports the search of getValueProperty and getParameterStatusIdentifier: the first
// property of the destructured parameter with the name (and an identifier as its value, for
// `status`), -1 for none.
fn (mut c Checker) unupas_property(t &estree.EsTree, parameter int, name string, to_identifier bool) int {
	pattern := un_unwrap_chain_and_ts_expression(t, parameter)
	if !un_is_type(t, pattern, .object_pattern) {
		return -1
	}
	for property in t.list(pattern, .properties) or { []int{} } {
		if t.typ(property) == .property && !(t.flag(property, .computed) or { false })
			&& c.un_property_name(t, property) or { '' } == name
			&& (!to_identifier || un_is_type(t, t.node(property, .value) or { -1 }, .identifier)) {
			return property
		}
	}
	return -1
}

// unupas_identifier_name ports getIdentifierName ('' for none).
fn unupas_identifier_name(t &estree.EsTree, from int) string {
	node := un_unwrap_chain_and_ts_expression(t, from)
	return if un_is_type(t, node, .identifier) { t.string_of(node, .name) or { '' } } else { '' }
}

// unupas_is_member: a member expression with the property name, without a scope for a computed one.
fn (mut c Checker) unupas_is_member(t &estree.EsTree, node int, name string) bool {
	if !un_is_type(t, node, .member_expression) {
		return false
	}
	property := t.node(node, .property) or { return false }
	if t.flag(node, .computed) or { false } {
		return c.un_string_if_constant(t, property) or { return false } == name
	}
	return t.typ(property) == .identifier && t.string_of(property, .name) or { '' } == name
}

// unupas_is_variable_reference ports isSameVariableReference.
fn (mut c Checker) unupas_is_variable_reference(t &estree.EsTree, root C.vt_node, from int, variable int) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	return variable >= 0 && un_is_type(t, node, .identifier)
		&& c.unb_find_variable(root, t, node) == variable
}

// unupas_is_status ports isStatusReference.
fn (mut c Checker) unupas_is_status(t &estree.EsTree, root C.vt_node, from int, read UnupasRead) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	if read.status_variable >= 0 {
		if c.unupas_is_variable_reference(t, root, node, read.status_variable) {
			return true
		}
	} else if read.status_name != '' && un_is_type(t, node, .identifier)
		&& unupas_identifier_name(t, node) == read.status_name {
		return true
	}
	if !c.unupas_is_member(t, node, 'status') {
		return false
	}
	object := t.node(node, .object) or { return false }
	return if read.entry_variable >= 0 {
		c.unupas_is_variable_reference(t, root, object, read.entry_variable)
	} else {
		read.entry_name != '' && unupas_identifier_name(t, object) == read.entry_name
	}
}

// unupas_status_check ports getStatusCheckKind: 'fulfilled', 'unfulfilled' or '' for another thing.
fn (mut c Checker) unupas_status_check(t &estree.EsTree, root C.vt_node, node int, read UnupasRead) string {
	if !un_is_type(t, node, .binary_expression) {
		return ''
	}
	operator := t.string_of(node, .operator) or { '' }
	if operator !in ['===', '==', '!==', '!='] {
		return ''
	}
	left := t.node(node, .left) or { return '' }
	right := t.node(node, .right) or { return '' }
	literal := if c.unupas_is_status(t, root, left, read) {
		un_static_string_value(t, right) or { '' }
	} else if c.unupas_is_status(t, root, right, read) {
		un_static_string_value(t, left) or { '' }
	} else {
		''
	}
	if literal !in ['fulfilled', 'rejected'] {
		return ''
	}
	return if (operator in ['===', '==']) == (literal == 'fulfilled') {
		'fulfilled'
	} else {
		'unfulfilled'
	}
}

// unupas_checks ports hasFulfilledStatusCheckInConjunction (kind 'fulfilled', operator `&&`) and
// hasUnfulfilledStatusCheckInDisjunction ('unfulfilled', `||`).
fn (mut c Checker) unupas_checks(t &estree.EsTree, root C.vt_node, from int, read UnupasRead, kind string, operator string) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) == .logical_expression {
		return (t.string_of(node, .operator) or { '' }) == operator
			&& (c.unupas_checks(t, root, t.node(node, .left) or { -1 }, read, kind, operator)
				|| c.unupas_checks(t, root, t.node(node, .right) or { -1 }, read, kind, operator))
	}
	return c.unupas_status_check(t, root, node, read) == kind
}

fn (mut c Checker) unupas_checks_fulfilled(t &estree.EsTree, root C.vt_node, node int, read UnupasRead) bool {
	return c.unupas_checks(t, root, node, read, 'fulfilled', '&&')
}

fn (mut c Checker) unupas_checks_unfulfilled(t &estree.EsTree, root C.vt_node, node int, read UnupasRead) bool {
	return c.unupas_checks(t, root, node, read, 'unfulfilled', '||')
}

// unupas_has_fulfilled_filter ports hasFulfilledFilterInChain, with isFulfilledFilterCallback.
fn (mut c Checker) unupas_has_fulfilled_filter(t &estree.EsTree, from int) bool {
	mut node := un_unwrap_chain_and_ts_expression(t, from)
	for unupas_is_filter(t, node) {
		callback := unupas_callback(t, node)
		if callback >= 0 {
			parameter := unupas_first_parameter(t, callback)
			status := c.unupas_property(t, parameter, 'status', true)
			// By name: the root is not needed.
			if c.unupas_checks_fulfilled(t, C.vt_node{}, un_function_return_expression(t, callback), UnupasRead{
				entry_name:  unupas_identifier_name(t, parameter)
				status_name: if status >= 0 {
					unupas_identifier_name(t, t.node(status, .value) or { -1 })
				} else {
					''
				}
			})
			{
				return true
			}
		}
		node = un_unwrap_chain_and_ts_expression(t, unupas_receiver(t, node))
	}
	return false
}

// unupas_is_guard ports isConditionalFulfilledGuard, isLogicalFulfilledGuard and
// isIfStatementFulfilledGuard.
fn (mut c Checker) unupas_is_guard(t &estree.EsTree, root C.vt_node, node int, child int, read UnupasRead) bool {
	if t.typ(node) in [.conditional_expression, .if_statement] {
		test := t.node(node, .test) or { return false }
		return (t.node(node, .consequent) or { -1 } == child
			&& c.unupas_checks_fulfilled(t, root, test, read))
			|| (t.node(node, .alternate) or { -1 } == child
				&& c.unupas_checks_unfulfilled(t, root, test, read))
	}
	if t.typ(node) != .logical_expression || t.node(node, .right) or { -1 } != child {
		return false
	}
	left := t.node(node, .left) or { return false }
	return match t.string_of(node, .operator) or { '' } {
		'&&' { c.unupas_checks_fulfilled(t, root, left, read) }
		'||' { c.unupas_checks_unfulfilled(t, root, left, read) }
		else { false }
	}
}

// unupas_is_guarded_by_previous ports isGuardedByPreviousUnfulfilledExit.
fn (mut c Checker) unupas_is_guarded_by_previous(mut s UnupasState, node int, read UnupasRead) bool {
	t := s.t
	statements := t.list(t.nodes[node].parent, .body) or { return false }
	index := statements.index(node)
	if index < 1 {
		return false
	}
	previous := statements[index - 1]
	return t.typ(previous) == .if_statement && t.node(previous, .alternate) == none
		&& c.unupas_checks_unfulfilled(t, s.x.root, unexits_test(t, previous), read)
		&& c.unupas_always_exits(mut s, t.node(previous, .consequent) or { return false })
}

// unupas_always_exits ports isAlwaysExitingStatement.
fn (mut c Checker) unupas_always_exits(mut s UnupasState, node int) bool {
	return c.unexits_is_branch_exit(mut s.x, node, unexits_exit_settled)
		|| c.unexits_is_process_exit_branch(mut s.x, node, true, UnexitsOptions{})
}

// unupas_is_guarded ports isGuardedByFulfilledCheck.
fn (mut c Checker) unupas_is_guarded(mut s UnupasState, node int, read UnupasRead) bool {
	t := s.t
	mut child := node
	for current := t.nodes[node].parent; current >= 0; current = t.nodes[current].parent {
		if t.typ(current) in [.arrow_function_expression, .function_expression] {
			return false
		}
		if c.unupas_is_guard(t, s.x.root, current, child, read)
			|| c.unupas_is_guarded_by_previous(mut s, current, read) {
			return true
		}
		// isReturnValue
		if un_is_type(t, t.nodes[current].parent, .return_statement) {
			return false
		}
		child = current
	}
	return false
}

// unupas_unsafe_read ports getUnsafeValueRead (-1 for none).
fn (mut c Checker) unupas_unsafe_read(mut s UnupasState, from int, read UnupasRead) int {
	t := s.t
	node := un_unwrap_chain_and_ts_expression(t, from)
	if node < 0 {
		return -1
	}
	// isUnsafeValueRead
	is_read := if t.typ(node) == .member_expression {
		c.unupas_is_variable_reference(t, s.x.root, t.node(node, .object) or { -1 }, read.entry_variable)
			&& c.unupas_is_member(t, node, 'value')
	} else {
		c.unupas_is_variable_reference(t, s.x.root, node, read.value_variable)
	}
	if is_read && !c.unupas_is_guarded(mut s, node, read) {
		return node
	}
	for child in unb_evaluated_children(t, node) {
		if unb_is_function(t, child) || t.typ(child) in [.class_expression, .class_declaration] {
			continue
		}
		found := c.unupas_unsafe_read(mut s, child, read)
		if found >= 0 {
			return found
		}
	}
	return -1
}

fn (mut c Checker) unupas_report(mut s UnupasState, node int) bool {
	s.findings << Finding{
		stmt:       c.es_tree_position(s.t, node)
		message_id: 'no-unsafe-promise-all-settled-values'
	}
	return true
}

// unupas_check_map ports getMapCallbackProblem: true if it reports. `known`: the receiver is known to be
// the settled results.
fn (mut c Checker) unupas_check_map(mut s UnupasState, call int, known bool) bool {
	t := s.t
	if !unupas_is_map(t, call) {
		return false
	}
	receiver := unupas_receiver(t, call)
	mut settled := map[int]bool{}
	mut fulfilled := map[int]bool{}
	if (!known && !c.unupas_is_settled_array(mut s, receiver, mut settled))
		|| c.unupas_is_fulfilled_array(mut s, receiver, mut fulfilled) {
		return false
	}
	callback := unupas_callback(t, call)
	if callback < 0 {
		return false
	}
	parameter := unupas_first_parameter(t, callback)
	// isPromiseFulfilledResultFromTypeInformation
	if typ := c.unb_type_of(t, parameter, s.x.abs_path, mut s.stats) {
		if c.unupas_is_type(typ, true) or { false } {
			return false
		}
	}
	mut value := -1
	property := c.unupas_property(t, parameter, 'value', false)
	if property >= 0 {
		value = t.node(property, .value) or { -1 }
		if !un_is_type(t, value, .identifier) {
			return c.unupas_report(mut s, t.node(property, .key) or { return false })
		}
	}
	mut status := c.unupas_property(t, parameter, 'status', true)
	if status >= 0 {
		status = t.node(status, .value) or { -1 }
	}
	name := unupas_identifier_name(t, parameter)
	found := c.unupas_unsafe_read(mut s, t.node(callback, .body) or { return false }, UnupasRead{
		entry_name:      name
		entry_variable:  if name != '' { c.unb_find_variable(s.x.root, t, parameter) } else { -1 }
		status_name:     unupas_identifier_name(t, status)
		status_variable: c.unb_find_variable(s.x.root, t, status)
		value_variable:  c.unb_find_variable(s.x.root, t, value)
	})
	return found >= 0 && c.unupas_report(mut s, found)
}

// unupas_is_derived ports isDerivedFromVariableThroughFilters.
fn (mut c Checker) unupas_is_derived(s &UnupasState, from int, variable int) bool {
	node := un_unwrap_chain_and_ts_expression(s.t, from)
	return c.unupas_is_variable_reference(s.t, s.x.root, node, variable) || (unupas_is_filter(s.t, node)
		&& c.unupas_is_derived(s, unupas_receiver(s.t, node), variable))
}

// unupas_check_then ports getThenCallbackProblem: true if it reports.
fn (mut c Checker) unupas_check_then(mut s UnupasState, call int) bool {
	t := s.t
	if !un_is_method_call(t, call,
		methods:           ['then']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) || !unupas_is_all_settled(t, unupas_receiver(t, call)) {
		return false
	}
	callback := unupas_callback(t, call)
	if callback < 0 {
		return false
	}
	variable := c.unb_find_variable(s.x.root, t, unupas_first_parameter(t, callback))
	return variable >= 0
		&& c.unupas_check_then_body(mut s, t.node(callback, .body) or { return false }, variable)
}

// unupas_check_then_body ports getThenMapCallbackProblem.
fn (mut c Checker) unupas_check_then_body(mut s UnupasState, from int, variable int) bool {
	t := s.t
	node := un_unwrap_chain_and_ts_expression(t, from)
	if node < 0 || unb_is_function(t, node) || t.typ(node) in [.class_expression, .class_declaration] {
		return false
	}
	if unupas_is_map(t, node) {
		receiver := unupas_receiver(t, node)
		if c.unupas_is_derived(s, receiver, variable) && !c.unupas_has_fulfilled_filter(t, receiver)
			&& c.unupas_check_map(mut s, node, true) {
			return true
		}
	}
	for child in unb_evaluated_children(t, node) {
		if c.unupas_check_then_body(mut s, child, variable) {
			return true
		}
	}
	return false
}
