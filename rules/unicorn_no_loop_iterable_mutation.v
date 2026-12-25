module rules

import estree
import time

// Port of the `unicorn/no-loop-iterable-mutation` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unlim_messages = {
	'no-loop-iterable-mutation': 'Do not mutate `{{iterable}}` while iterating over it.'
}

const unlim_array_methods = ['copyWithin', 'fill', 'pop', 'push', 'reverse', 'shift', 'sort', 'splice',
	'unshift']
const unlim_set_methods = ['add', 'clear', 'delete']
const unlim_map_methods = ['clear', 'delete', 'set']

enum UnlimKind {
	unknown
	array
	set
	map_
}

// UnlimLoop is the information of a `for…of` whose iterable is live: what it iterates (`reference`, by
// its method `entries`, `keys` or `values`, or `direct`), its body and, of a `const` binding, the
// names whose add, set and delete are allowed (-1 for none).
struct UnlimLoop {
	kind      UnlimKind
	reference int
	method    string
	body      int
mut:
	add_name    int = -1
	set_name    int = -1
	delete_name int = -1
}

// UnlimScan is how far the statements of a list have been looked at for a deletion of the current
// element, and the end of the first one that has it (-1 for none yet).
struct UnlimScan {
mut:
	next  int
	found int = -1
}

struct UnlimState {
mut:
	x        UnexitsContext
	types    &UnbTypeContext
	reported map[int]bool
	// Of the loop being looked at.
	scans    map[int]UnlimScan
	findings []Finding
}

fn (mut c Checker) lint_unicorn_no_loop_iterable_mutation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	tokens := c.un_tokens(t)
	mut s := UnlimState{
		x:     c.unexits_context(root, t, tokens, abs_path)
		types: &UnbTypeContext{
			root:     root
			abs_path: abs_path
			stats:    unsafe { &stats }
		}
	}
	// The inner loops first, as their exit listeners run: a call is reported once.
	for node := t.nodes.len - 1; node >= 0; node-- {
		if !unlim_is_sync_for_of(t, node) {
			continue
		}
		stats.checked++
		loop := c.unlim_loop(mut s, node) or { continue }
		s.scans = map[int]UnlimScan{}
		c.unlim_check(mut s, loop.body, loop, UnlimLoop{ reference: -1 })
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.findings
}

fn unlim_is_sync_for_of(t &estree.EsTree, node int) bool {
	return t.typ(node) == .for_of_statement && !(t.flag(node, .await_) or { false })
}

fn unlim_is_reference(t &estree.EsTree, node int) bool {
	return t.typ(un_unwrap_ts_expression(t, node)) in [.identifier, .member_expression, .super,
		.this_expression]
}

// unlim_kind ports getCollectionKind.
fn (mut c Checker) unlim_kind(mut s UnlimState, node int) UnlimKind {
	t := s.x.t
	return if c.unb_is_target(t, node, unb_array_options(), mut s.types) {
		.array
	} else if c.unb_is_target(t, node, unc_set_options(), mut s.types) {
		.set
	} else if c.unb_is_target(t, node, unc_map_options(), mut s.types) {
		.map_
	} else {
		.unknown
	}
}

fn unlim_is_mutation_method(name string, kind UnlimKind) bool {
	return match kind {
		.array { name in unlim_array_methods }
		.set { name in unlim_set_methods }
		.map_ { name in unlim_map_methods }
		.unknown {
			name in unlim_array_methods || name in unlim_set_methods || name in unlim_map_methods
		}
	}
}

