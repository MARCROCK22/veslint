module rules

import codepath
import estree
import json2
import treesitter { node_end, node_start }

// Helpers of the rules of eslint-plugin-unicorn 81.0.2 about statements that exit: ports of
// utils/is-branch-exit.js, utils/track-branch-exits.js, utils/block-scope.js, shared/early-exit.js
// and shared/short-body-conditional.js. The functions of is-branch-exit.js keep their names, in
// snake case after the prefix.

// UnexitsContext is the `context` of those helpers for one file, with what they computed: they walk
// the same statements again and again (isBranchExit asks isProcessExitBranch of every level of a
// branch, and that one asks isBranchExit), so the answers that depend only on the node are kept.
struct UnexitsContext {
	root     C.vt_node
	t        &estree.EsTree
	tokens   &SourceTokens
	abs_path string
mut:
	// exit_calls are the nodes isProcessExitCall accepts.
	exit_calls map[int]bool
	// may_exit: the file has a `process.exit()` call or a static block (whose statements are asked as
	// statements). Without them no expression is a process exit.
	may_exit bool
	statics  map[int]StaticValue
	// The answers of 1 (false) and 2 (true) by node: isProcessExitExpression and its AtStart, and
	// isProcessExitBranch without options (with and without checkTryStatements).
	expression_memo map[int]u8
	at_start_memo   map[int]u8
	branch_memo     map[int]u8
	branch_try_memo map[int]u8
	// isBranchExit with isReturnOrThrowStatement and with isThrowStatement.
	return_or_throw_memo map[int]u8
	throw_memo           map[int]u8
	// trackBranchExits: branchAlwaysExits by branch (unexits_always, unexits_never or unexits_ask).
	tracked       map[int]u8
	tracked_built bool
	// asks_branch_exit: the rule gives trackBranchExits its `isExitBranch`, always
	// `branch => isBranchExit(branch, context, branchAlwaysExits)`.
	asks_branch_exit bool
	// resolvers are the resolver identifiers of the executors of no-multiple-promise-resolver-calls
	// and their executor (its isAdditionalStatementDefinitelyNotThrowing).
	resolvers map[int]int
}

const unexits_no = u8(1)
const unexits_yes = u8(2)

const unexits_always = u8(1)
const unexits_never = u8(2)
const unexits_ask = u8(3)

// unexits_context makes the context of a file.
fn (mut c Checker) unexits_context(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, abs_path string) UnexitsContext {
	mut x := UnexitsContext{
		root:     root
		t:        unsafe { t }
		tokens:   unsafe { tokens }
		abs_path: abs_path
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .static_block {
			x.may_exit = true
		} else if t.typ(node) == .call_expression && c.unexits_is_exit_call_shape(root, t, node) {
			x.exit_calls[node] = true
			x.may_exit = true
		}
	}
	return x
}

// unexits_is_exit_call_shape ports isProcessExitCall for a CallExpression.
fn (mut c Checker) unexits_is_exit_call_shape(root C.vt_node, t &estree.EsTree, node int) bool {
	callee := un_unwrap_ts_expression(t, t.node(node, .callee) or { return false })
	if t.typ(callee) != .member_expression || (t.flag(node, .optional) or { false })
		|| (t.flag(callee, .optional) or { false }) || (t.flag(callee, .computed) or { false }) {
		return false
	}
	object := t.node(callee, .object) or { return false }
	property := t.node(callee, .property) or { return false }
	return t.typ(object) == .identifier && (t.string_of(object, .name) or { '' }) == 'process'
		&& t.typ(property) == .identifier && (t.string_of(property, .name) or { '' }) == 'exit'
		&& c.unb_is_global_identifier(root, t, object)
}

// is_process_exit_call ports isProcessExitCall.
fn (x &UnexitsContext) is_process_exit_call(node int) bool {
	return node in x.exit_calls
}

// UnexitsExitKind is a `branchAlwaysExits` parameter of isBranchExit.
enum UnexitsExitKind {
	never           // isNeverExiting
	throws          // isThrowStatement
	return_or_throw // isReturnOrThrowStatement
	tracked         // the predicate trackBranchExits returns
	settled         // a return or throw (also under wrappers), or `tracked`
	switch_case     // caseBranchAlwaysExits of the switch `node` over `inner`
	loop_body       // isLoopBodyAlwaysExits: a break from the loop `node`, or a continue to `enclosing`
}

@[heap]
struct UnexitsExit {
	kind      UnexitsExitKind
	node      int          = -1
	enclosing int          = -1
	inner     &UnexitsExit = unsafe { nil }
}

const unexits_exit_never = &UnexitsExit{
	kind: .never
}
const unexits_exit_throws = &UnexitsExit{
	kind: .throws
}
const unexits_exit_return_or_throw = &UnexitsExit{
	kind: .return_or_throw
}
const unexits_exit_tracked = &UnexitsExit{
	kind: .tracked
}
const unexits_exit_settled = &UnexitsExit{
	kind: .settled
}

// UnexitsOptions are the options of isProcessExitBranch and the others. `exit_switch` is
// isAdditionalStatementAlwaysExits, always `isControlFlowExitFromSwitch(statement, exit_switch)`;
// `resolver_calls` is isAdditionalStatementDefinitelyNotThrowing, always the resolver calls without
// arguments (no-multiple-promise-resolver-calls).
struct UnexitsOptions {
	exit_switch    int = -1
	resolver_calls bool
}

fn (o UnexitsOptions) is_default() bool {
	return o.exit_switch < 0 && !o.resolver_calls
}

// unexits_exits applies the predicate to a node.
fn (mut c Checker) unexits_exits(mut x UnexitsContext, by &UnexitsExit, node int) bool {
	return match by.kind {
		.never {
			false
		}
		.throws {
			x.t.typ(node) == .throw_statement
		}
		.return_or_throw {
			unc_is_return_or_throw(x.t, node)
		}
		.tracked {
			c.unexits_branch_always_exits(mut x, node)
		}
		.settled {
			unc_is_return_or_throw(x.t, un_unwrap_chain_and_ts_expression(x.t, node))
				|| c.unexits_branch_always_exits(mut x, node)
		}
		.switch_case {
			unc_is_return_or_throw(x.t, node) || c.unexits_exits(mut x, by.inner, node)
				|| unexits_is_control_flow_exit_from_switch(x.t, node, by.node)
		}
		.loop_body {
			unexits_is_break_from_loop(x.t, node, by.node)
				|| (by.enclosing >= 0 && unexits_is_continue_to_loop(x.t, node, by.enclosing))
		}
	}
}

// unexits_static is getStaticValueForControlFlow, kept by node.
fn (mut c Checker) unexits_static(mut x UnexitsContext, node int) ?StaticValue {
	if node < 0 {
		return none
	}
	if node !in x.statics {
		x.statics[node] = c.unb_static_value_for_control_flow(x.root, x.t, node) or { StaticValue{} }
	}
	value := x.statics[node] or { return none }
	return if value.found { value } else { none }
}

fn unexits_is_nullish(value StaticValue) bool {
	return value.value.kind in [.null_, .undefined_]
}

fn unexits_test(t &estree.EsTree, node int) int {
	return t.node(node, .test) or { -1 }
}

// unexits_selected is the branch a test with that value selects, -1 for none.
fn unexits_selected(t &estree.EsTree, node int, value StaticValue) int {
	return if stv_to_boolean(value.value) {
		t.node(node, .consequent) or { -1 }
	} else {
		t.node(node, .alternate) or { -1 }
	}
}

fn unexits_body(t &estree.EsTree, node int) []int {
	return t.list(node, .body) or { []int{} }
}

fn (mut c Checker) unexits_is_definitely_not_throwing(mut x UnexitsContext, node int) bool {
	t := x.t
	if t.typ(node) == .sequence_expression {
		for expression in t.list(node, .expressions) or { []int{} } {
			if !c.unexits_is_definitely_not_throwing_expression(mut x, expression) {
				return false
			}
		}
		return true
	}
	if t.typ(node) == .chain_expression {
		expression := t.node(node, .expression) or { -1 }
		if un_is_type(t, expression, .member_expression) && (t.flag(expression, .optional) or { false }) {
			if value := c.unexits_static(mut x, t.node(expression, .object) or { -1 }) {
				if unexits_is_nullish(value) {
					return true
				}
			}
		}
	}
	return c.unexits_static(mut x, node) != none
}

// unexits_variable is findVariable(sourceCode.getScope(node), node.name), -1 for none.
fn (mut c Checker) unexits_variable(mut x UnexitsContext, node int) int {
	tree := c.scope_tree(x.root)
	return tree.find_variable(c.unb_scope_of(x.root, x.t, node), x.t.string_of(node, .name) or {
		return -1
	}, -1)
}

fn (mut c Checker) unexits_is_not_in_temporal_dead_zone(mut x UnexitsContext, node int) bool {
	v := c.unexits_variable(mut x, node)
	if v < 0 {
		return true
	}
	start := x.t.nodes[node].start
	tree := c.scope_tree(x.root)
	return !tree.variables[v].defs.any(((it.kind == .variable && it.parent_kind != 'var')
		|| it.kind in [.class_name, .import_binding]) && node_start(it.name) > start)
}

fn (mut c Checker) unexits_is_defined_reference(mut x UnexitsContext, node int) bool {
	return c.unexits_variable(mut x, node) >= 0
		&& c.unexits_is_not_in_temporal_dead_zone(mut x, node)
}

fn (mut c Checker) unexits_is_not_throwing_assignment_identifier(mut x UnexitsContext, node int) bool {
	tree := c.scope_tree(x.root)
	return !tree.is_strict(c.unb_scope_of(x.root, x.t, node)) || c.unexits_variable(mut x, node) >= 0
}

fn (mut c Checker) unexits_is_not_read_only(mut x UnexitsContext, node int) bool {
	v := c.unexits_variable(mut x, node)
	if v < 0 {
		return true
	}
	tree := c.scope_tree(x.root)
	return !tree.variables[v].defs.any((it.kind == .variable && it.parent_kind == 'const')
		|| it.kind in [.class_name, .import_binding])
}

fn (mut c Checker) unexits_is_definitely_not_nullish(mut x UnexitsContext, node int) bool {
	value := c.unexits_static(mut x, node) or { return false }
	return !unexits_is_nullish(value)
}

fn (mut c Checker) unexits_is_valid_class_heritage(mut x UnexitsContext, node int) bool {
	value := c.unexits_static(mut x, node) or { return false }
	return value.value.kind in [.null_, .function_]
}

fn (mut c Checker) unexits_is_not_throwing_member(mut x UnexitsContext, node int) bool {
	t := x.t
	if t.typ(node) != .member_expression || (t.flag(node, .optional) or { false }) {
		return false
	}
	object := t.node(node, .object) or { return false }
	return !unexits_has_optional_chain(t, object)
		&& (un_is_empty_array(t, object) || un_is_empty_object(t, object)
			|| c.unexits_is_definitely_not_nullish(mut x, object))
		&& (!(t.flag(node, .computed) or { false })
			|| c.unexits_is_definitely_not_throwing_expression(mut x, t.node(node, .property) or { -1 }))
}

