module rules

import estree
import time

// Port of the `unicorn/no-error-property-assignment` rule of eslint-plugin-unicorn 81.0.2:
// `error.name = …` and `Object.assign(error, {name})` on what is known to be a built-in error. What is
// known of a variable is kept by block, as the original does.

const unepa_messages = {
	'no-error-property-assignment': 'Do not assign to `{{property}}` on a built-in error.'
}

const unepa_frame_types = [estree.NodeType.program, .block_statement, .static_block, .switch_case]

// UnepaFrame is a block being visited: `known` has the constructor of the error of each variable, ''
// when it is no longer a known one.
struct UnepaFrame {
	node                 int
	is_function_boundary bool
mut:
	known map[int]string
}

fn (mut c Checker) lint_unicorn_no_error_property_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut frames := []UnepaFrame{}
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		if step.leave {
			if typ in unepa_frame_types && typ != .program && !c.svelte_wrapper_es_statement(t, node) {
				frames.pop()
			}
			parent := t.nodes[node].parent
			if unclasses_type_in(t, parent, [.for_in_statement, .for_of_statement])
				&& unclasses_child(t, parent, .right) == node {
				left := unclasses_child(t, parent, .left)
				target := if t.typ(left) == .variable_declaration {
					unclasses_child(t, unclasses_list(t, left, .declarations)[0], .id)
				} else {
					left
				}
				c.unepa_clear_written(root, t, mut frames, target)
			}
			continue
		}
		match typ {
			.program, .block_statement, .static_block, .switch_case {
				if typ != .program && c.svelte_wrapper_es_statement(t, node) {
					continue
				}
				frames << UnepaFrame{
					node:                 node
					is_function_boundary: typ == .block_statement
						&& unb_is_function(t, t.nodes[node].parent)
				}
			}
			.variable_declarator {
				c.unepa_declare(root, t, mut frames, node)
			}
			.assignment_expression, .update_expression {
				stats.checked++
				if finding := c.unepa_direct_problem(root, t, frames, node) {
					findings << finding
				}
				if typ == .assignment_expression {
					c.unepa_assign(root, t, mut frames, node)
				} else {
					c.unepa_clear_written(root, t, mut frames, unclasses_child(t, node, .argument))
				}
			}
			.call_expression {
				findings << c.unepa_object_assign_problems(root, t, frames, node)
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unepa_is_frame ports isFrameNode for the parent of a node. The top-level statements of a .svelte
// file hang from a SvelteScriptElement for ESLint, which is no frame, and the blocks the lint code
// writes around the template's expressions do not exist for it.
fn (c &Checker) unepa_is_frame(t &estree.EsTree, node int) bool {
	return unclasses_type_in(t, node, unepa_frame_types)
		&& !(c.is_svelte() && (node == t.root || c.svelte_wrapper_es_statement(t, node)))
}

// unepa_is_transparent ports isTransparentFrame: a block that always runs with the one around it.
fn (c &Checker) unepa_is_transparent(t &estree.EsTree, frame UnepaFrame) bool {
	return t.typ(frame.node) == .block_statement
		&& c.unepa_is_frame(t, t.nodes[frame.node].parent)
		&& !frame.is_function_boundary
}

// unepa_can_propagate ports canPropagateToFrame.
fn (c &Checker) unepa_can_propagate(t &estree.EsTree, frames []UnepaFrame, target int) bool {
	return frames[target + 1..].all(c.unepa_is_transparent(t, it))
}

// unepa_set_local writes in the frame of getLocalUpdateFrame: the last one that is not transparent.
fn (c &Checker) unepa_set_local(t &estree.EsTree, mut frames []UnepaFrame, v int, constructor string) {
	for i := frames.len - 1; i >= 0; i-- {
		if !c.unepa_is_transparent(t, frames[i]) {
			frames[i].known[v] = constructor
			return
		}
	}
}

// unepa_update_existing ports updateExistingKnownErrorVariable.
fn (c &Checker) unepa_update_existing(t &estree.EsTree, mut frames []UnepaFrame, v int, constructor string) bool {
	mut crosses_function := false
	for i := frames.len - 1; i >= 0; i-- {
		if v in frames[i].known {
			if c.unepa_can_propagate(t, frames, i) {
				frames[i].known[v] = constructor
				return true
			}
			// A write of a nested function may run before the value is read.
			if !crosses_function || constructor == '' {
				frames[i].known[v] = ''
			}
			c.unepa_set_local(t, mut frames, v, constructor)
			return true
		}
		if frames[i].is_function_boundary {
			crosses_function = true
		}
	}
	return false
}

// unepa_variable_frame is the frame of getVariableFrameNode: the block that declares the variable, -1
// when it is not being visited.
fn (mut c Checker) unepa_variable_frame(root C.vt_node, t &estree.EsTree, frames []UnepaFrame, v int) int {
	tree := c.scope_tree(root)
	scope := tree.scopes[tree.variables[v].scope]
	if scope.kind in [.global, .esmodule] {
		return 0
	}
	block := c.es_index_of(t, scope.block) or { -1 }
	for i := frames.len - 1; i >= 0; i-- {
		frame := frames[i]
		if scope.kind == .function {
			if frame.is_function_boundary && t.nodes[frame.node].start == scope.body_start {
				return i
			}
		} else if frame.node == block {
			return i
		}
	}
	return -1
}

// unepa_declare is the listener of VariableDeclarator, with setKnownErrorVariableFromDeclaration.
fn (mut c Checker) unepa_declare(root C.vt_node, t &estree.EsTree, mut frames []UnepaFrame, node int) {
	id := unclasses_child(t, node, .id)
	init := unclasses_child(t, node, .init)
	if init < 0 || !un_is_type(t, id, .identifier) || !c.unepa_is_direct_child(t, node) {
		return
	}
	constructor := c.unepa_constructor(root, t, init)
	v := c.scope_tree(root).declared_variable(t.ts_node(id) or { return })
	if v < 0 || c.unepa_update_existing(t, mut frames, v, constructor) {
		return
	}
	last := frames.len - 1
	mut target := c.unepa_variable_frame(root, t, frames, v)
	if target < 0 {
		target = last
	}
	if target != last && !c.unepa_can_propagate(t, frames, target) {
		c.unepa_set_local(t, mut frames, v, constructor)
		return
	}
	frames[target].known[v] = constructor
}

// unepa_set_from_assignment ports setKnownErrorVariableFromAssignment.
fn (mut c Checker) unepa_set_from_assignment(root C.vt_node, t &estree.EsTree, mut frames []UnepaFrame, v int, constructor string) {
	if c.unepa_update_existing(t, mut frames, v, constructor) {
		return
	}
	frame := c.unepa_variable_frame(root, t, frames, v)
	if frame >= 0 && c.unepa_can_propagate(t, frames, frame) {
		frames[frame].known[v] = constructor
		return
	}
	c.unepa_set_local(t, mut frames, v, constructor)
}

// unepa_is_direct_child ports isDirectChildOfCurrentFrame.
fn (c &Checker) unepa_is_direct_child(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if c.unepa_is_frame(t, parent) {
		return true
	}
	if !un_is_type(t, parent, .variable_declaration) {
		return false
	}
	grandparent := t.nodes[parent].parent
	return c.unepa_is_frame(t, grandparent)
		|| (un_is_type(t, grandparent, .for_statement)
			&& unclasses_child(t, grandparent, .init) == parent)
}

// unepa_is_unconditional ports isUnconditionalAssignment.
fn (c &Checker) unepa_is_unconditional(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return (un_is_type(t, parent, .for_statement) && unclasses_child(t, parent, .init) == node)
		|| (un_is_type(t, parent, .expression_statement) && c.unepa_is_direct_child(t, parent))
}

// unepa_constructor ports getErrorConstructorName: the built-in error an expression makes, '' for none.
fn (mut c Checker) unepa_constructor(root C.vt_node, t &estree.EsTree, from int) string {
	node := un_unwrap_ts_expression(t, from)
	if !un_is_call_or_new(t, node, names: un_builtin_errors, optional: false) {
		return ''
	}
	callee := unclasses_child(t, node, .callee)
	ts := t.ts_node(callee) or { return '' }
	return if c.es_is_global_reference(root, ts) { unclasses_text(t, callee, .name) } else { '' }
}

// unepa_known_constructor ports getKnownErrorConstructorName.
fn (mut c Checker) unepa_known_constructor(root C.vt_node, t &estree.EsTree, frames []UnepaFrame, from int) string {
	node := un_unwrap_ts_expression(t, from)
	constructor := c.unepa_constructor(root, t, node)
	if constructor != '' {
		return constructor
	}
	v := c.unb_find_variable(root, t, node)
	if v < 0 {
		return ''
	}
	for i := frames.len - 1; i >= 0; i-- {
		if known := frames[i].known[v] {
			return known
		}
	}
	return ''
}

// unepa_problem is the report of a property, none when it can be written.
fn (c &Checker) unepa_problem(t &estree.EsTree, node int, constructor string, name string) ?Finding {
	if name !in ['name', 'stack', 'cause'] && !(name == 'errors' && constructor == 'AggregateError') {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'no-error-property-assignment'
		data:       {
			'property': name
		}
	}
}

// unepa_object_assign_problems ports getObjectAssignProblems.
fn (mut c Checker) unepa_object_assign_problems(root C.vt_node, t &estree.EsTree, frames []UnepaFrame, node int) []Finding {
	mut findings := []Finding{}
	if !un_is_method_call(t, node,
		objects:           ['Object']
		methods:           ['assign']
		minimum_arguments: 2
		optional_member:   false
		optional_call:     false
	) {
		return findings
	}
	object := unclasses_child(t, unclasses_child(t, node, .callee), .object)
	if !c.es_is_global_reference(root, t.ts_node(object) or { return findings }) {
		return findings
	}
	arguments := unclasses_list(t, node, .arguments)
	constructor := c.unepa_known_constructor(root, t, frames, arguments[0])
	if constructor == '' {
		return findings
	}
	for source in arguments[1..] {
		if t.typ(source) != .object_expression {
			continue
		}
		for property in unclasses_list(t, source, .properties) {
			if t.typ(property) != .property {
				continue
			}
			name := c.unclasses_static_property_name(t, property) or { continue }
			if finding := c.unepa_problem(t, unclasses_child(t, property, .key), constructor, name) {
				findings << finding
			}
		}
	}
	return findings
}

// unepa_direct_problem ports getDirectAssignmentProblem.
fn (mut c Checker) unepa_direct_problem(root C.vt_node, t &estree.EsTree, frames []UnepaFrame, node int) ?Finding {
	written := if t.typ(node) == .update_expression {
		unclasses_child(t, node, .argument)
	} else {
		unclasses_child(t, node, .left)
	}
	target := un_unwrap_ts_expression(t, written)
	if !un_is_member(t, target, optional: false) {
		return none
	}
	constructor := c.unepa_known_constructor(root, t, frames, unclasses_child(t, target, .object))
	if constructor == '' {
		return none
	}
	name := c.unclasses_static_property_name(t, target)?
	return c.unepa_problem(t, unclasses_child(t, target, .property), constructor, name)
}

// unepa_clear_written ports clearWrittenVariables: nothing is known of what a pattern writes.
fn (mut c Checker) unepa_clear_written(root C.vt_node, t &estree.EsTree, mut frames []UnepaFrame, target int) {
	for written in unc_assignment_targets(t, target) {
		if t.typ(written) != .identifier {
			continue
		}
		v := c.unb_find_variable(root, t, written)
		if v >= 0 {
			c.unepa_set_from_assignment(root, t, mut frames, v, '')
		}
	}
}

// unepa_assign ports updateKnownErrorVariable.
fn (mut c Checker) unepa_assign(root C.vt_node, t &estree.EsTree, mut frames []UnepaFrame, node int) {
	left := un_unwrap_ts_expression(t, unclasses_child(t, node, .left))
	if !un_is_type(t, left, .identifier) {
		c.unepa_clear_written(root, t, mut frames, left)
		return
	}
	v := c.unb_find_variable(root, t, left)
	if v < 0 {
		return
	}
	constructor := if unclasses_text(t, node, .operator) == '=' && c.unepa_is_unconditional(t, node) {
		c.unepa_constructor(root, t, unclasses_child(t, node, .right))
	} else {
		''
	}
	c.unepa_set_from_assignment(root, t, mut frames, v, constructor)
}