// unlim_loop ports getLiveIterable and getLoopInformation; none for an iterable that is not live.
fn (mut c Checker) unlim_loop(mut s UnlimState, loop int) ?UnlimLoop {
	t := s.x.t
	node := un_unwrap_ts_expression(t, t.node(loop, .right) or { return none })
	if unuu_contains_optional_chain(t, node) {
		return none
	}
	mut reference := node
	mut method := 'direct'
	if !unlim_is_reference(t, node) {
		if t.typ(node) != .call_expression || (t.list(node, .arguments) or { []int{} }).len > 0 {
			return none
		}
		callee := t.node(node, .callee) or { return none }
		if t.typ(callee) != .member_expression {
			return none
		}
		method = c.un_property_name_in(t, callee) or { return none }
		reference = t.node(callee, .object) or { return none }
		if method !in ['entries', 'keys', 'values'] || !unlim_is_reference(t, reference) {
			return none
		}
	}
	mut out := UnlimLoop{
		kind:      c.unlim_kind(mut s, reference)
		reference: reference
		method:    method
		body:      t.node(loop, .body) or { return none }
	}
	left := t.node(loop, .left) or { return none }
	if t.typ(left) != .variable_declaration || (t.string_of(left, .kind) or { '' }) != 'const' {
		return out
	}
	declarators := t.list(left, .declarations) or { return out }
	if declarators.len == 0 {
		return out
	}
	binding := t.node(declarators[0], .id) or { return out }
	name := unlim_identifier(t, binding)
	first := unlim_first_element(t, binding)
	direct := method == 'direct'
	// getAddArgumentIdentifier
	out.add_name = if method == 'entries' {
		first
	} else if direct && out.kind == .map_ {
		-1
	} else {
		name
	}
	// getCurrentKeyIdentifier
	out.set_name = if method == 'keys' {
		name
	} else if method == 'entries' || (direct && out.kind != .set) {
		first
	} else {
		-1
	}
	// getDeleteArgumentIdentifier
	out.delete_name = if out.kind == .set && method in ['direct', 'values'] {
		name
	} else if method in ['direct', 'entries'] {
		if name >= 0 { name } else { first }
	} else {
		out.set_name
	}
	return out
}

// unlim_identifier ports getIdentifierFromPattern (-1 for none).
fn unlim_identifier(t &estree.EsTree, from int) int {
	node := un_unwrap_ts_expression(t, from)
	return if un_is_type(t, node, .identifier) { node } else { -1 }
}

// unlim_first_element ports getFirstElementIdentifier (-1 for none).
fn unlim_first_element(t &estree.EsTree, from int) int {
	node := un_unwrap_ts_expression(t, from)
	if !un_is_type(t, node, .array_pattern) {
		return -1
	}
	elements := t.list(node, .elements) or { return -1 }
	return if elements.len > 0 && elements[0] >= 0 { unlim_identifier(t, elements[0]) } else { -1 }
}

// unlim_reference_identifiers ports getReferenceIdentifiers.
fn unlim_reference_identifiers(t &estree.EsTree, from int) []int {
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .identifier {
		return [node]
	}
	mut out := []int{}
	if t.typ(node) == .member_expression {
		out << unlim_reference_identifiers(t, t.node(node, .object) or { return out })
		if t.flag(node, .computed) or { false } {
			out << unlim_reference_identifiers(t, t.node(node, .property) or { return out })
		}
	}
	return out
}

// unlim_is_same_binding ports isSameReferenceBinding.
fn (mut c Checker) unlim_is_same_binding(x &UnexitsContext, left int, right int) bool {
	if !c.unb_is_same_reference(x.t, left, right) {
		return false
	}
	left_identifiers := unlim_reference_identifiers(x.t, left)
	right_identifiers := unlim_reference_identifiers(x.t, right)
	if left_identifiers.len != right_identifiers.len {
		return false
	}
	for i, identifier in left_identifiers {
		if !c.unc_is_same_binding(x.root, x.t, identifier, right_identifiers[i]) {
			return false
		}
	}
	return true
}

// unlim_has_first_argument ports hasSameFirstArgument.
fn (mut c Checker) unlim_has_first_argument(x &UnexitsContext, call int, identifier int) bool {
	arguments := x.t.list(call, .arguments) or { return false }
	return identifier >= 0 && arguments.len > 0
		&& c.unlim_is_same_binding(x, arguments[0], identifier)
}