fn (mut c Checker) unexits_is_not_throwing_assignment_target(mut x UnexitsContext, node int) bool {
	return (x.t.typ(node) == .identifier && c.unexits_is_not_in_temporal_dead_zone(mut x, node)
		&& c.unexits_is_not_read_only(mut x, node)
		&& c.unexits_is_not_throwing_assignment_identifier(mut x, node))
		|| c.unexits_is_not_throwing_member(mut x, node)
}

fn (mut c Checker) unexits_is_not_throwing_assignment_target_read(mut x UnexitsContext, node int) bool {
	return (x.t.typ(node) == .identifier && c.unexits_is_defined_reference(mut x, node))
		|| c.unexits_is_not_throwing_member(mut x, node)
}

fn (mut c Checker) unexits_is_assignment_right_evaluated(mut x UnexitsContext, node int) bool {
	t := x.t
	left := t.node(node, .left) or { return false }
	operator := t.string_of(node, .operator) or { '' }
	if operator == '=' {
		return t.typ(left) in [.identifier, .array_pattern, .object_pattern]
			|| c.unexits_is_not_throwing_member(mut x, left)
	}
	if !c.unexits_is_not_throwing_assignment_target_read(mut x, left) {
		return false
	}
	if unb_arithmetic_or_bitwise_operator(t, node) != '' {
		return true
	}
	value := c.unexits_static(mut x, left) or { return false }
	return match operator {
		'&&=' { stv_to_boolean(value.value) }
		'||=' { !stv_to_boolean(value.value) }
		else { unexits_is_nullish(value) }
	}
}

fn (mut c Checker) unexits_is_definitely_not_throwing_expression(mut x UnexitsContext, node int) bool {
	if node < 0 {
		return false
	}
	t := x.t
	if t.typ(node) == .assignment_expression {
		return (t.string_of(node, .operator) or { '' }) == '='
			&& c.unexits_is_not_throwing_assignment_target(mut x, t.node(node, .left) or { return false })
			&& c.unexits_is_definitely_not_throwing(mut x, t.node(node, .right) or { return false })
	}
	return c.unexits_is_definitely_not_throwing(mut x, node)
}

fn (mut c Checker) unexits_is_definitely_not_throwing_reference(mut x UnexitsContext, from int) bool {
	node := un_unwrap_ts_expression(x.t, from)
	if un_is_type(x.t, node, .identifier) {
		return c.unexits_is_defined_reference(mut x, node)
	}
	return c.unexits_is_definitely_not_throwing_expression(mut x, node)
}

fn (mut c Checker) unexits_is_definitely_not_throwing_statement(mut x UnexitsContext, node int) bool {
	t := x.t
	match t.typ(node) {
		.expression_statement {
			return c.unexits_is_definitely_not_throwing_expression(mut x, t.node(node, .expression) or {
				-1
			})
		}
		.block_statement {
			for statement in unexits_body(t, node) {
				if !c.unexits_is_definitely_not_throwing_statement(mut x, statement) {
					return false
				}
			}
			return true
		}
		.empty_statement, .function_declaration {
			return true
		}
		.variable_declaration {
			if unc_is_using_declaration(t, node) {
				return false
			}
			for declaration in t.list(node, .declarations) or { []int{} } {
				if !un_is_type(t, t.node(declaration, .id) or { -1 }, .identifier) {
					return false
				}
				init := t.node(declaration, .init) or { continue }
				if !c.unexits_is_definitely_not_throwing_expression(mut x, init) {
					return false
				}
			}
			return true
		}
		else {
			return false
		}
	}
}

// unexits_is_not_throwing_with_options ports isDefinitelyNotThrowingStatementWithOptions.
fn (mut c Checker) unexits_is_not_throwing_with_options(mut x UnexitsContext, node int, options UnexitsOptions) bool {
	return c.unexits_is_definitely_not_throwing_statement(mut x, node)
		|| (options.resolver_calls && x.is_zero_argument_resolver_call(node))
}

// is_zero_argument_resolver_call ports isDefinitelyNotThrowingResolverStatement of
// no-multiple-promise-resolver-calls: `resolve();`.
fn (x &UnexitsContext) is_zero_argument_resolver_call(statement int) bool {
	call := x.t.node(statement, .expression) or { return false }
	return x.t.typ(statement) == .expression_statement && x.t.typ(call) == .call_expression
		&& (x.t.list(call, .arguments) or { []int{} }).len == 0 && x.resolver_executor(call) >= 0
}

// resolver_executor ports getResolverExecutor for a CallExpression (-1 for none).
fn (x &UnexitsContext) resolver_executor(call int) int {
	callee := un_unwrap_ts_expression(x.t, x.t.node(call, .callee) or { return -1 })
	return if un_is_type(x.t, callee, .identifier) { x.resolvers[callee] or { -1 } } else { -1 }
}

fn (mut c Checker) unexits_is_not_throwing_all(mut x UnexitsContext, statements []int, options UnexitsOptions) bool {
	for statement in statements {
		if !c.unexits_is_not_throwing_with_options(mut x, statement, options) {
			return false
		}
	}
	return true
}

fn unexits_is_return_without_value(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .return_statement) && t.node(node, .argument) == none
}

fn (mut c Checker) unexits_is_non_throwing_conditional_return(mut x UnexitsContext, node int) bool {
	t := x.t
	if t.typ(node) != .if_statement || t.node(node, .alternate) != none {
		return false
	}
	test := unexits_test(t, node)
	if !c.unexits_is_definitely_not_throwing_expression(mut x, test) {
		return false
	}
	consequent := t.node(node, .consequent) or { return false }
	if !unexits_is_return_without_value(t, consequent) {
		body := unexits_body(t, consequent)
		if t.typ(consequent) != .block_statement || body.len != 1
			|| !unexits_is_return_without_value(t, body[0]) {
			return false
		}
	}
	value := c.unexits_static(mut x, test) or { return false }
	return !stv_to_boolean(value.value)
}

