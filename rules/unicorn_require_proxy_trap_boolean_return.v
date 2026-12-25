module rules

import codepath
import estree
import time

// Port of the `unicorn/require-proxy-trap-boolean-return` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fix.

const urptb_messages = {
	'require-proxy-trap-boolean-return': 'Proxy trap `{{name}}` should return a boolean.'
}

const urptb_traps = ['defineProperty', 'deleteProperty', 'has', 'isExtensible', 'preventExtensions',
	'set', 'setPrototypeOf']

// UrptbTrap is a function of the handler of a proxy that must return a boolean.
struct UrptbTrap {
	function int
	name     string
mut:
	always_exits bool // functionBodyAlwaysExits of the function
}

// UrptbProblem is the node of a problem and the text that replaces it, none without a fix.
struct UrptbProblem {
	node        int
	replacement ?string
}

fn (mut c Checker) lint_unicorn_require_proxy_trap_boolean_return(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut traps := []UrptbTrap{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.call_expression, .new_expression] {
			continue
		}
		stats.checked++
		if !urptb_is_proxy_call(t, node) {
			continue
		}
		handler := (t.list(node, .arguments) or { continue })[1]
		if t.typ(handler) != .object_expression {
			continue
		}
		for property in t.list(handler, .properties) or { []int{} } {
			traps << c.urptb_trap(t, property) or { continue }
		}
	}
	if traps.len > 0 {
		c.urptb_track_exits(root, t, abs_path, mut traps)
	}
	for trap in traps {
		problem := c.urptb_trap_problem(root, t, trap) or { continue }
		mut fix := Fix{}
		mut has_fix := false
		if text := problem.replacement {
			has_fix = true
			fix = fix_replace_range(t.nodes[problem.node].start, t.nodes[problem.node].end, text)
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, problem.node)
			message_id: 'require-proxy-trap-boolean-return'
			data:       {
				'name': trap.name
			}
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// urptb_is_proxy_call ports isProxyCall: `new Proxy(target, handler)` or
// `Proxy.revocable(target, handler)`.
fn urptb_is_proxy_call(t &estree.EsTree, node int) bool {
	return un_is_new(t, node, names: ['Proxy'], arguments_length: 2)
		|| un_is_method_call(t, node,
			objects:          ['Proxy']
			methods:          ['revocable']
			arguments_length: 2
			optional_call:    false
			optional_member:  false
			computed:         false
		)
}

// urptb_trap ports getTrapFunction.
fn (mut c Checker) urptb_trap(t &estree.EsTree, property int) ?UrptbTrap {
	if t.typ(property) != .property || (t.string_of(property, .kind) or { '' }) != 'init' {
		return none
	}
	function := t.node(property, .value)?
	if !unb_is_function(t, function) {
		return none
	}
	name := c.un_property_name_in(t, property)?
	if name !in urptb_traps {
		return none
	}
	return UrptbTrap{
		function: function
		name:     name
	}
}

// urptb_track_exits tells, for each trap with a block, whether control never reaches the end of it.
fn (mut c Checker) urptb_track_exits(root C.vt_node, t &estree.EsTree, abs_path string, mut traps []UrptbTrap) {
	mut trap_of := map[int]int{} // by the body of its function
	for i, trap in traps {
		body := t.node(trap.function, .body) or { continue }
		if t.typ(body) == .block_statement {
			trap_of[body] = i
		}
	}
	if trap_of.len == 0 {
		return
	}
	an := c.code_path_analysis(root, abs_path) or { return }
	mut x := c.unexits_context(root, t, c.un_tokens(t), abs_path)
	mut tracker := codepath.Tracker{}
	for ev in an.events {
		tracker.apply(ev)
		if ev.kind != .leave_node {
			continue
		}
		trap := trap_of[ev.node] or { continue }
		traps[trap].always_exits = !an.is_any_reachable(tracker.current())
			|| c.unexits_is_branch_exit(mut x, ev.node, unexits_exit_return_or_throw)
			|| c.unexits_is_process_exit_branch(mut x, ev.node, true, UnexitsOptions{})
	}
}

// urptb_static_boolean ports getStaticBooleanValue: the truthiness of a static value that is not a
// boolean.
fn (mut c Checker) urptb_static_boolean(root C.vt_node, t &estree.EsTree, from int) ?bool {
	node := un_unwrap_ts_expression(t, from)
	mut value := StaticValue{}
	if safe := c.unb_static_value_if_no_side_effects(root, t, node) {
		value = safe
	} else {
		mut members := map[int]bool{}
		mut initializers := map[int]bool{}
		if c.unb_has_potentially_mutable_member_access(root, t, node, mut members)
			|| c.unb_has_side_effectful_const_initializer(root, t, node, mut initializers) {
			return none
		}
		value = c.un_static_value(t, node)
		if !value.found {
			return none
		}
	}
	if value.value.kind == .boolean_ {
		return none
	}
	return stv_to_boolean(value.value)
}

// urptb_is_known_non_boolean ports isKnownNonBooleanExpression.
fn urptb_is_known_non_boolean(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.array_expression, .arrow_function_expression, .class_expression, .function_expression,
		.new_expression, .object_expression, .template_literal, .update_expression {
			true
		}
		.unary_expression {
			t.string_of(node, .operator) or { '' } !in ['!', 'delete']
		}
		.binary_expression {
			unb_arithmetic_or_bitwise_operator(t, node) != ''
		}
		else {
			false
		}
	}
}