// unlim_is_current_delete ports isCurrentDeleteCall.
fn (mut c Checker) unlim_is_current_delete(x &UnexitsContext, call int, loop UnlimLoop) bool {
	callee := x.t.node(call, .callee) or { return false }
	if x.t.typ(callee) != .member_expression || c.un_property_name_in(x.t, callee) or { '' } != 'delete' {
		return false
	}
	object := x.t.node(callee, .object) or { return false }
	return c.unlim_is_same_binding(x, object, loop.reference)
		&& c.unlim_has_first_argument(x, call, loop.delete_name)
}

// unlim_is_current_add_or_set ports isCurrentAddOrSetCall.
fn (mut c Checker) unlim_is_current_add_or_set(x &UnexitsContext, call int, loop UnlimLoop, method string) bool {
	return (method == 'add' && c.unlim_has_first_argument(x, call, loop.add_name))
		|| (method == 'set' && c.unlim_has_first_argument(x, call, loop.set_name))
}

// unlim_case_leaves_loop ports caseLeavesLoop: a statement of the case, or of a block in it, leaves the
// loop.
fn unlim_case_leaves_loop(t &estree.EsTree, statements []int) bool {
	for statement in statements {
		if t.typ(statement) == .block_statement {
			if unlim_case_leaves_loop(t, unexits_body(t, statement)) {
				return true
			}
		} else if t.typ(statement) in [.continue_statement, .return_statement, .throw_statement] {
			return true
		}
	}
	return false
}

// unlim_case_breaks_switch ports caseBreaksSwitch.
fn unlim_case_breaks_switch(t &estree.EsTree, statements []int) bool {
	for statement in statements {
		if t.typ(statement) == .block_statement {
			if unlim_case_breaks_switch(t, unexits_body(t, statement)) {
				return true
			}
		} else if t.typ(statement) == .break_statement && t.node(statement, .label) == none {
			return true
		}
	}
	return false
}

// unlim_switch_deletes ports hasSwitchDeleteBeforeFollowingCode.
fn (mut c Checker) unlim_switch_deletes(mut x UnexitsContext, node int, loop UnlimLoop) bool {
	cases := x.t.list(node, .cases) or { return false }
	mut reaches := true
	for i := cases.len - 1; i >= 0; i-- {
		statements := x.t.list(cases[i], .consequent) or { []int{} }
		if unlim_case_leaves_loop(x.t, statements) {
			reaches = false
			continue
		}
		reaches = reaches || unlim_case_breaks_switch(x.t, statements)
		if reaches {
			for statement in statements {
				if c.unlim_deletes(mut x, statement, loop) {
					return true
				}
			}
		}
	}
	return false
}

// unlim_ends_with_jump ports endsWithJump.
fn unlim_ends_with_jump(t &estree.EsTree, node int) bool {
	mut last := node
	if t.typ(node) == .block_statement {
		body := unexits_body(t, node)
		if body.len == 0 {
			return false
		}
		last = body.last()
	}
	return t.typ(last) in [.continue_statement, .return_statement, .throw_statement, .break_statement]
}

// unlim_deletes ports hasDirectCurrentDeleteStatement.
fn (mut c Checker) unlim_deletes(mut x UnexitsContext, statement int, loop UnlimLoop) bool {
	t := x.t
	match t.typ(statement) {
		.expression_statement {
			expression := un_unwrap_ts_expression(t, t.node(statement, .expression) or { return false })
			return t.typ(expression) == .call_expression
				&& c.unlim_is_current_delete(x, expression, loop)
		}
		.block_statement {
			for child in unexits_body(t, statement) {
				if c.unlim_deletes(mut x, child, loop) {
					return true
				}
			}
		}
		.if_statement {
			for key in [estree.Key.consequent, .alternate] {
				branch := t.node(statement, key) or { continue }
				if !c.unexits_branch_always_exits(mut x, branch) && c.unlim_deletes(mut x, branch, loop) {
					return true
				}
			}
		}
		.try_statement {
			finalizer := t.node(statement, .finalizer) or { -1 }
			if finalizer >= 0 && unlim_ends_with_jump(t, finalizer) {
				return false
			}
			mut children := [t.node(statement, .block) or { -1 }]
			if handler := t.node(statement, .handler) {
				children << t.node(handler, .body) or { -1 }
			}
			children << finalizer
			for child in children {
				if child >= 0 && !unlim_ends_with_jump(t, child) && c.unlim_deletes(mut x, child, loop) {
					return true
				}
			}
		}
		.labeled_statement {
			body := t.node(statement, .body) or { return false }
			return !unlim_ends_with_jump(t, body) && c.unlim_deletes(mut x, body, loop)
		}
		.switch_statement {
			return c.unlim_switch_deletes(mut x, statement, loop)
		}
		else {}
	}
	return false
}

