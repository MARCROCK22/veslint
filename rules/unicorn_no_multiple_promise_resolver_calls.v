module rules

import codepath
import estree
import time

// Port of the `unicorn/no-multiple-promise-resolver-calls` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), on the code path events of the codepath module.

const unmprc_messages = {
	'no-multiple-promise-resolver-calls': 'Promise executor resolver functions may be called multiple times on the same execution path.'
}

// UnmprcEvent is what happens on a segment: a call of a resolver of `executor`, or (-1) something that
// may throw to `clause` through the `finally` blocks.
struct UnmprcEvent {
	node     int
	executor int = -1
	clause   int = -1
	finallys []int
}

struct UnmprcEdge {
	from int
	to   int
}

// UnmprcPath is a CodePathState. `current` stays empty without resolver references.
struct UnmprcPath {
	code_path int
	node      int
	active    bool // hasResolverReferences
mut:
	current            []int
	executors          []int
	ignored_edges      []UnmprcEdge
	terminated_finally []int
}

// UnmprcFlow is a resolver state: what may be so at a point (both `uncalled` and `called` where paths
// merge).
struct UnmprcFlow {
mut:
	terminated bool
	uncalled   bool
	called     bool
	// clauses are the catch clauses that something throws to after a call, and `pending` those it
	// throws to before one, with the `finally` blocks in between.
	clauses []int
	pending map[int][]int
}

struct UnmprcState {
	t  &estree.EsTree
	an &codepath.Analysis
mut:
	x     UnexitsContext
	paths []UnmprcPath
	// By segment, which are of one code path.
	terminated map[int]bool
	events     map[int][]UnmprcEvent
	clauses    map[int]int
	reported   []int
}