fn (mut c Checker) unexits_is_process_exit_variable_declaration(mut x UnexitsContext, node int) bool {
	for declaration in x.t.list(node, .declarations) or { []int{} } {
		if c.unexits_is_process_exit_expression(mut x, x.t.node(declaration, .init) or { -1 }) {
			return true
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_variable_declaration_at_start(mut x UnexitsContext, node int) bool {
	t := x.t
	for declaration in t.list(node, .declarations) or { []int{} } {
		init := t.node(declaration, .init) or { continue }
		if c.unexits_is_process_exit_expression_at_start(mut x, init) {
			return true
		}
		if unc_is_using_declaration(t, node) {
			return false
		}
		if !un_is_type(t, t.node(declaration, .id) or { -1 }, .identifier)
			|| !c.unexits_is_definitely_not_throwing_expression(mut x, init) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_statement_list_at_start(mut x UnexitsContext, statements []int, check_try bool, options UnexitsOptions) bool {
	for statement in statements {
		if c.unexits_is_process_exit_branch_at_start(mut x, statement, check_try, options) {
			return true
		}
		if options.exit_switch >= 0
			&& unexits_is_control_flow_exit_from_switch(x.t, statement, options.exit_switch) {
			return true
		}
		if c.unexits_is_non_throwing_conditional_return(mut x, statement) {
			continue
		}
		if !c.unexits_is_not_throwing_with_options(mut x, statement, options) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_block_at_start(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	return !c.unexits_has_possibly_throwing_class_heritage(mut x, branch)
		&& c.unexits_is_process_exit_statement_list_at_start(mut x, unexits_body(x.t, branch), check_try, options)
}

// unexits_has_optional_chain ports hasOptionalChainInCurrentChain.
fn unexits_has_optional_chain(t &estree.EsTree, from int) bool {
	mut node := from
	for node >= 0 {
		key := match t.typ(node) {
			.member_expression { estree.Key.object }
			.call_expression { estree.Key.callee }
			else { return false }
		}
		if t.flag(node, .optional) or { false } {
			return true
		}
		node = t.node(node, key) or { -1 }
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_call_always_evaluated(mut x UnexitsContext, node int) bool {
	if !c.unexits_is_process_exit_call_at_start(mut x, node) {
		return false
	}
	t := x.t
	mut child := node
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if unb_is_function(t, parent) {
			return true
		}
		match t.typ(parent) {
			.class_declaration, .class_expression {
				super_class := t.node(parent, .super_class) or { -1 }
				if super_class >= 0 && super_class != child
					&& !c.unexits_is_process_exit_expression_at_start(mut x, super_class)
					&& !c.unexits_is_valid_class_heritage(mut x, super_class) {
					return false
				}
			}
			.call_expression {
				if child in (t.list(parent, .arguments) or { []int{} })
					&& ((t.flag(parent, .optional) or { false })
						|| unexits_has_optional_chain(t, t.node(parent, .callee) or { -1 })) {
					return false
				}
			}
			.member_expression {
				if (t.flag(parent, .computed) or { false }) && t.node(parent, .property) or { -1 } == child
					&& ((t.flag(parent, .optional) or { false })
						|| unexits_has_optional_chain(t, t.node(parent, .object) or { -1 })) {
					return false
				}
			}
			else {}
		}
		child = parent
		parent = t.nodes[parent].parent
	}
	return true
}

// unexits_any_exit is `nodes.some(node => isProcessExitExpression(node))`.
fn (mut c Checker) unexits_any_exit(mut x UnexitsContext, nodes []int) bool {
	for node in nodes {
		if c.unexits_is_process_exit_expression(mut x, node) {
			return true
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_expression_list_at_start(mut x UnexitsContext, expressions []int) bool {
	for expression in expressions {
		if expression < 0 {
			continue
		}
		if c.unexits_is_process_exit_expression_at_start(mut x, expression) {
			return true
		}
		if !c.unexits_is_definitely_not_throwing_expression(mut x, expression) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_is_logical_right_evaluated(mut x UnexitsContext, node int) bool {
	left := x.t.node(node, .left) or { return false }
	value := c.unexits_static(mut x, left) or { return false }
	if !c.unexits_is_definitely_not_throwing_expression(mut x, left) {
		return false
	}
	operator := x.t.string_of(node, .operator) or { '' }
	return match operator {
		'&&' { stv_to_boolean(value.value) }
		'||' { !stv_to_boolean(value.value) }
		else { unexits_is_nullish(value) }
	}
}

// unexits_known_test is the static value of a test that cannot throw.
fn (mut c Checker) unexits_known_test(mut x UnexitsContext, test int) ?StaticValue {
	value := c.unexits_static(mut x, test)?
	if !c.unexits_is_definitely_not_throwing_expression(mut x, test) {
		return none
	}
	return value
}

fn (mut c Checker) unexits_is_process_exit_expression(mut x UnexitsContext, node int) bool {
	if node < 0 || !x.may_exit {
		return false
	}
	if known := x.expression_memo[node] {
		return known == unexits_yes
	}
	exits := c.unexits_process_exit_expression(mut x, node)
	x.expression_memo[node] = if exits { unexits_yes } else { unexits_no }
	return exits
}

fn (mut c Checker) unexits_process_exit_expression(mut x UnexitsContext, node int) bool {
	t := x.t
	if x.is_process_exit_call(node) {
		return true
	}
	if un_is_ts_expression_wrapper(t, node) {
		return c.unexits_is_process_exit_expression(mut x, t.node(node, .expression) or { -1 })
	}
	match t.typ(node) {
		.chain_expression {
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .expression) or { -1 })
		}
		.spread_element, .yield_expression, .unary_expression, .await_expression {
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .argument) or { -1 })
		}
		.call_expression, .new_expression {
			callee := t.node(node, .callee) or { -1 }
			if c.unexits_is_process_exit_expression(mut x, callee) {
				return true
			}
			if t.typ(node) == .call_expression
				&& ((t.flag(node, .optional) or { false }) || unexits_has_optional_chain(t, callee)) {
				return false
			}
			return c.unexits_is_definitely_not_throwing_reference(mut x, callee)
				&& c.unexits_any_exit(mut x, t.list(node, .arguments) or { []int{} })
		}
		.member_expression {
			object := t.node(node, .object) or { -1 }
			return c.unexits_is_process_exit_expression(mut x, object)
				|| ((t.flag(node, .computed) or { false }) && !(t.flag(node, .optional) or { false })
					&& !unexits_has_optional_chain(t, object)
					&& c.unexits_is_definitely_not_throwing_reference(mut x, object)
					&& c.unexits_is_process_exit_expression(mut x, t.node(node, .property) or { -1 }))
		}
		.array_expression {
			return c.unexits_any_exit(mut x, t.list(node, .elements) or { []int{} })
		}
		.object_expression {
			for property in t.list(node, .properties) or { []int{} } {
				if t.typ(property) == .spread_element {
					if c.unexits_is_process_exit_expression(mut x, t.node(property, .argument) or { -1 }) {
						return true
					}
				} else if ((t.flag(property, .computed) or { false })
					&& c.unexits_is_process_exit_expression(mut x, t.node(property, .key) or { -1 }))
					|| c.unexits_is_process_exit_expression(mut x, t.node(property, .value) or { -1 }) {
					return true
				}
			}
			return false
		}
		.assignment_expression {
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .left) or { -1 })
				|| (c.unexits_is_assignment_right_evaluated(mut x, node)
					&& c.unexits_is_process_exit_expression(mut x, t.node(node, .right) or { -1 }))
		}
		.import_expression {
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .source) or { -1 })
		}
		.template_literal, .sequence_expression {
			return c.unexits_any_exit(mut x, t.list(node, .expressions) or { []int{} })
		}
		.tagged_template_expression {
			tag := t.node(node, .tag) or { -1 }
			return c.unexits_is_process_exit_expression(mut x, tag)
				|| (c.unexits_is_definitely_not_throwing_reference(mut x, tag)
					&& c.unexits_any_exit(mut x, unexits_quasi_expressions(t, node)))
		}
		.class_expression {
			return c.unexits_is_process_exit_class(mut x, node, true, UnexitsOptions{})
		}
		.conditional_expression {
			test := unexits_test(t, node)
			if c.unexits_is_process_exit_expression(mut x, test) {
				return true
			}
			if value := c.unexits_known_test(mut x, test) {
				return c.unexits_is_process_exit_expression(mut x, unexits_selected(t, node, value))
			}
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .consequent) or { -1 })
				&& c.unexits_is_process_exit_expression(mut x, t.node(node, .alternate) or { -1 })
		}
		.logical_expression {
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .left) or { -1 })
				|| (c.unexits_is_logical_right_evaluated(mut x, node)
					&& c.unexits_is_process_exit_expression(mut x, t.node(node, .right) or { -1 }))
		}
		.binary_expression {
			return c.unexits_is_process_exit_expression(mut x, t.node(node, .left) or { -1 })
				|| c.unexits_is_process_exit_expression(mut x, t.node(node, .right) or { -1 })
		}
		else {
			return false
		}
	}
}

fn unexits_quasi_expressions(t &estree.EsTree, node int) []int {
	return t.list(t.node(node, .quasi) or { return [] }, .expressions) or { []int{} }
}

fn (mut c Checker) unexits_has_labeled_break_before_process_exit(mut x UnexitsContext, node int, label string) bool {
	t := x.t
	if unb_is_function(t, node) {
		return false
	}
	match t.typ(node) {
		.break_statement {
			target := t.node(node, .label) or { return false }
			return (t.string_of(target, .name) or { '' }) == label
		}
		.labeled_statement {
			if (t.string_of(t.node(node, .label) or { -1 }, .name) or { '' }) == label {
				return false
			}
		}
		.if_statement {
			test := unexits_test(t, node)
			if c.unexits_is_process_exit_expression_at_start(mut x, test) {
				return false
			}
			if value := c.unexits_known_test(mut x, test) {
				selected := unexits_selected(t, node, value)
				return selected >= 0
					&& c.unexits_has_labeled_break_before_process_exit(mut x, selected, label)
			}
		}
		else {}
	}
	if c.unexits_is_process_exit_expression(mut x, t.node(node, .expression) or { -1 }) {
		return false
	}
	if t.typ(node) == .block_statement {
		for statement in unexits_body(t, node) {
			if c.unexits_has_labeled_break_before_process_exit(mut x, statement, label) {
				return true
			}
			if c.unexits_is_process_exit_branch(mut x, statement, true, UnexitsOptions{}) {
				return false
			}
		}
		return false
	}
	for child in t.children(node) {
		if c.unexits_has_labeled_break_before_process_exit(mut x, child, label) {
			return true
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_object_at_start(mut x UnexitsContext, node int) bool {
	t := x.t
	for property in t.list(node, .properties) or { []int{} } {
		if t.typ(property) == .spread_element {
			argument := t.node(property, .argument) or { -1 }
			if c.unexits_is_process_exit_expression_at_start(mut x, argument) {
				return true
			}
			if !c.unexits_is_definitely_not_throwing_expression(mut x, argument) {
				return false
			}
			continue
		}
		if t.flag(property, .computed) or { false } {
			key := t.node(property, .key) or { -1 }
			if c.unexits_is_process_exit_expression_at_start(mut x, key) {
				return true
			}
			if !c.unexits_is_definitely_not_throwing_expression(mut x, key) {
				return false
			}
		}
		value := t.node(property, .value) or { -1 }
		if c.unexits_is_process_exit_expression_at_start(mut x, value) {
			return true
		}
		if !c.unexits_is_definitely_not_throwing_expression(mut x, value) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_call_at_start(mut x UnexitsContext, node int) bool {
	if !x.is_process_exit_call(node) {
		return false
	}
	arguments := x.t.list(node, .arguments) or { []int{} }
	mut safe := true
	for argument in arguments {
		if !c.unexits_is_definitely_not_throwing_expression(mut x, argument) {
			safe = false
			break
		}
	}
	return safe || c.unexits_is_process_exit_expression_list_at_start(mut x, arguments)
}

fn (mut c Checker) unexits_is_process_exit_expression_at_start(mut x UnexitsContext, node int) bool {
	if node < 0 || !x.may_exit {
		return false
	}
	if known := x.at_start_memo[node] {
		return known == unexits_yes
	}
	exits := c.unexits_process_exit_expression_at_start(mut x, node)
	x.at_start_memo[node] = if exits { unexits_yes } else { unexits_no }
	return exits
}

fn (mut c Checker) unexits_process_exit_expression_at_start(mut x UnexitsContext, node int) bool {
	t := x.t
	if c.unexits_is_process_exit_call_at_start(mut x, node) {
		return true
	}
	if un_is_ts_expression_wrapper(t, node) {
		return c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .expression) or { -1 })
	}
	match t.typ(node) {
		.chain_expression {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .expression) or {
				-1
			})
		}
		.spread_element, .yield_expression, .unary_expression, .await_expression {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .argument) or { -1 })
		}
		.call_expression, .new_expression {
			callee := t.node(node, .callee) or { -1 }
			if c.unexits_is_process_exit_expression_at_start(mut x, callee) {
				return true
			}
			if t.typ(node) == .call_expression
				&& ((t.flag(node, .optional) or { false }) || unexits_has_optional_chain(t, callee)) {
				return false
			}
			return c.unexits_is_definitely_not_throwing_reference(mut x, callee)
				&& c.unexits_is_process_exit_expression_list_at_start(mut x, t.list(node, .arguments) or {
					[]int{}
				})
		}
		.member_expression {
			object := t.node(node, .object) or { -1 }
			return c.unexits_is_process_exit_expression_at_start(mut x, object)
				|| ((t.flag(node, .computed) or { false }) && !(t.flag(node, .optional) or { false })
					&& !unexits_has_optional_chain(t, object)
					&& (un_is_empty_array(t, object) || un_is_empty_object(t, object))
					&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .property) or { -1 }))
		}
		.array_expression {
			return c.unexits_is_process_exit_expression_list_at_start(mut x, t.list(node, .elements) or {
				[]int{}
			})
		}
		.object_expression {
			return c.unexits_is_process_exit_object_at_start(mut x, node)
		}
		.class_expression {
			return c.unexits_is_process_exit_class_at_start(mut x, node, true, UnexitsOptions{})
		}
		.assignment_expression {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .left) or { -1 })
				|| (c.unexits_is_assignment_right_evaluated(mut x, node)
					&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .right) or { -1 }))
		}
		.tagged_template_expression {
			tag := t.node(node, .tag) or { -1 }
			return c.unexits_is_process_exit_expression_at_start(mut x, tag)
				|| (c.unexits_is_definitely_not_throwing_reference(mut x, tag)
					&& c.unexits_is_process_exit_expression_list_at_start(mut x, unexits_quasi_expressions(t,
						node)))
		}
		.import_expression {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .source) or { -1 })
		}
		.template_literal, .sequence_expression {
			return c.unexits_is_process_exit_expression_list_at_start(mut x, t.list(node, .expressions) or {
				[]int{}
			})
		}
		.logical_expression {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .left) or { -1 })
				|| (c.unexits_is_logical_right_evaluated(mut x, node)
					&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .right) or { -1 }))
		}
		.binary_expression {
			left := t.node(node, .left) or { -1 }
			return c.unexits_is_process_exit_expression_at_start(mut x, left)
				|| (c.unexits_is_definitely_not_throwing_expression(mut x, left)
					&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .right) or { -1 }))
		}
		.conditional_expression {
			test := unexits_test(t, node)
			if c.unexits_is_process_exit_expression_at_start(mut x, test) {
				return true
			}
			if value := c.unexits_known_test(mut x, test) {
				return c.unexits_is_process_exit_expression_at_start(mut x, unexits_selected(t, node,
					value))
			}
			return c.unexits_is_definitely_not_throwing_reference(mut x, test)
				&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .consequent) or { -1 })
				&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(node, .alternate) or { -1 })
		}
		else {
			return false
		}
	}
}