// unlim_has_earlier_delete ports hasEarlierCurrentDelete.
fn (mut c Checker) unlim_has_earlier_delete(mut s UnlimState, node int, loop UnlimLoop) bool {
	t := s.x.t
	mut statement := node
	for {
		// getStatementListParent
		mut parent := t.nodes[statement].parent
		for parent >= 0 && t.typ(parent) !in [.block_statement, .switch_case] {
			statement = parent
			parent = t.nodes[statement].parent
		}
		// Not the function a Svelte template is wrapped in.
		if parent < 0 || c.svelte_wrapper_es_statement(t, parent) {
			return false
		}
		key := if t.typ(parent) == .switch_case { estree.Key.consequent } else { estree.Key.body }
		statements := t.list(parent, key) or { []int{} }
		start := t.nodes[statement].start
		mut scan := s.scans[parent] or { UnlimScan{} }
		// Each list is in source order: it goes on from the last statement looked at.
		for scan.found < 0 && scan.next < statements.len {
			previous := statements[scan.next]
			if t.nodes[previous].end > start {
				break
			}
			scan.next++
			if c.unlim_deletes(mut s.x, previous, loop) {
				scan.found = t.nodes[previous].end
			}
		}
		s.scans[parent] = scan
		if scan.found >= 0 && scan.found <= start {
			return true
		}
		if parent == loop.body {
			return false
		}
		statement = parent
	}
	return false
}

// unlim_check_call ports getMutationProblem. `nested` is the closest inner loop over the same
// iterable (its `reference` is -1 for none).
fn (mut c Checker) unlim_check_call(mut s UnlimState, call int, loop UnlimLoop, nested UnlimLoop) {
	t := s.x.t
	callee := t.node(call, .callee) or { return }
	if t.typ(callee) != .member_expression {
		return
	}
	method := c.un_property_name_in(t, callee) or { return }
	object := t.node(callee, .object) or { return }
	property := t.node(callee, .property) or { return }
	if !unlim_is_mutation_method(method, loop.kind) || !c.unlim_is_same_binding(s.x, object, loop.reference) {
		return
	}
	if method == 'delete' && c.unlim_has_first_argument(s.x, call, loop.delete_name) {
		return
	}
	if c.unlim_is_current_add_or_set(s.x, call, loop, method)
		&& !c.unlim_has_earlier_delete(mut s, call, loop) {
		return
	}
	if nested.reference >= 0 && c.unlim_is_current_add_or_set(s.x, call, nested, method) {
		return
	}
	if call in s.reported {
		return
	}
	s.reported[call] = true
	s.findings << Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'no-loop-iterable-mutation'
		data:       {
			'iterable': c.un_text(t, loop.reference)
		}
	}
}

// unlim_check ports getMutationProblems.
fn (mut c Checker) unlim_check(mut s UnlimState, node int, loop UnlimLoop, nested UnlimLoop) {
	t := s.x.t
	if t.typ(node) in [.arrow_function_expression, .class_declaration, .class_expression,
		.function_declaration, .function_expression] {
		return
	}
	mut child_nested := nested
	if unlim_is_sync_for_of(t, node) {
		if inner := c.unlim_loop(mut s, node) {
			if c.unlim_is_same_binding(s.x, inner.reference, loop.reference) {
				child_nested = inner
			}
		}
	}
	if t.typ(node) == .call_expression {
		c.unlim_check_call(mut s, node, loop, nested)
	}
	for child in t.children(node) {
		c.unlim_check(mut s, child, loop, child_nested)
	}
}