fn (mut c Checker) lint_unicorn_no_multiple_promise_resolver_calls(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut has_promises := false
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .new_expression {
			stats.checked++
			has_promises = has_promises || un_is_new(t, node,
				names:            ['Promise']
				arguments_length: 1
			)
		}
	}
	if !has_promises {
		stats.eval_ms += ms(sw.elapsed())
		return findings
	}
	an := c.code_path_analysis(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut s := UnmprcState{
		t:  unsafe { t }
		an: unsafe { an }
		x:  c.unexits_context(root, t, tokens, abs_path)
	}
	for ev in an.events {
		match ev.kind {
			.code_path_start {
				c.unmprc_start_path(mut s, ev.code_path, ev.node)
			}
			.code_path_end {
				c.unmprc_end_path(mut s)
			}
			.segment_start, .unreachable_segment_start {
				s.start_segment(ev.segment, ev.node)
			}
			.segment_end, .unreachable_segment_end {
				top := s.paths.len - 1
				k := s.paths[top].current.index(ev.segment)
				if k >= 0 {
					s.paths[top].current.delete(k)
				}
			}
			.segment_loop {
				if s.active() && (unmprc_has_falsy_literal_test(t, ev.node)
					|| unmprc_is_continue_across_finally(t, ev.node)) {
					s.paths[s.paths.len - 1].ignored_edges << UnmprcEdge{ev.segment, ev.to_segment}
				}
			}
			.leave_node {
				if s.active() {
					c.unmprc_leave(mut s, ev.node)
				}
			}
			.enter_node {}
		}
	}
	for node in s.reported {
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-multiple-promise-resolver-calls'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (s &UnmprcState) active() bool {
	return s.paths.len > 0 && s.paths[s.paths.len - 1].active
}

// terminate adds the segments to terminatedSegments; `reachable`: only the reachable ones.
fn (mut s UnmprcState) terminate(segments []int, reachable bool) {
	for segment in segments {
		if !reachable || s.an.segments[segment].reachable {
			s.terminated[segment] = true
		}
	}
}

// start_segment ports startSegment.
fn (mut s UnmprcState) start_segment(segment int, node int) {
	if !s.active() {
		return
	}
	top := s.paths.len - 1
	s.paths[top].current << segment
	// The ends of the loops are not known yet.
	previous := s.an.segments[segment].prev_segments.filter(!s.an.is_looped_prev_segment(segment, it))
	if node in s.paths[top].terminated_finally
		|| (previous.len > 0
			&& previous.all(!s.an.segments[it].reachable || it in s.terminated)) {
		s.terminated[segment] = true
	}
	if s.t.typ(node) == .catch_clause {
		s.clauses[segment] = node
	}
}

// unmprc_is_executor ports isPromiseExecutor.
fn (mut c Checker) unmprc_is_executor(s &UnmprcState, node int) bool {
	t := s.t
	if t.typ(node) !in [.function_expression, .arrow_function_expression]
		|| (t.flag(node, .generator) or { false }) {
		return false
	}
	executor := un_outermost_ts_expression(t, node)
	promise := t.nodes[executor].parent
	return un_is_new(t, promise, names: ['Promise'], arguments_length: 1)
		&& executor in (t.list(promise, .arguments) or { []int{} })
		&& c.unb_is_global_identifier(s.x.root, t, t.node(promise, .callee) or { return false })
}

// unmprc_register ports registerResolverReferences.
fn (mut c Checker) unmprc_register(mut s UnmprcState, executor int) bool {
	t := s.t
	tree := c.scope_tree(s.x.root)
	mut registered := false
	for i, parameter in t.list(executor, .params) or { []int{} } {
		if i > 1 {
			break
		}
		identifier := if t.typ(parameter) == .assignment_pattern {
			t.node(parameter, .left) or { continue }
		} else {
			parameter
		}
		if t.typ(identifier) != .identifier {
			continue
		}
		v := c.unb_find_variable(s.x.root, t, identifier)
		if v < 0 {
			continue
		}
		mut references := []int{}
		mut reassigned := false
		for r in tree.variables[v].references {
			reference := c.un_reference_node(t, tree.references[r].identifier) or { continue }
			// The default value of the parameter writes it too.
			if tree.references[r].write && reference != identifier {
				reassigned = true
				break
			}
			references << reference
		}
		if reassigned {
			continue
		}
		for reference in references {
			s.x.resolvers[reference] = executor
			registered = true
		}
	}
	return registered
}

// unmprc_is_synchronous ports isSynchronousCodePath: a static block or the value of a static field.
fn unmprc_is_synchronous(t &estree.EsTree, origin codepath.Origin, node int) bool {
	if origin == .class_static_block {
		return true
	}
	parent := t.nodes[node].parent
	return origin == .class_field_initializer && un_is_type(t, parent, .property_definition)
		&& t.node(parent, .value) or { -1 } == node && (t.flag(parent, .static_) or { false })
}

fn (mut c Checker) unmprc_start_path(mut s UnmprcState, code_path int, node int) {
	path := s.an.code_paths[code_path]
	mut active := false
	if s.paths.len > 0 {
		upper := s.paths[s.paths.len - 1]
		active = upper.active
		if upper.current.len > 0 && unmprc_is_synchronous(s.t, path.origin, node)
			&& upper.current.all(it in s.terminated) {
			s.terminated[path.initial_segment] = true
		}
	}
	if c.unmprc_is_executor(s, node) && c.unmprc_register(mut s, node) {
		active = true
	}
	s.paths << UnmprcPath{
		code_path: code_path
		node:      node
		active:    active
	}
}

fn (mut c Checker) unmprc_end_path(mut s UnmprcState) {
	path := s.paths.pop()
	if !path.active {
		return
	}
	mut segments := []int{}
	mut walker := s.an.walk_segments(path.code_path, codepath.TraverseOptions{})
	for {
		segment := walker.next() or { break }
		if s.an.segments[segment].reachable {
			segments << segment
		}
	}
	s.report(path, segments)
	if s.paths.len == 0
		|| !unmprc_is_synchronous(s.t, s.an.code_paths[path.code_path].origin, path.node) {
		return
	}
	if segments.all(it in s.terminated) || c.unmprc_always_exits(mut s, path.node) {
		s.terminate(s.paths[s.paths.len - 1].current, false)
	}
}

// unmprc_always_exits is isAlwaysExitingSynchronousCodePath, of a static block or field.
fn (mut c Checker) unmprc_always_exits(mut s UnmprcState, node int) bool {
	is_block := s.t.typ(node) == .static_block
	mut last := node
	if is_block {
		body := unexits_body(s.t, node)
		if body.len == 0 {
			return false
		}
		last = body.last()
	}
	at_start := if is_block {
		c.unexits_is_process_exit_block_at_start(mut s.x, node, true, UnexitsOptions{})
	} else {
		c.unexits_is_process_exit_expression_at_start(mut s.x, node)
	}
	exits := c.unexits_is_branch_exit(mut s.x, last, unexits_exit_return_or_throw)
	clause, _ := unmprc_exception_path(s.t, node)
	// isCaughtProcessExitSynchronousCodePath
	is_caught := clause >= 0 && exits && !at_start
		&& c.unexits_is_process_exit_branch(mut s.x, last, true, UnexitsOptions{})
	return (exits && !is_caught)
		|| (s.t.typ(last) == .try_statement
			&& c.unexits_is_process_exit_branch(mut s.x, last, true, UnexitsOptions{}))
		|| (is_block && !is_caught && at_start)
}

// unmprc_exception_path ports getExceptionPath: the catch clause (-1 for none) what the node throws
// gets to and the `finally` blocks before it.
fn unmprc_exception_path(t &estree.EsTree, node int) (int, []int) {
	mut finallys := []int{}
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0 && !unb_is_function(t, parent); parent = t.nodes[parent].parent {
		if t.typ(parent) == .try_statement {
			is_block := t.node(parent, .block) or { -1 } == child
			handler := t.node(parent, .handler) or { -1 }
			if is_block && handler >= 0 {
				return handler, finallys
			}
			if is_block || handler == child {
				if finalizer := t.node(parent, .finalizer) {
					finallys << finalizer
				}
			}
		}
		child = parent
	}
	return -1, finallys
}

// unmprc_containing_finallys ports getContainingFinallyBlocks.
fn unmprc_containing_finallys(t &estree.EsTree, node int) []int {
	mut finallys := []int{}
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0 && !unb_is_function(t, parent); parent = t.nodes[parent].parent {
		if t.typ(parent) == .try_statement && t.node(parent, .finalizer) or { -1 } == child {
			finallys << child
		}
		child = parent
	}
	return finallys
}

// after ports getStateAfterEvent.
fn (state UnmprcFlow) after(event UnmprcEvent, executor int) UnmprcFlow {
	if state.terminated || (event.executor >= 0 && event.executor != executor) {
		return state
	}
	mut next := UnmprcFlow{
		uncalled: state.uncalled
		called:   state.called
		clauses:  state.clauses.clone()
		pending:  state.pending.clone()
	}
	if event.executor == executor {
		for clause, finallys in state.pending {
			if event.finallys.any(it in finallys) && clause !in next.clauses {
				next.clauses << clause
			}
		}
		next.called = state.uncalled || state.called
		next.uncalled = false
		return next
	}
	if event.clause >= 0 {
		if state.uncalled {
			next.add_pending(event.clause, event.finallys)
		}
		if state.called && event.clause !in next.clauses {
			next.clauses << event.clause
		}
	}
	return next
}

fn (mut state UnmprcFlow) add_pending(clause int, finallys []int) {
	mut list := (state.pending[clause] or { []int{} }).clone()
	for finally in finallys {
		if finally !in list {
			list << finally
		}
	}
	state.pending[clause] = list
}

// merge ports mergeResolverState.
fn (mut state UnmprcFlow) merge(source UnmprcFlow) {
	if source.terminated {
		return
	}
	state.terminated = false
	state.uncalled = state.uncalled || source.uncalled
	state.called = state.called || source.called
	for clause in source.clauses {
		if clause !in state.clauses {
			state.clauses << clause
		}
	}
	for clause, finallys in source.pending {
		state.add_pending(clause, finallys)
	}
}

// is_same ports areStatesEqual; sets of the same size are equal, as they only grow.
fn (state UnmprcFlow) is_same(other UnmprcFlow) bool {
	if state.terminated != other.terminated || state.uncalled != other.uncalled
		|| state.called != other.called || state.clauses.len != other.clauses.len
		|| state.pending.len != other.pending.len {
		return false
	}
	for clause, finallys in state.pending {
		others := other.pending[clause] or { return false }
		if finallys.len != others.len {
			return false
		}
	}
	return true
}

// after_edge ports getStateAfterEdge.
fn (s &UnmprcState) after_edge(state UnmprcFlow, from int, to int, path &UnmprcPath) UnmprcFlow {
	if !s.an.segments[from].reachable || from in s.terminated || state.terminated
		|| path.ignored_edges.any(it.from == from && it.to == to) {
		return UnmprcFlow{
			terminated: true
		}
	}
	clause := s.clauses[to] or { return state }
	return UnmprcFlow{
		uncalled: clause in state.pending
		called:   clause in state.clauses
	}
}

// at_start ports getStateAtSegmentStart.
fn (s &UnmprcState) at_start(segment int, ends map[int]UnmprcFlow, path &UnmprcPath) UnmprcFlow {
	is_initial := segment == s.an.code_paths[path.code_path].initial_segment
	mut state := UnmprcFlow{
		terminated: !is_initial
		uncalled:   is_initial
	}
	for previous in s.an.segments[segment].prev_segments {
		state.merge(s.after_edge(ends[previous] or { UnmprcFlow{} }, previous, segment, path))
	}
	return state
}

// report ports reportMultipleResolverCalls.
fn (mut s UnmprcState) report(path &UnmprcPath, segments []int) {
	for executor in path.executors {
		// getStatesAtSegmentEnd
		mut ends := map[int]UnmprcFlow{}
		for {
			mut changed := false
			for segment in segments {
				mut state := s.at_start(segment, ends, path)
				for event in s.events[segment] or { []UnmprcEvent{} } {
					state = state.after(event, executor)
				}
				if known := ends[segment] {
					if state.is_same(known) {
						continue
					}
				}
				ends[segment] = state
				changed = true
			}
			if !changed {
				break
			}
		}
		for segment in segments {
			mut state := s.at_start(segment, ends, path)
			for event in s.events[segment] or { []UnmprcEvent{} } {
				if event.executor == executor && state.called && event.node !in s.reported {
					s.reported << event.node
				}
				state = state.after(event, executor)
			}
		}
	}
}

// unmprc_has_falsy_literal_test ports hasFalsyLiteralTest.
fn unmprc_has_falsy_literal_test(t &estree.EsTree, node int) bool {
	test := un_unwrap_ts_expression(t, t.node(node, .test) or { return false })
	if value := un_static_string_value(t, test) {
		return value == ''
	}
	if t.typ(test) != .literal {
		return false
	}
	value := t.get(test, .value)
	return match value {
		f64 { value == 0 }
		bool { !value }
		estree.Null { true }
		estree.BigIntValue { value.digits == '0' }
		else { false }
	}
}

fn unmprc_is_directly_awaited(t &estree.EsTree, node int) bool {
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	return un_is_type(t, parent, .await_expression)
		&& t.node(parent, .argument) or { -1 } == expression
}

// unmprc_is_empty_iterable ports isEmptyIterable.
fn (mut c Checker) unmprc_is_empty_iterable(s &UnmprcState, node int) bool {
	result := c.unb_static_value_for_control_flow(s.x.root, s.t, node) or { return false }
	if !stv_to_boolean(result.value) {
		return true
	}
	if !stv_is_object(result.value) || stv_typeof(result.value) != 'object' {
		return false
	}
	keys, _ := stv_own_enumerable(result.value) or { return false }
	return keys.len == 0
}

// unmprc_is_in_never_executed_part ports isInNeverExecutedPart.
fn (mut c Checker) unmprc_is_in_never_executed_part(s &UnmprcState, node int) bool {
	t := s.t
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0; parent = t.nodes[parent].parent {
		typ := t.typ(parent)
		is_part := match typ {
			.while_statement, .for_of_statement, .for_in_statement {
				t.node(parent, .body) or { -1 } == child
			}
			.for_statement {
				t.node(parent, .body) or { -1 } == child || t.node(parent, .update) or { -1 } == child
			}
			.if_statement {
				t.node(parent, .consequent) or { -1 } == child
			}
			else {
				false
			}
		}
		if is_part {
			if typ in [.for_of_statement, .for_in_statement] {
				if c.unmprc_is_empty_iterable(s, t.node(parent, .right) or { -1 }) {
					return true
				}
			} else if unmprc_has_falsy_literal_test(t, parent) {
				return true
			}
		}
		child = parent
	}
	return false
}

// unmprc_is_provided_default: the AssignmentPattern is one of the two first parameters of an executor.
fn (mut c Checker) unmprc_is_provided_default(s &UnmprcState, pattern int) bool {
	function := s.t.nodes[pattern].parent
	parameters := s.t.list(function, .params) or { return false }
	return parameters.index(pattern) in [0, 1] && c.unmprc_is_executor(s, function)
}

// unmprc_is_in_provided_default ports isInAlwaysProvidedParameterDefault.
fn (mut c Checker) unmprc_is_in_provided_default(s &UnmprcState, node int) bool {
	t := s.t
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0; parent = t.nodes[parent].parent {
		if t.typ(parent) == .assignment_pattern && t.node(parent, .right) or { -1 } == child
			&& c.unmprc_is_provided_default(s, parent) {
			return true
		}
		child = parent
	}
	return false
}

fn unmprc_is_child(t &estree.EsTree, node int, key estree.Key, child int) bool {
	return t.node(node, key) or { -1 } == child
}

// unmprc_is_evaluated ports isAlwaysEvaluatedExpression.
fn (mut c Checker) unmprc_is_evaluated(mut s UnmprcState, node int, child int) bool {
	t := s.t
	return match t.typ(node) {
		.sequence_expression {
			child in (t.list(node, .expressions) or { []int{} })
		}
		.logical_expression {
			unmprc_is_child(t, node, .left, child)
		}
		.binary_expression {
			unmprc_is_child(t, node, .left, child) || unmprc_is_child(t, node, .right, child)
		}
		.unary_expression {
			unmprc_is_child(t, node, .argument, child)
		}
		.conditional_expression {
			c.unexits_is_branch_exit(mut s.x, node, unexits_exit_return_or_throw)
		}
		.call_expression {
			unmprc_is_child(t, node, .callee, child) || (child in (t.list(node, .arguments) or { []int{} })
				&& !(t.flag(node, .optional) or { false })
				&& !unexits_has_optional_chain(t, t.node(node, .callee) or { -1 }))
		}
		.new_expression {
			unmprc_is_child(t, node, .callee, child) || child in (t.list(node, .arguments) or { []int{} })
		}
		.member_expression {
			unmprc_is_child(t, node, .object, child) || ((t.flag(node, .computed) or { false }) && unmprc_is_child(t, node, .property, child)
				&& !(t.flag(node, .optional) or { false })
				&& !unexits_has_optional_chain(t, t.node(node, .object) or { -1 }))
		}
		else {
			un_is_ts_expression_wrapper(t, node) && unmprc_is_child(t, node, .expression, child)
		}
	}
}

// unmprc_is_in_executed_default ports isInAlwaysExecutedParameterDefault: the default of a parameter of
// an executor that `Promise` does not pass.
fn (mut c Checker) unmprc_is_in_executed_default(mut s UnmprcState, node int) bool {
	t := s.t
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0; parent = t.nodes[parent].parent {
		if t.typ(parent) == .assignment_pattern {
			return t.node(parent, .right) or { -1 } == child
				&& c.unmprc_is_executor(s, t.nodes[parent].parent)
				&& !c.unmprc_is_provided_default(s, parent)
		}
		if !c.unmprc_is_evaluated(mut s, parent, child) {
			return false
		}
		child = parent
	}
	return false
}

// unmprc_terminal_finally ports getTerminalTryStatement: its `finally` block, -1 for none.
fn (mut c Checker) unmprc_terminal_finally(mut s UnmprcState, node int) int {
	t := s.t
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0 && !unb_is_function(t, parent); parent = t.nodes[parent].parent {
		if t.typ(parent) == .try_statement {
			finalizer := t.node(parent, .finalizer) or { -1 }
			if finalizer >= 0 && (t.node(parent, .block) or { -1 } == child
				|| t.node(parent, .handler) or { -1 } == child)
				&& c.unexits_is_process_exit_branch(mut s.x, parent, true, UnexitsOptions{}) {
				return finalizer
			}
		}
		child = parent
	}
	return -1
}

// unmprc_is_in_catchable_try ports isInCatchableTryAfterPotentiallyThrowingCode.
fn (mut c Checker) unmprc_is_in_catchable_try(mut s UnmprcState, node int) bool {
	t := s.t
	mut child := node
	mut may_throw := false
	for parent := t.nodes[node].parent; parent >= 0 && !unb_is_function(t, parent); parent = t.nodes[parent].parent {
		match t.typ(parent) {
			.if_statement {
				test := t.node(parent, .test) or { -1 }
				if test != child {
					may_throw = may_throw
						|| !c.unexits_is_definitely_not_throwing_reference(mut s.x, test)
				}
			}
			.sequence_expression {
				if (t.list(parent, .expressions) or { []int{} }).index(child) != 0 {
					may_throw = may_throw
						|| !c.unexits_is_process_exit_expression_at_start(mut s.x, parent)
				}
			}
			.logical_expression {
				if t.node(parent, .right) or { -1 } == child {
					may_throw = may_throw
						|| !c.unexits_is_process_exit_expression_at_start(mut s.x, parent)
				}
			}
			.conditional_expression {
				if t.node(parent, .test) or { -1 } != child {
					may_throw = may_throw
						|| !c.unexits_is_process_exit_expression_at_start(mut s.x, parent)
				}
			}
			.try_statement {
				if t.node(parent, .handler) != none && t.node(parent, .block) or { -1 } == child {
					return may_throw
						|| !c.unexits_is_process_exit_block_at_start(mut s.x, child, true, UnexitsOptions{
							resolver_calls: true
						})
				}
			}
			else {}
		}
		child = parent
	}
	return false
}

// unmprc_is_continue_across_finally ports isContinueAcrossFinally.
fn unmprc_is_continue_across_finally(t &estree.EsTree, node int) bool {
	if t.typ(node) != .continue_statement {
		return false
	}
	label := if name := t.node(node, .label) { t.string_of(name, .name) or { '' } } else { '' }
	mut crosses := false
	mut child := node
	for parent := t.nodes[node].parent; parent >= 0; parent = t.nodes[parent].parent {
		if t.typ(parent) == .try_statement && t.node(parent, .finalizer) != none
			&& (t.node(parent, .block) or { -1 } == child || t.node(parent, .handler) or { -1 } == child) {
			crosses = true
		}
		if (label != '' && t.typ(parent) == .labeled_statement
			&& unexits_label_name(t, parent) == label)
			|| (label == '' && unc_is_loop(t, parent)) {
			return crosses
		}
		child = parent
	}
	return false
}

// unmprc_is_return_without_value ports isNonThrowingReturnBranch.
fn unmprc_is_return_without_value(t &estree.EsTree, node int) bool {
	if t.typ(node) == .return_statement {
		return t.node(node, .argument) == none
	}
	if t.typ(node) != .block_statement {
		return false
	}
	body := unexits_body(t, node)
	return body.len == 1 && unmprc_is_return_without_value(t, body[0])
}

// unmprc_leave runs the exit listeners of the node.
fn (mut c Checker) unmprc_leave(mut s UnmprcState, node int) {
	t := s.t
	typ := t.typ(node)
	if typ == .if_statement {
		test := unexits_test(t, node)
		static_value := c.unb_static_value_for_control_flow(s.x.root, t, test) or { return }
		if !c.unexits_is_definitely_not_throwing_expression(mut s.x, test) {
			return
		}
		key := if stv_to_boolean(static_value.value) {
			estree.Key.consequent
		} else {
			estree.Key.alternate
		}
		if unmprc_is_return_without_value(t, t.node(node, key) or { return }) {
			s.terminate(s.paths[s.paths.len - 1].current, true)
		}
		return
	}
	if typ in [.identifier, .call_expression, .import_expression, .member_expression, .new_expression,
		.throw_statement, .yield_expression] {
		c.unmprc_leave_event(mut s, node)
	}
	if typ in [.array_expression, .assignment_expression, .conditional_expression, .import_expression,
		.logical_expression, .object_expression, .sequence_expression, .template_literal,
		.yield_expression] && c.unexits_is_process_exit_expression_at_start(mut s.x, node) {
		s.terminate(s.paths[s.paths.len - 1].current, true)
	}
}

// unmprc_leave_event is the exit listener of what calls a resolver or may throw.
fn (mut c Checker) unmprc_leave_event(mut s UnmprcState, node int) {
	t := s.t
	top := s.paths.len - 1
	typ := t.typ(node)
	if typ == .call_expression && c.unexits_is_process_exit_call_always_evaluated(mut s.x, node) {
		if c.unmprc_is_in_provided_default(s, node) || c.unmprc_is_in_catchable_try(mut s, node) {
			return
		}
		finalizer := c.unmprc_terminal_finally(mut s, node)
		if finalizer >= 0 {
			s.paths[top].terminated_finally << finalizer
		}
		if c.unmprc_is_in_executed_default(mut s, node) {
			s.terminated[s.an.code_paths[s.paths[top].code_path].initial_segment] = true
		}
		s.terminate(s.paths[top].current, false)
		return
	}
	if typ in [.identifier, .import_expression] && (node in s.x.resolvers
		|| !unmprc_is_directly_awaited(t, node)) {
		return
	}
	executor := if typ == .call_expression { s.x.resolver_executor(node) } else { -1 }
	mut clause := -1
	mut finallys := []int{}
	if executor >= 0 {
		// The resolvers do not throw.
		finallys = unmprc_containing_finallys(t, node)
	} else {
		clause, finallys = unmprc_exception_path(t, node)
		if clause < 0 {
			return
		}
	}
	if c.unmprc_is_in_never_executed_part(s, node)
		|| (executor >= 0 && c.unmprc_is_in_provided_default(s, node)) {
		return
	}
	event := UnmprcEvent{node, executor, clause, finallys}
	for segment in s.paths[top].current {
		if s.an.segments[segment].reachable && segment !in s.terminated {
			mut events := s.events[segment] or { []UnmprcEvent{} }
			events << event
			s.events[segment] = events
		}
	}
	if executor >= 0 && executor !in s.paths[top].executors {
		s.paths[top].executors << executor
	}
}