fn (mut c Checker) unexits_has_possibly_throwing_class_heritage(mut x UnexitsContext, node int) bool {
	t := x.t
	if t.typ(node) != .static_block {
		return false
	}
	class := t.nodes[t.nodes[node].parent].parent
	super_class := t.node(class, .super_class) or { return false }
	return !c.unexits_is_process_exit_expression_at_start(mut x, super_class)
		&& !c.unexits_is_valid_class_heritage(mut x, super_class)
}

fn (mut c Checker) unexits_is_process_exit_try(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	if finalizer := t.node(branch, .finalizer) {
		if c.unexits_is_process_exit_branch(mut x, finalizer, true, options) {
			return true
		}
	}
	block := t.node(branch, .block) or { return false }
	handler := t.node(branch, .handler) or {
		return c.unexits_is_process_exit_branch(mut x, block, check_try, options)
	}
	return c.unexits_is_process_exit_block_at_start(mut x, block, check_try, options)
		|| (c.unexits_is_branch_exit(mut x, block, unexits_exit_throws)
			&& c.unexits_is_process_exit_branch(mut x, handler, check_try, options))
}

fn (mut c Checker) unexits_is_process_exit_block(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	for statement in unexits_body(x.t, branch) {
		if c.unexits_is_process_exit_branch(mut x, statement, check_try, options) {
			return true
		}
		if unc_is_return_or_throw(x.t, statement)
			|| c.unexits_is_branch_exit(mut x, statement, unexits_exit_return_or_throw) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_conditional_at_start(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	test := unexits_test(t, branch)
	if c.unexits_is_process_exit_expression_at_start(mut x, test) {
		return true
	}
	if value := c.unexits_known_test(mut x, test) {
		selected := unexits_selected(t, branch, value)
		return selected >= 0
			&& c.unexits_is_process_exit_branch_at_start(mut x, selected, check_try, options)
	}
	alternate := t.node(branch, .alternate) or { return false }
	return c.unexits_is_definitely_not_throwing_reference(mut x, test)
		&& c.unexits_is_process_exit_branch_at_start(mut x, t.node(branch, .consequent) or { return false }, check_try, options)
		&& c.unexits_is_process_exit_branch_at_start(mut x, alternate, check_try, options)
}

fn (mut c Checker) unexits_is_process_exit_try_at_start(mut x UnexitsContext, branch int, check_try bool, from UnexitsOptions) bool {
	t := x.t
	mut options := from
	if finalizer := t.node(branch, .finalizer) {
		if c.unexits_is_process_exit_branch_at_start(mut x, finalizer, check_try, options) {
			return true
		}
		if options.exit_switch >= 0
			&& !c.unexits_is_not_throwing_with_options(mut x, finalizer, options) {
			options = UnexitsOptions{
				resolver_calls: options.resolver_calls
			}
		}
	}
	if t.node(branch, .handler) != none {
		return c.unexits_is_process_exit_try(mut x, branch, check_try, options)
	}
	return c.unexits_is_process_exit_block_at_start(mut x, t.node(branch, .block) or { return false }, check_try, options)
}

// UnexitsLoopState is the `state` of isProcessExitDoWhileBody and the others.
struct UnexitsLoopState {
	check_try      bool
	enclosing      int
	at_start       bool
	last_statement bool
	exits_at_test  bool
	options        UnexitsOptions
}

fn (mut c Checker) unexits_is_process_exit_do_while_body(mut x UnexitsContext, node int, loop int, state UnexitsLoopState) bool {
	t := x.t
	options := state.options
	is_block := t.typ(node) == .block_statement
	if !is_block {
		if state.at_start {
			if c.unexits_is_process_exit_branch_at_start(mut x, node, state.check_try, options) {
				return true
			}
		} else {
			if c.unexits_is_process_exit_branch(mut x, node, state.check_try, options) {
				return true
			}
			if c.unexits_is_branch_exit(mut x, node, unexits_exit_return_or_throw)
				&& !(t.typ(node) == .switch_statement
					&& unexits_has_control_flow_exit_from_loop(t, node, loop)) {
				return true
			}
		}
	}
	if c.unexits_is_not_throwing_with_options(mut x, node, options)
		|| unexits_is_continue_to_loop(t, node, loop) {
		return state.exits_at_test
	}
	if t.typ(node) == .labeled_statement {
		body := t.node(node, .body) or { -1 }
		if unc_is_loop(t, body) {
			return c.unexits_is_process_exit_do_while_body(mut x, body, loop, state)
		}
	}
	if t.typ(node) == .if_statement {
		test := unexits_test(t, node)
		if value := c.unexits_known_test(mut x, test) {
			selected := unexits_selected(t, node, value)
			return if selected >= 0 {
				c.unexits_is_process_exit_do_while_body(mut x, selected, loop, state)
			} else {
				state.exits_at_test
			}
		}
		if !c.unexits_is_definitely_not_throwing_reference(mut x, test)
			|| !c.unexits_is_process_exit_do_while_body(mut x, t.node(node, .consequent) or { return false }, loop, state) {
			return false
		}
		alternate := t.node(node, .alternate) or { return state.exits_at_test }
		return c.unexits_is_process_exit_do_while_body(mut x, alternate, loop, state)
	}
	if !is_block {
		if !state.exits_at_test || !state.last_statement {
			return false
		}
		if t.typ(node) == .switch_statement
			&& (!state.check_try || c.unexits_is_switch_body_not_throwing(mut x, node, loop, options))
			&& !unexits_has_control_flow_exit_before_loop_test(t, node, loop) {
			return true
		}
		return unc_is_loop(t, node)
			&& (!c.unexits_is_infinite_loop(mut x, node) || c.unexits_is_loop_body_always_exits(mut x, node, state))
			&& (!state.check_try || c.unexits_is_loop_header_not_throwing(mut x, node))
			&& (!state.check_try || c.unexits_is_loop_body_always_exits_simply(mut x, t.node(node, .body) or { -1 }, node, state))
			&& !unexits_has_control_flow_exit_before_loop_test(t, node, loop)
	}
	body := unexits_body(t, node)
	if state.at_start {
		if c.unexits_is_process_exit_block_at_start(mut x, node, state.check_try, options) {
			return true
		}
		if c.unexits_is_process_exit_conditional_continue(mut x, body, loop, state) {
			return true
		}
		if body.len > 0 && unexits_is_continue_to_loop(t, body.last(), loop)
			&& c.unexits_is_not_throwing_all(mut x, body[..body.len - 1], options) {
			return state.exits_at_test
		}
		return body.len == 1 && c.unexits_is_process_exit_do_while_body(mut x, body[0], loop, state)
	}
	if body.any(unexits_has_control_flow_exit_from_loop(t, it, loop)) {
		if c.unexits_is_process_exit_conditional_continue(mut x, body, loop, state) {
			return true
		}
		if c.unexits_is_process_exit_do_while_list(mut x, body, loop, state) {
			return true
		}
		return unexits_has_control_flow_exit_from_loop(t, body.last(), loop)
			&& c.unexits_is_process_exit_do_while_body(mut x, body.last(), loop, state)
	}
	return c.unexits_is_process_exit_do_while_list(mut x, body, loop, state)
}

fn (mut c Checker) unexits_is_process_exit_conditional_continue(mut x UnexitsContext, statements []int, loop int, state UnexitsLoopState) bool {
	mut index := -1
	for i, statement in statements {
		if c.unexits_is_conditional_continue_to_loop(mut x, statement, loop) {
			index = i
			break
		}
	}
	if index < 0 || !state.exits_at_test
		|| !c.unexits_is_not_throwing_all(mut x, statements[..index], state.options) {
		return false
	}
	if alternate := x.t.node(statements[index], .alternate) {
		return c.unexits_is_process_exit_do_while_body(mut x, alternate, loop, state)
	}
	return index == statements.len - 1
		|| c.unexits_is_process_exit_do_while_list(mut x, statements[index + 1..], loop, state)
}

fn (mut c Checker) unexits_is_process_exit_do_while_list(mut x UnexitsContext, statements []int, loop int, state UnexitsLoopState) bool {
	mut has_potentially_throwing := false
	for index, statement in statements {
		if state.at_start {
			if c.unexits_is_process_exit_branch_at_start(mut x, statement, state.check_try, state.options) {
				return true
			}
			if unexits_is_continue_to_loop(x.t, statement, loop) {
				return state.exits_at_test
			}
			if !c.unexits_is_not_throwing_with_options(mut x, statement, state.options) {
				return false
			}
			continue
		}
		if c.unexits_is_not_throwing_with_options(mut x, statement, state.options) {
			continue
		}
		if has_potentially_throwing
			&& c.unexits_is_conditional_continue_to_loop(mut x, statement, loop) {
			return false
		}
		if c.unexits_is_process_exit_do_while_body(mut x, statement, loop, UnexitsLoopState{
			...state
			last_statement: index == statements.len - 1
		})
		{
			return true
		}
		if unexits_has_control_flow_exit_from_loop(x.t, statement, loop) {
			return false
		}
		has_potentially_throwing = true
	}
	return false
}

fn (mut c Checker) unexits_is_infinite_loop(mut x UnexitsContext, branch int) bool {
	if x.t.typ(branch) !in [.while_statement, .for_statement] {
		return false
	}
	test := x.t.node(branch, .test) or { return true }
	value := c.unexits_static(mut x, test) or { return false }
	return stv_to_boolean(value.value)
}

fn (mut c Checker) unexits_is_loop_body_always_exits_simply(mut x UnexitsContext, node int, loop int, state UnexitsLoopState) bool {
	t := x.t
	if node < 0 {
		return false
	}
	if unexits_is_break_from_loop(t, node, loop) || unexits_is_continue_to_loop(t, node, loop)
		|| (state.enclosing >= 0 && unexits_is_continue_to_loop(t, node, state.enclosing))
		|| t.typ(node) == .empty_statement {
		return true
	}
	if t.typ(node) == .if_statement
		&& c.unexits_is_definitely_not_throwing_reference(mut x, unexits_test(t, node)) {
		if !c.unexits_is_loop_body_always_exits_simply(mut x, t.node(node, .consequent) or { -1 }, loop, state) {
			return false
		}
		alternate := t.node(node, .alternate) or { return true }
		return c.unexits_is_loop_body_always_exits_simply(mut x, alternate, loop, state)
	}
	if t.typ(node) != .block_statement {
		return false
	}
	body := unexits_body(t, node)
	return body.len == 0
		|| (c.unexits_is_loop_body_always_exits_simply(mut x, body.last(), loop, state)
			&& c.unexits_is_not_throwing_all(mut x, body[..body.len - 1], state.options))
}

fn (mut c Checker) unexits_is_loop_body_always_exits(mut x UnexitsContext, loop int, state UnexitsLoopState) bool {
	body := x.t.node(loop, .body) or { return false }
	return c.unexits_is_loop_body_always_exits_simply(mut x, body, loop, state)
		|| c.unexits_is_branch_exit(mut x, body, &UnexitsExit{
			kind:      .loop_body
			node:      loop
			enclosing: state.enclosing
		})
}

fn (mut c Checker) unexits_is_case_statement_not_throwing(mut x UnexitsContext, statement int, switch int, loop int, options UnexitsOptions) bool {
	t := x.t
	if c.unexits_is_not_throwing_with_options(mut x, statement, options)
		|| unexits_is_break_from_loop(t, statement, switch)
		|| unexits_is_continue_to_loop(t, statement, loop) {
		return true
	}
	if t.typ(statement) != .block_statement {
		return false
	}
	body := unexits_body(t, statement)
	return body.len > 0
		&& c.unexits_is_case_statement_not_throwing(mut x, body.last(), switch, loop, options)
		&& c.unexits_is_not_throwing_all(mut x, body[..body.len - 1], options)
}

fn (mut c Checker) unexits_is_switch_body_not_throwing(mut x UnexitsContext, switch int, loop int, options UnexitsOptions) bool {
	t := x.t
	if !c.unexits_is_definitely_not_throwing_expression(mut x, t.node(switch, .discriminant) or { -1 }) {
		return false
	}
	for switch_case in t.list(switch, .cases) or { []int{} } {
		if test := t.node(switch_case, .test) {
			if !c.unexits_is_definitely_not_throwing_expression(mut x, test) {
				return false
			}
		}
		for statement in t.list(switch_case, .consequent) or { []int{} } {
			if !c.unexits_is_case_statement_not_throwing(mut x, statement, switch, loop, options) {
				return false
			}
		}
	}
	return true
}

fn (mut c Checker) unexits_is_process_exit_infinite_loop_at_start(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	return c.unexits_is_infinite_loop(mut x, branch)
		&& c.unexits_is_process_exit_branch_at_start(mut x, x.t.node(branch, .body) or { return false }, check_try, options)
}

fn (mut c Checker) unexits_is_process_exit_do_while(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions, at_start bool) bool {
	test := unexits_test(x.t, branch)
	return c.unexits_is_process_exit_do_while_body(mut x, x.t.node(branch, .body) or { return false }, branch, UnexitsLoopState{
		check_try:      check_try
		enclosing:      branch
		at_start:       at_start
		last_statement: true
		options:        options
		exits_at_test:  if at_start {
			c.unexits_is_process_exit_expression_at_start(mut x, test)
		} else {
			c.unexits_is_process_exit_expression(mut x, test)
		}
	})
}

fn (mut c Checker) unexits_is_not_throwing_for_init(mut x UnexitsContext, node int) bool {
	return if x.t.typ(node) == .variable_declaration {
		c.unexits_is_definitely_not_throwing_statement(mut x, node)
	} else {
		c.unexits_is_definitely_not_throwing_expression(mut x, node)
	}
}

fn (mut c Checker) unexits_is_loop_header_not_throwing(mut x UnexitsContext, node int) bool {
	t := x.t
	match t.typ(node) {
		.while_statement, .do_while_statement {
			return c.unexits_is_definitely_not_throwing_reference(mut x, unexits_test(t, node))
		}
		.for_statement {
			if init := t.node(node, .init) {
				if !c.unexits_is_not_throwing_for_init(mut x, init) {
					return false
				}
			}
			if test := t.node(node, .test) {
				if !c.unexits_is_definitely_not_throwing_reference(mut x, test) {
					return false
				}
			}
			if update := t.node(node, .update) {
				return c.unexits_is_definitely_not_throwing_expression(mut x, update)
			}
			return true
		}
		.for_in_statement, .for_of_statement {
			left := t.node(node, .left) or { return false }
			is_left_safe := if t.typ(left) == .variable_declaration {
				c.unexits_is_definitely_not_throwing_statement(mut x, left)
			} else {
				c.unexits_is_not_throwing_assignment_target(mut x, left)
			}
			return is_left_safe
				&& c.unexits_is_definitely_not_throwing_expression(mut x, t.node(node, .right) or { -1 })
		}
		else {
			return false
		}
	}
}

fn (mut c Checker) unexits_is_process_exit_loop_at_start(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	match t.typ(branch) {
		.while_statement {
			return c.unexits_is_process_exit_expression_at_start(mut x, unexits_test(t, branch))
				|| c.unexits_is_process_exit_infinite_loop_at_start(mut x, branch, check_try, options)
		}
		.for_statement {
			if init := t.node(branch, .init) {
				exits := if t.typ(init) == .variable_declaration {
					c.unexits_is_process_exit_variable_declaration_at_start(mut x, init)
				} else {
					c.unexits_is_process_exit_expression_at_start(mut x, init)
				}
				if exits {
					return true
				}
				if !c.unexits_is_not_throwing_for_init(mut x, init) {
					return false
				}
			}
			return c.unexits_is_process_exit_expression_at_start(mut x, unexits_test(t, branch))
				|| (c.unexits_is_infinite_loop(mut x, branch)
					&& c.unexits_is_process_exit_expression_at_start(mut x, t.node(branch, .update) or { -1 })
					&& c.unexits_is_definitely_not_throwing_statement(mut x, t.node(branch, .body) or {
						return false
					})) || c.unexits_is_process_exit_infinite_loop_at_start(mut x, branch, check_try, options)
		}
		.for_in_statement, .for_of_statement {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(branch, .right) or { -1 })
		}
		else {
			return false
		}
	}
}

fn (mut c Checker) unexits_is_process_exit_switch_case_at_start(mut x UnexitsContext, switch int, start int, check_try bool, options UnexitsOptions) bool {
	cases := x.t.list(switch, .cases) or { []int{} }
	mut statements := []int{}
	for switch_case in cases[start..] {
		statements << x.t.list(switch_case, .consequent) or { []int{} }
	}
	return c.unexits_is_process_exit_statement_list_at_start(mut x, statements, check_try, UnexitsOptions{
		...options
		exit_switch: switch
	})
}

// unexits_first_exit_case is the index of the first case whose test is a process exit at its start,
// -1 for none.
fn (mut c Checker) unexits_first_exit_case(mut x UnexitsContext, cases []int) int {
	for i, switch_case in cases {
		if c.unexits_is_process_exit_expression_at_start(mut x, unexits_test(x.t, switch_case)) {
			return i
		}
	}
	return -1
}

fn (mut c Checker) unexits_is_process_exit_switch_at_start(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	discriminant := t.node(branch, .discriminant) or { return false }
	if c.unexits_is_process_exit_expression_at_start(mut x, discriminant) {
		return true
	}
	if !c.unexits_is_definitely_not_throwing_reference(mut x, discriminant) {
		return false
	}
	cases := t.list(branch, .cases) or { []int{} }
	first_exit := c.unexits_first_exit_case(mut x, cases)
	mut default_case := -1
	for i, switch_case in cases {
		if t.node(switch_case, .test) == none {
			default_case = i
			break
		}
	}
	for index, switch_case in cases {
		if first_exit != -1 && index >= first_exit {
			break
		}
		if test := t.node(switch_case, .test) {
			if !c.unexits_is_definitely_not_throwing_expression(mut x, test) {
				return false
			}
		}
		if !c.unexits_is_process_exit_switch_case_at_start(mut x, branch, index, check_try, options) {
			return false
		}
	}
	return first_exit != -1 || (default_case != -1
		&& c.unexits_is_process_exit_switch_case_at_start(mut x, branch, default_case, check_try, options))
}

fn unexits_class_elements(t &estree.EsTree, class int) []int {
	return unexits_body(t, t.node(class, .body) or { return [] })
}

fn (mut c Checker) unexits_is_process_exit_class_at_start(mut x UnexitsContext, node int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	if super_class := t.node(node, .super_class) {
		if c.unexits_is_process_exit_expression_at_start(mut x, super_class) {
			return true
		}
		if !c.unexits_is_valid_class_heritage(mut x, super_class) {
			return false
		}
	}
	for element in unexits_class_elements(t, node) {
		if t.flag(element, .computed) or { false } {
			key := t.node(element, .key) or { -1 }
			if c.unexits_is_process_exit_expression_at_start(mut x, key) {
				return true
			}
			if !c.unexits_is_definitely_not_throwing_expression(mut x, key) {
				return false
			}
		}
		if t.typ(element) == .static_block {
			if c.unexits_is_process_exit_block_at_start(mut x, element, check_try, options) {
				return true
			}
			if !c.unexits_is_not_throwing_all(mut x, unexits_body(t, element), options) {
				return false
			}
			continue
		}
		if t.typ(element) != .property_definition || !(t.flag(element, .static_) or { false }) {
			continue
		}
		value := t.node(element, .value) or { continue }
		if c.unexits_is_process_exit_expression_at_start(mut x, value) {
			return true
		}
		if !c.unexits_is_definitely_not_throwing_expression(mut x, value) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_branch_at_start(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	match t.typ(branch) {
		.expression_statement {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(branch, .expression) or {
				-1
			})
		}
		.variable_declaration {
			return c.unexits_is_process_exit_variable_declaration_at_start(mut x, branch)
		}
		.return_statement, .throw_statement {
			return c.unexits_is_process_exit_expression_at_start(mut x, t.node(branch, .argument) or {
				-1
			})
		}
		.if_statement, .conditional_expression {
			return c.unexits_is_process_exit_conditional_at_start(mut x, branch, check_try, options)
		}
		.block_statement {
			return c.unexits_is_process_exit_block_at_start(mut x, branch, check_try, options)
		}
		.try_statement {
			return c.unexits_is_process_exit_try_at_start(mut x, branch, check_try, options)
		}
		.labeled_statement {
			body := t.node(branch, .body) or { return false }
			return !c.unexits_has_labeled_break_before_process_exit(mut x, body, unexits_label_name(t,
				branch)) && c.unexits_is_process_exit_branch_at_start(mut x, body, check_try, options)
		}
		.do_while_statement {
			return c.unexits_is_process_exit_do_while(mut x, branch, check_try, options, true)
		}
		.while_statement, .for_statement, .for_in_statement, .for_of_statement {
			return c.unexits_is_process_exit_loop_at_start(mut x, branch, check_try, options)
		}
		.switch_statement {
			return c.unexits_is_process_exit_switch_at_start(mut x, branch, check_try, options)
		}
		.class_declaration, .class_expression {
			return c.unexits_is_process_exit_class_at_start(mut x, branch, check_try, options)
		}
		else {
			return c.unexits_is_process_exit_branch(mut x, branch, check_try, options)
		}
	}
}

fn unexits_label_name(t &estree.EsTree, node int) string {
	return t.string_of(t.node(node, .label) or { -1 }, .name) or { '' }
}

fn (mut c Checker) unexits_is_process_exit_class(mut x UnexitsContext, node int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	if super_class := t.node(node, .super_class) {
		if c.unexits_is_process_exit_expression(mut x, super_class) {
			return true
		}
		if !c.unexits_is_valid_class_heritage(mut x, super_class) {
			return false
		}
	}
	for element in unexits_class_elements(t, node) {
		if (t.flag(element, .computed) or { false })
			&& c.unexits_is_process_exit_expression(mut x, t.node(element, .key) or { -1 }) {
			return true
		}
		if t.typ(element) == .static_block {
			if c.unexits_is_process_exit_block(mut x, element, check_try, options) {
				return true
			}
			continue
		}
		if t.typ(element) == .property_definition && (t.flag(element, .static_) or { false })
			&& c.unexits_is_process_exit_expression(mut x, t.node(element, .value) or { -1 }) {
			return true
		}
	}
	return false
}

fn (mut c Checker) unexits_is_process_exit_branch(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	if branch < 0 {
		return false
	}
	if !options.is_default() {
		return c.unexits_process_exit_branch(mut x, branch, check_try, options)
	}
	known := if check_try { x.branch_try_memo[branch] } else { x.branch_memo[branch] }
	if known != 0 {
		return known == unexits_yes
	}
	exits := c.unexits_process_exit_branch(mut x, branch, check_try, options)
	answer := if exits { unexits_yes } else { unexits_no }
	if check_try {
		x.branch_try_memo[branch] = answer
	} else {
		x.branch_memo[branch] = answer
	}
	return exits
}

fn (mut c Checker) unexits_process_exit_branch(mut x UnexitsContext, branch int, check_try bool, options UnexitsOptions) bool {
	t := x.t
	if c.unexits_is_process_exit_expression(mut x, branch) {
		return true
	}
	match t.typ(branch) {
		.expression_statement {
			return c.unexits_is_process_exit_expression(mut x, t.node(branch, .expression) or { -1 })
		}
		.return_statement, .throw_statement {
			return c.unexits_is_process_exit_expression(mut x, t.node(branch, .argument) or { -1 })
		}
		.block_statement {
			return c.unexits_is_process_exit_block(mut x, branch, check_try, options)
		}
		.catch_clause {
			return c.unexits_is_process_exit_branch(mut x, t.node(branch, .body) or { -1 }, check_try, options)
		}
		.variable_declaration {
			return c.unexits_is_process_exit_variable_declaration(mut x, branch)
		}
		.do_while_statement {
			return c.unexits_is_process_exit_do_while(mut x, branch, check_try, options, false)
		}
		.while_statement {
			return c.unexits_is_process_exit_expression(mut x, unexits_test(t, branch))
				|| c.unexits_is_process_exit_infinite_loop_at_start(mut x, branch, check_try, options)
		}
		.for_statement {
			if init := t.node(branch, .init) {
				exits := if t.typ(init) == .variable_declaration {
					c.unexits_is_process_exit_variable_declaration(mut x, init)
				} else {
					c.unexits_is_process_exit_expression(mut x, init)
				}
				if exits {
					return true
				}
			}
			return c.unexits_is_process_exit_expression(mut x, unexits_test(t, branch))
				|| (c.unexits_is_infinite_loop(mut x, branch)
					&& c.unexits_is_process_exit_expression(mut x, t.node(branch, .update) or { -1 })
					&& c.unexits_is_definitely_not_throwing_statement(mut x, t.node(branch, .body) or {
						return false
					})) || c.unexits_is_process_exit_infinite_loop_at_start(mut x, branch, check_try, options)
		}
		.for_in_statement, .for_of_statement {
			return c.unexits_is_process_exit_expression(mut x, t.node(branch, .right) or { -1 })
		}
		.class_declaration, .class_expression {
			return c.unexits_is_process_exit_class(mut x, branch, check_try, options)
		}
		.labeled_statement {
			body := t.node(branch, .body) or { return false }
			return !c.unexits_has_labeled_break_before_process_exit(mut x, body, unexits_label_name(t,
				branch)) && c.unexits_is_process_exit_branch(mut x, body, check_try, options)
		}
		.try_statement {
			return c.unexits_is_process_exit_try(mut x, branch, check_try, options)
		}
		.switch_statement {
			return c.unexits_is_process_exit_expression(mut x, t.node(branch, .discriminant) or { -1 })
				|| c.unexits_is_switch_branch_exit(mut x, branch, unexits_exit_never, check_try)
		}
		.if_statement, .conditional_expression {
			if t.typ(branch) == .if_statement
				&& c.unexits_is_process_exit_expression(mut x, unexits_test(t, branch)) {
				return true
			}
			alternate := t.node(branch, .alternate) or { return false }
			return c.unexits_is_process_exit_branch(mut x, t.node(branch, .consequent) or { -1 }, check_try, options)
				&& c.unexits_is_process_exit_branch(mut x, alternate, check_try, options)
		}
		else {
			return false
		}
	}
}

// unexits_control_flow_target ports getControlFlowTarget: the statement a `break` or `continue`
// goes to, -1 for none.
fn unexits_control_flow_target(t &estree.EsTree, node int) int {
	mut current := t.nodes[node].parent
	if label := t.node(node, .label) {
		name := t.string_of(label, .name) or { '' }
		for current >= 0 && !unb_is_function(t, current) {
			if t.typ(current) == .labeled_statement && unexits_label_name(t, current) == name {
				return current
			}
			current = t.nodes[current].parent
		}
		return -1
	}
	is_break := t.typ(node) == .break_statement
	for current >= 0 && !unb_is_function(t, current) {
		if unc_is_loop(t, current) || (is_break && t.typ(current) == .switch_statement) {
			return current
		}
		current = t.nodes[current].parent
	}
	return -1
}

fn unexits_is_continue_to_loop(t &estree.EsTree, node int, loop int) bool {
	if t.typ(node) == .continue_statement {
		return unexits_is_target(t, unexits_control_flow_target(t, node), loop)
	}
	if t.typ(node) != .block_statement {
		return false
	}
	body := unexits_body(t, node)
	return body.len == 1 && unexits_is_continue_to_loop(t, body[0], loop)
}

// unexits_is_break_from_loop ports isBreakFromLoop and isBreakFromSwitch.
fn unexits_is_break_from_loop(t &estree.EsTree, node int, loop int) bool {
	return t.typ(node) == .break_statement
		&& unexits_is_target(t, unexits_control_flow_target(t, node), loop)
}

// unexits_is_target ports isControlFlowTargetCurrentLoop: the target is the loop or its label.
fn unexits_is_target(t &estree.EsTree, target int, loop int) bool {
	return target >= 0 && (target == loop
		|| (t.typ(target) == .labeled_statement && t.node(target, .body) or { -1 } == loop))
}

fn unexits_is_target_in_outer_scope(t &estree.EsTree, target int, loop int) bool {
	if target < 0 {
		return false
	}
	mut current := t.nodes[loop].parent
	for current >= 0 {
		if current == target {
			return true
		}
		if unb_is_function(t, current) {
			break
		}
		current = t.nodes[current].parent
	}
	return false
}

fn (mut c Checker) unexits_is_conditional_continue_to_loop(mut x UnexitsContext, node int, loop int) bool {
	return x.t.typ(node) == .if_statement
		&& c.unexits_is_definitely_not_throwing_reference(mut x, unexits_test(x.t, node))
		&& unexits_is_continue_to_loop(x.t, x.t.node(node, .consequent) or { return false }, loop)
}

fn unexits_has_control_flow_exit_before_loop_test(t &estree.EsTree, node int, loop int) bool {
	if unb_is_function(t, node) {
		return false
	}
	if t.typ(node) in [.break_statement, .continue_statement] {
		target := unexits_control_flow_target(t, node)
		targets_current := unexits_is_target(t, target, loop)
		if (t.typ(node) == .break_statement && targets_current)
			|| (!targets_current && unexits_is_target_in_outer_scope(t, target, loop)) {
			return true
		}
	}
	return t.children(node).any(unexits_has_control_flow_exit_before_loop_test(t, it, loop))
}

fn unexits_has_control_flow_exit_from_loop(t &estree.EsTree, node int, loop int) bool {
	if unb_is_function(t, node) {
		return false
	}
	if t.typ(node) in [.break_statement, .continue_statement] {
		target := unexits_control_flow_target(t, node)
		if unexits_is_target(t, target, loop) || unexits_is_target_in_outer_scope(t, target, loop) {
			return true
		}
	}
	return t.children(node).any(unexits_has_control_flow_exit_from_loop(t, it, loop))
}

fn unexits_is_control_flow_exit_from_switch(t &estree.EsTree, node int, switch int) bool {
	if t.typ(node) !in [.break_statement, .continue_statement] {
		return false
	}
	target := unexits_control_flow_target(t, node)
	return target >= 0 && !unexits_is_target(t, target, switch)
		&& unexits_is_target_in_outer_scope(t, target, switch)
}

fn (mut c Checker) unexits_has_switch_exit_in_statements(mut x UnexitsContext, statements []int, switch int, check_outer bool) bool {
	for statement in statements {
		if c.unexits_has_switch_control_flow_exit(mut x, statement, switch, check_outer) {
			return true
		}
		if unc_is_return_or_throw(x.t, statement)
			|| c.unexits_is_branch_exit(mut x, statement, unexits_exit_return_or_throw)
			|| c.unexits_is_process_exit_branch(mut x, statement, true, UnexitsOptions{}) {
			return false
		}
	}
	return false
}

fn (mut c Checker) unexits_has_switch_control_flow_exit(mut x UnexitsContext, node int, switch int, check_outer bool) bool {
	t := x.t
	if unb_is_function(t, node) {
		return false
	}
	if unexits_is_break_from_loop(t, node, switch)
		|| (check_outer && unexits_is_control_flow_exit_from_switch(t, node, switch)) {
		return true
	}
	if t.typ(node) == .block_statement {
		return c.unexits_has_switch_exit_in_statements(mut x, unexits_body(t, node), switch, check_outer)
	}
	if unc_is_loop(t, node) || t.typ(node) == .switch_statement {
		return false
	}
	if t.typ(node) == .if_statement {
		test := unexits_test(t, node)
		if c.unexits_is_process_exit_expression_at_start(mut x, test) {
			return false
		}
		if value := c.unexits_known_test(mut x, test) {
			selected := unexits_selected(t, node, value)
			return selected >= 0
				&& c.unexits_has_switch_control_flow_exit(mut x, selected, switch, check_outer)
		}
	}
	for child in t.children(node) {
		if c.unexits_has_switch_control_flow_exit(mut x, child, switch, check_outer) {
			return true
		}
	}
	return false
}

fn (mut c Checker) unexits_is_switch_branch_exit(mut x UnexitsContext, branch int, by &UnexitsExit, check_try bool) bool {
	t := x.t
	cases := t.list(branch, .cases) or { []int{} }
	case_exit := if by.kind == .never {
		by
	} else {
		&UnexitsExit{
			kind:  .switch_case
			node:  branch
			inner: by
		}
	}
	mut case_exits := []bool{len: cases.len}
	mut fall_through_exits := false
	for index := cases.len - 1; index >= 0; index-- {
		consequent := t.list(cases[index], .consequent) or { []int{} }
		if c.unexits_has_switch_exit_in_statements(mut x, consequent, branch, by.kind == .never) {
			fall_through_exits = false
		} else {
			for statement in consequent {
				if c.unexits_is_branch_exit(mut x, statement, case_exit)
					|| c.unexits_is_process_exit_branch(mut x, statement, check_try, UnexitsOptions{}) {
					fall_through_exits = true
					break
				}
			}
		}
		case_exits[index] = fall_through_exits
	}
	first_exit := c.unexits_first_exit_case(mut x, cases)
	if first_exit != -1 {
		return case_exits[..first_exit].all(it)
	}
	return cases.any(t.node(it, .test) == none) && case_exits.all(it)
}

// unexits_is_branch_exit ports isBranchExit: control never falls through from the branch, for the
// predicate `by` (branchAlwaysExits) or a `process.exit()`.
fn (mut c Checker) unexits_is_branch_exit(mut x UnexitsContext, branch int, by &UnexitsExit) bool {
	if branch < 0 {
		return false
	}
	known := match by.kind {
		.return_or_throw { x.return_or_throw_memo[branch] }
		.throws { x.throw_memo[branch] }
		else { u8(0) }
	}
	if known != 0 {
		return known == unexits_yes
	}
	exits := c.unexits_branch_exit(mut x, branch, by)
	answer := if exits { unexits_yes } else { unexits_no }
	if by.kind == .return_or_throw {
		x.return_or_throw_memo[branch] = answer
	} else if by.kind == .throws {
		x.throw_memo[branch] = answer
	}
	return exits
}

fn (mut c Checker) unexits_branch_exit(mut x UnexitsContext, branch int, by &UnexitsExit) bool {
	t := x.t
	if c.unexits_exits(mut x, by, branch)
		|| c.unexits_is_process_exit_branch(mut x, branch, false, UnexitsOptions{}) {
		return true
	}
	match t.typ(branch) {
		.block_statement {
			body := unexits_body(t, branch)
			return body.len > 0 && c.unexits_is_branch_exit(mut x, body.last(), by)
		}
		.catch_clause {
			return c.unexits_is_branch_exit(mut x, t.node(branch, .body) or { -1 }, by)
		}
		.try_statement {
			if c.unexits_is_branch_exit(mut x, t.node(branch, .finalizer) or { -1 }, by) {
				return true
			}
			handler := t.node(branch, .handler) or { return false }
			return c.unexits_is_branch_exit(mut x, t.node(branch, .block) or { -1 }, by)
				&& c.unexits_is_branch_exit(mut x, handler, by)
		}
		.switch_statement {
			return c.unexits_is_switch_branch_exit(mut x, branch, by, false)
		}
		.if_statement, .conditional_expression {
			test := unexits_test(t, branch)
			mut visited := map[int]bool{}
			if !un_has_side_effect(t, test, consider_getters: true)
				|| c.unb_is_safe_static_pass_through_call(x.root, t, test, mut visited) {
				if value := c.unexits_known_test(mut x, test) {
					return c.unexits_is_branch_exit(mut x, unexits_selected(t, branch, value), by)
				}
			}
			alternate := t.node(branch, .alternate) or { return false }
			return c.unexits_is_branch_exit(mut x, t.node(branch, .consequent) or { -1 }, by)
				&& c.unexits_is_branch_exit(mut x, alternate, by)
		}
		else {
			return false
		}
	}
}

// ---------------------------------------------------------------------------------------------
// track-branch-exits.js

fn unexits_is_in_try_block_with_finally(t &estree.EsTree, node int) bool {
	mut child := node
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if unb_is_function(t, parent) {
			return false
		}
		if t.typ(parent) == .try_statement && t.node(parent, .finalizer) != none
			&& t.node(parent, .block) or { -1 } == child {
			body := unexits_body(t, child)
			return body.len == 1 && t.typ(body[0]) == .expression_statement
				&& t.node(body[0], .expression) or { -1 } == node
		}
		child = parent
		parent = t.nodes[parent].parent
	}
	return false
}

// unexits_branch_always_exits is the predicate trackBranchExits returns: control never falls
// through from the branch of an `if` statement to the code after it. The rules ask it once the `if`
// has been left, when the listeners know its answer; here all the events are run at the first
// question.
fn (mut c Checker) unexits_branch_always_exits(mut x UnexitsContext, branch int) bool {
	if branch < 0 || !un_is_type(x.t, x.t.nodes[branch].parent, .if_statement) {
		return false
	}
	if !x.tracked_built {
		x.tracked_built = true
		c.unexits_track_branch_exits(mut x)
	}
	known := x.tracked[branch] or { return false }
	if known != unexits_ask {
		return known == unexits_always
	}
	// `isExitBranch` may ask about this same branch: not exiting meanwhile.
	x.tracked[branch] = unexits_never
	if x.asks_branch_exit && c.unexits_is_branch_exit(mut x, branch, unexits_exit_tracked) {
		x.tracked[branch] = unexits_always
		return true
	}
	return false
}

fn (mut c Checker) unexits_track_branch_exits(mut x UnexitsContext) {
	t := x.t
	an := c.code_path_analysis(x.root, x.abs_path) or { return }
	mut tracker := codepath.Tracker{}
	mut terminated := map[int]bool{}
	mut reachable_ifs := map[int]bool{}
	mut terminal_segments := map[int][]int{}
	for ev in an.events {
		tracker.apply(ev)
		match ev.kind {
			.segment_start, .unreachable_segment_start {
				// The ends of the loops are not known yet.
				previous := an.segments[ev.segment].prev_segments.filter(!an.is_looped_prev_segment(ev.segment, it))
				if previous.len > 0 && previous.all(!an.segments[it].reachable || it in terminated) {
					terminated[ev.segment] = true
				}
			}
			.enter_node {
				if t.typ(ev.node) == .if_statement
					&& tracker.current().any(an.segments[it].reachable && it !in terminated) {
					reachable_ifs[ev.node] = true
				}
			}
			.leave_node {
				node := ev.node
				if node in x.exit_calls && !unexits_is_in_try_block_with_finally(t, node)
					&& c.unexits_is_process_exit_call_always_evaluated(mut x, node) {
					for segment in tracker.current() {
						if an.segments[segment].reachable {
							terminated[segment] = true
						}
					}
				}
				parent := t.nodes[node].parent
				if un_is_type(t, parent, .if_statement) && unexits_test(t, parent) != node {
					terminal_segments[node] = tracker.current().clone()
				}
				if t.typ(node) == .if_statement {
					after := tracker.current()
					for key in [estree.Key.consequent, .alternate] {
						branch := t.node(node, key) or { continue }
						if node !in reachable_ifs {
							x.tracked[branch] = unexits_never
							continue
						}
						terminal := terminal_segments[branch] or {
							x.tracked[branch] = unexits_ask
							continue
						}
						mut exits := true
						for segment in after {
							if an.segments[segment].prev_segments.any(it in terminal) {
								exits = false
								break
							}
						}
						x.tracked[branch] = if exits { unexits_always } else { unexits_ask }
					}
				}
			}
			else {}
		}
	}
}

// ---------------------------------------------------------------------------------------------
// block-scope.js

// unexits_is_block_scoped_declaration ports isBlockScopedDeclaration.
fn unexits_is_block_scoped_declaration(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.variable_declaration {
			(t.string_of(node, .kind) or { '' }) != 'var'
		}
		.class_declaration, .function_declaration, .ts_declare_function, .ts_enum_declaration,
		.ts_import_equals_declaration, .ts_interface_declaration, .ts_module_declaration,
		.ts_type_alias_declaration {
			true
		}
		else {
			false
		}
	}
}