// urptb_without_fix ports withoutFix.
fn urptb_without_fix(problem ?UrptbProblem) ?UrptbProblem {
	found := problem?
	return UrptbProblem{
		node: found.node
	}
}

// urptb_problem ports getProblem: the part of a returned expression that is not a boolean.
fn (mut c Checker) urptb_problem(root C.vt_node, t &estree.EsTree, node int) ?UrptbProblem {
	match t.typ(node) {
		.assignment_expression {
			if (t.string_of(node, .operator) or { '' }) != '=' {
				return UrptbProblem{
					node: node
				}
			}
			return urptb_without_fix(c.urptb_problem(root, t, t.node(node, .right)?))
		}
		.conditional_expression {
			if problem := c.urptb_problem(root, t, t.node(node, .consequent)?) {
				return problem
			}
			return c.urptb_problem(root, t, t.node(node, .alternate)?)
		}
		.logical_expression {
			if problem := c.urptb_problem(root, t, t.node(node, .left)?) {
				return urptb_without_fix(problem)
			}
			return urptb_without_fix(c.urptb_problem(root, t, t.node(node, .right)?))
		}
		.sequence_expression {
			expressions := t.list(node, .expressions)?
			return urptb_without_fix(c.urptb_problem(root, t, expressions.last()))
		}
		else {}
	}
	value := c.urptb_static_boolean(root, t, node) or {
		if !urptb_is_known_non_boolean(t, node) {
			return none
		}
		return UrptbProblem{
			node: node
		}
	}
	if !c.urptb_is_replaceable(t, node) {
		return UrptbProblem{
			node: node
		}
	}
	return UrptbProblem{
		node:        node
		replacement: value.str()
	}
}

// urptb_is_replaceable: getBooleanReplacement gives a text for the node.
fn (mut c Checker) urptb_is_replaceable(t &estree.EsTree, node int) bool {
	if c.un_tokens(t).comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
		return false
	}
	return match t.typ(node) {
		.literal { t.prop(node, .regex) == none }
		.template_literal { (t.list(node, .expressions) or { []int{} }).len == 0 }
		.identifier { (t.string_of(node, .name) or { '' }) == 'undefined' }
		else { false }
	}
}

// urptb_trap_problem ports getTrapFunctionProblem.
fn (mut c Checker) urptb_trap_problem(root C.vt_node, t &estree.EsTree, trap UrptbTrap) ?UrptbProblem {
	whole := UrptbProblem{
		node: trap.function
	}
	if (t.flag(trap.function, .async) or { false }) || (t.flag(trap.function, .generator) or { false }) {
		return whole
	}
	body := t.node(trap.function, .body)?
	if t.typ(body) != .block_statement {
		return c.urptb_problem(root, t, body)
	}
	for statement in unc_function_body_returns(t, body) {
		argument := t.node(statement, .argument) or {
			return UrptbProblem{
				node: statement
			}
		}
		if problem := c.urptb_problem(root, t, argument) {
			return problem
		}
	}
	if trap.always_exits {
		return none
	}
	return whole
}