// unexits_has_direct_block_scoped_declaration ports hasDirectBlockScopedDeclaration.
fn unexits_has_direct_block_scoped_declaration(t &estree.EsTree, node int) bool {
	return unexits_is_block_scoped_declaration(t, node) || (t.typ(node) == .block_statement
		&& unexits_body(t, node).any(unexits_is_block_scoped_declaration(t, it)))
}

// ---------------------------------------------------------------------------------------------
// shared/early-exit.js and shared/short-body-conditional.js, for prefer-continue and
// prefer-early-return

// UnexitsEarlyExitOptions are the options of the two rules.
struct UnexitsEarlyExitOptions {
	maximum_statements f64
	check_short_bodies bool
}

fn unexits_early_exit_options(rule string, options []json2.Any) !UnexitsEarlyExitOptions {
	o := option_object(rule, options, ['maximumStatements', 'checkShortBodies'])!
	return UnexitsEarlyExitOptions{
		maximum_statements: if value := o.values['maximumStatements'] {
			json_number(value)
		} else {
			1
		}
		check_short_bodies: o.bool_value('checkShortBodies')!
	}
}

// unexits_consequent_statement_count ports getConsequentStatementCount.
fn unexits_consequent_statement_count(t &estree.EsTree, statement int) int {
	consequent := t.node(statement, .consequent) or { return 0 }
	return match t.typ(consequent) {
		.empty_statement { 0 }
		.block_statement { unexits_body(t, consequent).filter(t.typ(it) != .empty_statement).len }
		else { 1 }
	}
}

// unexits_long_wrapper is the `if` statement without `else` at the end of the block when it has more
// statements than the option allows, -1 for none.
fn unexits_long_wrapper(t &estree.EsTree, block int, options UnexitsEarlyExitOptions) int {
	body := unexits_body(t, block)
	if body.len == 0 {
		return -1
	}
	statement := body.last()
	return if t.typ(statement) == .if_statement && t.node(statement, .alternate) == none
		&& unexits_consequent_statement_count(t, statement) > options.maximum_statements {
		statement
	} else {
		-1
	}
}

fn unexits_is_lexical_declaration(t &estree.EsTree, node int) bool {
	return t.typ(node) == .variable_declaration
		&& t.string_of(node, .kind) or { '' } in ['const', 'let']
}

fn unexits_is_unsupported_block_scoped_declaration(t &estree.EsTree, node int) bool {
	return unexits_is_block_scoped_declaration(t, node) && !unexits_is_lexical_declaration(t, node)
}

// unexits_condition_range ports getConditionRange: what is between the parentheses of the `if`.
fn unexits_condition_range(t &estree.EsTree, tokens &SourceTokens, statement int) UnRange {
	keyword := tokens.after(t.nodes[statement].start, false) or { return UnRange{} }
	opening := tokens.after(keyword.end, false) or { return UnRange{} }
	consequent := t.node(statement, .consequent) or { return UnRange{} }
	closing := tokens.before(t.nodes[consequent].start, false) or { return UnRange{} }
	return UnRange{opening.end, closing.start}
}

fn (c &Checker) unexits_negated_condition_text(x &UnexitsContext, node int) string {
	t := x.t
	if t.typ(node) == .unary_expression && (t.string_of(node, .operator) or { '' }) == '!' {
		operator_end := t.nodes[node].start + 1
		argument := t.node(node, .argument) or { return '' }
		if un_has_comment_in_range(x.tokens, operator_end, t.nodes[argument].start) {
			return js_trim(c.src[operator_end..t.nodes[node].end])
		}
		return c.un_parenthesized_text(t, x.tokens, argument)
	}
	return c.unb_negated_expression_text(t, x.tokens, node)
}

fn (c &Checker) unexits_negated_if_condition_text(x &UnexitsContext, statement int) string {
	range := unexits_condition_range(x.t, x.tokens, statement)
	test := unexits_test(x.t, statement)
	if un_would_remove_comments(x.tokens, range.start, range.end, [un_range(x.t, test)]) {
		return '!(' + unb_trim_start(c.src[range.start..range.end]) + ')'
	}
	return c.unexits_negated_condition_text(x, test)
}

// unexits_early_exit_replacement_text ports getEarlyExitReplacementText.
fn (c &Checker) unexits_early_exit_replacement_text(x &UnexitsContext, statement int, exit_keyword string, condition string) string {
	indent := c.un_line_indent(x.t.nodes[statement].start)
	consequent := c.unc_unwrapped_branch_text(x.t, x.tokens, x.t.node(statement, .consequent) or {
		return ''
	})
	linebreak := c.unb_linebreak()
	unit := c.un_indent_unit(x.t, x.tokens)
	return 'if (${condition}) {${linebreak}${indent}${unit}${exit_keyword};${linebreak}${indent}}${linebreak}${linebreak}${consequent}'
}

// unexits_early_exit_fix is the automatic rewrite of an `if` statement to an early exit.
fn (c &Checker) unexits_early_exit_fix(x &UnexitsContext, statement int, exit_keyword string) Fix {
	return fix_replace_range(x.t.nodes[statement].start, x.t.nodes[statement].end, c.unexits_early_exit_replacement_text(x,
		statement, exit_keyword, c.unexits_negated_if_condition_text(x, statement)))
}

// unexits_opposite_comparison_fix ports getEarlyExitOppositeComparisonFix.
fn (c &Checker) unexits_opposite_comparison_fix(x &UnexitsContext, statement int, exit_keyword string) ?Fix {
	t := x.t
	comparison := un_unwrap_ts_expression(t, unexits_test(t, statement))
	if !un_is_type(t, comparison, .binary_expression) {
		return none
	}
	operator := t.string_of(comparison, .operator) or { return none }
	opposite := match operator {
		'<' { '>=' }
		'<=' { '>' }
		'>' { '<=' }
		'>=' { '<' }
		else { return none }
	}
	range := unexits_condition_range(t, x.tokens, statement)
	left := t.node(comparison, .left) or { return none }
	token := c.unexits_operator_token(x.tokens, t.nodes[left].end, operator)?
	condition := unb_trim_start(c.src[range.start..token.start]) + opposite +
		c.src[token.end..range.end]
	return fix_replace_range(t.nodes[statement].start, t.nodes[statement].end, c.unexits_early_exit_replacement_text(x,
		statement, exit_keyword, condition))
}

// unexits_operator_token ports getPunctuatorBinaryExpressionOperatorToken: the first token of the
// operator after the left side.
fn (c &Checker) unexits_operator_token(tokens &SourceTokens, from int, operator string) ?SourceToken {
	mut offset := from
	for {
		token := tokens.after(offset, false)?
		if token.kind == .punctuator && c.token_text(token) == operator {
			return token
		}
		offset = token.end
	}
	return none
}

fn (mut c Checker) unexits_can_move_lexical_declarations(mut x UnexitsContext, statement int) bool {
	t := x.t
	consequent := t.node(statement, .consequent) or { return false }
	if t.typ(consequent) != .block_statement {
		return true
	}
	tree := c.scope_tree(x.root)
	mut declared := map[string]bool{}
	for declaration in unexits_body(t, consequent) {
		if unexits_is_lexical_declaration(t, declaration) {
			for v in c.es_declared_variables(x.root, t.ts_node(declaration) or { continue }) {
				declared[tree.variables[v].name] = true
			}
		}
	}
	if declared.len == 0 {
		return true
	}
	parent := t.nodes[statement].parent
	if unexits_body(t, parent).len > 1 {
		return false
	}
	test := unexits_test(t, statement)
	if unc_has_direct_eval(t, test) {
		return false
	}
	// A function body shares its scope with the parameters.
	owner := t.nodes[parent].parent
	if owner >= 0 && unb_is_function(t, owner) {
		if ts := t.ts_node(owner) {
			scope := tree.function_scope_of(ts)
			if scope >= 0 && tree.scopes[scope].variables.any(tree.variables[it].name in declared) {
				return false
			}
		}
	}
	start, end := t.nodes[test].start, t.nodes[test].end
	for r in c.unc_references_inside(x.root, t, test) {
		reference := tree.references[r]
		if reference.name !in declared {
			continue
		}
		if reference.resolved < 0
			|| !tree.variables[reference.resolved].identifiers.any(node_start(it) >= start
				&& node_end(it) <= end) {
			return false
		}
	}
	return true
}

fn (c &Checker) unexits_has_line_comment_before_same_line_token(x &UnexitsContext, statement int) bool {
	t := x.t
	consequent := t.node(statement, .consequent) or { return false }
	if t.typ(consequent) != .block_statement {
		return false
	}
	end := t.nodes[consequent].end
	before := x.tokens.before(end - 1, true) or { return false }
	if before.kind != .line_comment {
		return false
	}
	after := x.tokens.after(end, true) or { return false }
	line, _ := t.line_column(end)
	after_line, _ := t.line_column(after.start)
	return line == after_line
}

// unexits_can_rewrite_to_early_exit ports canRewriteToEarlyExit.
fn (mut c Checker) unexits_can_rewrite_to_early_exit(mut x UnexitsContext, statement int) bool {
	t := x.t
	consequent := t.node(statement, .consequent) or { return false }
	is_block := t.typ(consequent) == .block_statement
	if unexits_is_unsupported_block_scoped_declaration(t, consequent)
		|| (is_block
			&& unexits_body(t, consequent).any(unexits_is_unsupported_block_scoped_declaration(t, it))) {
		return false
	}
	return c.unexits_can_move_lexical_declarations(mut x, statement)
		&& !un_has_multiline_token(t, x.tokens, consequent)
		&& !un_would_remove_comments(x.tokens, t.nodes[statement].start, t.nodes[statement].end, [
			unexits_condition_range(t, x.tokens, statement),
			un_range(t, consequent),
		]) && (is_block || !c.un_text(t, consequent).contains('\n'))
		&& !c.unexits_has_line_comment_before_same_line_token(x, statement)
}

fn unexits_statements(t &estree.EsTree, node int) []int {
	return if t.typ(node) == .block_statement { unexits_body(t, node) } else { [node] }
}

fn unexits_is_labeled_function_declaration(t &estree.EsTree, node int) bool {
	if t.typ(node) != .labeled_statement {
		return false
	}
	body := t.node(node, .body) or { return false }
	return t.typ(body) == .function_declaration || unexits_is_labeled_function_declaration(t, body)
}

fn unexits_is_exit_guard(t &estree.EsTree, node int, exit_type estree.NodeType) bool {
	if !un_is_type(t, node, .if_statement)
		|| un_is_type(t, t.node(node, .alternate) or { -1 }, .if_statement) {
		return false
	}
	exits := unexits_statements(t, t.node(node, .consequent) or { return false })
	return exits.len == 1 && t.typ(exits[0]) == exit_type && t.node(exits[0], .argument) == none
		&& t.node(exits[0], .label) == none
}

// unexits_short_body_problem ports getShortBodyProblem for the rule's messageId.
fn (c &Checker) unexits_short_body_problem(x &UnexitsContext, block int, options UnexitsEarlyExitOptions, exit_type estree.NodeType, message_id string) ?Finding {
	t := x.t
	if !options.check_short_bodies || options.maximum_statements == 0 {
		return none
	}
	body := unexits_body(t, block)
	mut guard_index := -1
	for i := body.len - 1; i >= 0; i-- {
		if unexits_is_exit_guard(t, body[i], exit_type) {
			guard_index = i
			break
		}
	}
	if guard_index < 0 {
		return none
	}
	guard := body[guard_index]
	previous := body[..guard_index].filter(t.typ(it) != .empty_statement)
	alternate := t.node(guard, .alternate) or { -1 }
	if (alternate >= 0 && guard_index != body.len - 1)
		|| (previous.len > 0 && unexits_is_exit_guard(t, previous.last(), exit_type)) {
		return none
	}
	statements := if alternate >= 0 {
		unexits_statements(t, alternate)
	} else {
		body[guard_index + 1..].clone()
	}
	count := statements.filter(t.typ(it) != .empty_statement).len
	if count == 0 || count > options.maximum_statements {
		return none
	}
	fixes := c.unexits_short_body_fixes(x, guard, alternate, statements)
	has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
	return Finding{
		stmt:       c.es_tree_position(t, guard)
		message_id: message_id
		has_fix:    has_fix
		fix:        fix
	}
}

fn (c &Checker) unexits_short_body_fixes(x &UnexitsContext, guard int, alternate int, statements []int) []Fix {
	t := x.t
	last := if alternate >= 0 { guard } else { statements.last() }
	start, end := t.nodes[guard].start, t.nodes[last].end
	if un_has_comment_in_range(x.tokens, start, end) || x.tokens.comments_after(end).len > 0 {
		return []
	}
	test := unexits_test(t, guard)
	condition := if t.typ(test) == .unary_expression && (t.string_of(test, .operator) or { '' }) == '!' {
		c.un_parenthesized_text(t, x.tokens, t.node(test, .argument) or { return [] })
	} else {
		text := c.un_text(t, test)
		if unb_should_add_parens_to_unary_argument(t, test) { '!(${text})' } else { '!${text}' }
	}
	mut text := ''
	if un_is_type(t, alternate, .block_statement) {
		text = 'if (${condition}) ' + c.un_text(t, alternate)
	} else {
		if statements.any(unexits_is_block_scoped_declaration(t, it)
			|| unexits_is_labeled_function_declaration(t, it)
			|| un_has_multiline_token(t, x.tokens, it)) {
			return []
		}
		indent := c.un_line_indent(start)
		body_indent := indent + c.un_indent_unit(t, x.tokens)
		body_start := t.nodes[statements[0]].start
		body := un_reindent_text(c.src[body_start..t.nodes[statements.last()].end], c.un_line_indent(body_start),
			body_indent)
		linebreak := c.unb_linebreak()
		text = 'if (${condition}) {${linebreak}${body_indent}${body}${linebreak}${indent}}'
	}
	// The enclosing scope is reserved so that related rules cannot remove the exit first.
	owner := t.nodes[t.nodes[guard].parent].parent
	return [fix_insert_at(t.nodes[owner].start, ''), fix_replace_range(start, end, text)]
}
