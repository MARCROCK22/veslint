module rules

import estree
import time

// Port of the `unicorn/consistent-destructuring` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const uncdestr_messages = {
	'consistentDestructuring':        'Use destructured variables over properties.'
	'consistentDestructuringSuggest': 'Replace `{{expression}}` with destructured property `{{property}}`.'
}

// UncdestrDeclaration is a `const {…} = foo` or `const {…} = this`; root_variable is -1 for a name
// without a variable and this_boundary for one that is not `this`.
struct UncdestrDeclaration {
	scope         int
	object        int
	root_name     string // '' for `this`
	root_variable int
	this_boundary int
	pattern       int
}

// UncdestrWrite is a member of a name or of `this` that is written.
struct UncdestrWrite {
	property      string
	root_name     string
	root_variable int
	this_boundary int
	start         int
	scope         int
}

// UncdestrFile is what the listeners collect of a file before its end.
struct UncdestrFile {
	root   C.vt_node
	t      &estree.EsTree
	tokens &SourceTokens
mut:
	declarations map[string][]UncdestrDeclaration
	writes       []UncdestrWrite
}

// uncdestr_this_boundary ports getThisScopeBoundary: what gives its `this` to the node. A node of the
// template of a .svelte file has the Program above it.
fn uncdestr_this_boundary(t &estree.EsTree, node int) int {
	mut current := t.nodes[node].parent
	for current >= 0 {
		if t.typ(current) in [.function_declaration, .function_expression, .method_definition,
			.property_definition, .accessor_property, .static_block, .program] {
			return current
		}
		current = t.nodes[current].parent
	}
	return t.root
}

fn uncdestr_name(t &estree.EsTree, node int) string {
	return t.string_of(node, .name) or { '' }
}

// uncdestr_find_variable ports findVariable(scope, node).
fn (mut c Checker) uncdestr_find_variable(f &UncdestrFile, scope int, node int) int {
	return c.scope_tree(f.root).find_variable(scope, uncdestr_name(f.t, node), f.t.nodes[node].start)
}

// uncdestr_add_member_write ports addDirectMemberExpressionWrite.
fn (mut c Checker) uncdestr_add_member_write(mut f UncdestrFile, node int) {
	t := f.t
	object := un_unwrap_ts_expression(t, t.node(node, .object) or { return })
	property := t.node(node, .property) or { return }
	if (t.flag(node, .computed) or { false }) || t.typ(property) != .identifier
		|| t.typ(object) !in [.identifier, .this_expression] {
		return
	}
	scope := c.unb_scope_of(f.root, t, node)
	is_name := t.typ(object) == .identifier
	f.writes << UncdestrWrite{
		property:      uncdestr_name(t, property)
		root_name:     if is_name { uncdestr_name(t, object) } else { '' }
		root_variable: if is_name { c.uncdestr_find_variable(f, scope, object) } else { -1 }
		this_boundary: if is_name { -1 } else { uncdestr_this_boundary(t, object) }
		start:         t.nodes[node].start
		scope:         scope
	}
}

// uncdestr_add_writes ports addMemberExpressionWrites: the members a pattern writes.
fn (mut c Checker) uncdestr_add_writes(mut f UncdestrFile, node int) {
	if node < 0 {
		return
	}
	t := f.t
	match t.typ(node) {
		.member_expression {
			c.uncdestr_add_member_write(mut f, node)
		}
		.assignment_pattern {
			c.uncdestr_add_writes(mut f, t.node(node, .left) or { -1 })
		}
		.rest_element {
			c.uncdestr_add_writes(mut f, t.node(node, .argument) or { -1 })
		}
		.object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				key := if t.typ(property) == .property {
					estree.Key.value
				} else {
					estree.Key.argument
				}
				c.uncdestr_add_writes(mut f, t.node(property, key) or { -1 })
			}
		}
		.array_pattern {
			for element in t.list(node, .elements) or { []int{} } {
				c.uncdestr_add_writes(mut f, element)
			}
		}
		else {}
	}
}

// uncdestr_add_declaration is the listener of VariableDeclarator.
fn (mut c Checker) uncdestr_add_declaration(mut f UncdestrFile, node int) {
	t := f.t
	id := t.node(node, .id) or { return }
	init := t.node(node, .init) or { return }
	if t.typ(id) != .object_pattern || t.typ(init) !in [.identifier, .this_expression]
		|| !c.unevents_is_const_declaration(t, t.nodes[node].parent) {
		return
	}
	scope := c.unb_scope_of(f.root, t, node)
	is_name := t.typ(init) == .identifier
	f.declarations[c.un_text(t, init)] << UncdestrDeclaration{
		scope:         scope
		object:        init
		root_name:     if is_name { uncdestr_name(t, init) } else { '' }
		root_variable: if is_name { c.uncdestr_find_variable(f, scope, init) } else { -1 }
		this_boundary: if is_name { -1 } else { uncdestr_this_boundary(t, init) }
		pattern:       id
	}
}

// uncdestr_should_ignore ports shouldIgnoreMemberExpression: a computed member, one that is called,
// constructed or a tag (the value alone would lose its `this`), or one that is written.
fn uncdestr_should_ignore(t &estree.EsTree, node int) bool {
	if t.flag(node, .computed) or { false } {
		return true
	}
	expression := un_outermost_chain_and_ts_expression(t, node)
	parent := t.nodes[expression].parent
	return (un_is_type(t, parent, .new_expression)
		&& t.node(parent, .callee) or { -1 } == expression)
		|| unc_is_reference_context(t, expression) || unb_is_left_hand_side(t, node)
}

// uncdestr_available_member ports getAvailableDestructuredMember: the name the pattern gives to the
// member, if it is the same one where the member is read; -1 for none.
fn (mut c Checker) uncdestr_available_member(f &UncdestrFile, pattern int, member string, scope int) int {
	t := f.t
	for property in t.list(pattern, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.flag(property, .computed) or { false }) {
			continue
		}
		key := t.node(property, .key) or { continue }
		value := t.node(property, .value) or { continue }
		if t.typ(key) != .identifier || t.typ(value) != .identifier
			|| uncdestr_name(t, key) != member {
			continue
		}
		v := c.unb_find_variable(f.root, t, value)
		if v >= 0 && c.uncdestr_find_variable(f, scope, value) == v {
			return value
		}
	}
	return -1
}

// uncdestr_loop_ranges ports getLoopRangesRepeatingRead: the loops that read the member again and whose
// body does not declare the pattern.
fn uncdestr_loop_ranges(t &estree.EsTree, member int, object int) []UnbRange {
	mut out := []UnbRange{}
	mut node := t.nodes[member].parent
	for node >= 0 {
		if unc_is_loop(t, node) {
			body := t.node(node, .body) or { -1 }
			if body >= 0 && t.nodes[body].start > t.nodes[object].start {
				out << unb_node_range(t, node)
			}
		}
		node = t.nodes[node].parent
	}
	return out
}

fn uncdestr_is_in_ranges(start int, ranges []UnbRange) bool {
	return ranges.any(start >= it.start && start < it.end)
}

// uncdestr_is_root_reassigned ports isRootVariableReassigned.
fn (mut c Checker) uncdestr_is_root_reassigned(f &UncdestrFile, declaration UncdestrDeclaration, member int, scope int, loops []UnbRange) bool {
	if declaration.root_variable < 0 {
		return false
	}
	declaration_end := f.t.nodes[declaration.object].end
	member_start := f.t.nodes[member].start
	tree := c.scope_tree(f.root)
	for r in tree.variables[declaration.root_variable].references {
		reference := tree.references[r]
		if !reference.write {
			continue
		}
		identifier := c.es_index_of(f.t, reference.identifier) or { continue }
		start := f.t.nodes[identifier].start
		if start < declaration_end {
			continue
		}
		// A write in another function may run before this read.
		if tree.scopes[reference.from].variable_scope != tree.scopes[scope].variable_scope
			|| start <= member_start || uncdestr_is_in_ranges(start, loops) {
			return true
		}
	}
	return false
}

// uncdestr_is_member_reassigned ports isMemberExpressionReassigned; `read` is the member that is read,
// as if it were a write.
fn (mut c Checker) uncdestr_is_member_reassigned(f &UncdestrFile, declaration UncdestrDeclaration, read UncdestrWrite, loops []UnbRange) bool {
	declaration_end := f.t.nodes[declaration.object].end
	tree := c.scope_tree(f.root)
	for write in f.writes {
		if write.property != read.property || write.root_name != read.root_name
			|| write.root_variable != read.root_variable
			|| write.this_boundary != read.this_boundary {
			continue
		}
		if tree.scopes[write.scope].variable_scope != tree.scopes[read.scope].variable_scope
			|| uncdestr_is_in_ranges(write.start, loops)
			|| (write.start >= declaration_end && write.start <= read.start) {
			return true
		}
	}
	return false
}

// uncdestr_enclosing_call ports getEnclosingCall: the call, `new` or tagged template the node is the
// function of, also as the object of its members; -1 for none.
fn uncdestr_enclosing_call(t &estree.EsTree, node int) int {
	mut current := node
	for {
		parent := t.nodes[current].parent
		if parent < 0 {
			return -1
		}
		match t.typ(parent) {
			.call_expression, .new_expression {
				return if t.node(parent, .callee) or { -1 } == current { parent } else { -1 }
			}
			.tagged_template_expression {
				return if t.node(parent, .tag) or { -1 } == current { parent } else { -1 }
			}
			.member_expression {
				if t.node(parent, .object) or { -1 } != current {
					return -1
				}
				current = parent
			}
			else {
				return -1
			}
		}
	}
	return -1
}

// uncdestr_has_call_between ports hasCallBetween: a call between the declaration and the read, in the
// function of the declaration, could have changed the object.
fn (mut c Checker) uncdestr_has_call_between(f &UncdestrFile, object int, member int) bool {
	t := f.t
	tree := c.scope_tree(f.root)
	function := tree.scopes[c.unb_scope_of(f.root, t, object)].variable_scope
	member_start := t.nodes[member].start
	for token in f.tokens.inside(t.nodes[object].end, member_start, false) {
		if token.kind != .identifier {
			continue
		}
		node := un_node_by_range_index(t, token.start) or { continue }
		if t.typ(node) != .identifier {
			continue
		}
		call := uncdestr_enclosing_call(t, node)
		if call < 0 || tree.scopes[c.unb_scope_of(f.root, t, call)].variable_scope != function {
			continue
		}
		// The call the read is an argument of runs after it.
		if member_start < t.nodes[call].start || member_start > t.nodes[call].end {
			return true
		}
	}
	return false
}

// uncdestr_is_matching ports isMatchingDeclaration.
fn (mut c Checker) uncdestr_is_matching(f &UncdestrFile, declaration UncdestrDeclaration, member int, read UncdestrWrite) bool {
	t := f.t
	if t.nodes[declaration.object].end >= read.start {
		return false
	}
	if declaration.root_name != '' && read.root_name == declaration.root_name
		&& read.root_variable != declaration.root_variable {
		return false
	}
	if declaration.this_boundary >= 0 && read.this_boundary != declaration.this_boundary {
		return false
	}
	// isChildInParentScope
	tree := c.scope_tree(f.root)
	mut scope := read.scope
	for scope >= 0 && scope != declaration.scope {
		scope = tree.scopes[scope].upper
	}
	if scope < 0 {
		return false
	}
	loops := uncdestr_loop_ranges(t, member, declaration.object)
	return !c.uncdestr_is_root_reassigned(f, declaration, member, read.scope, loops)
		&& !c.uncdestr_is_member_reassigned(f, declaration, read, loops)
		&& !c.uncdestr_has_call_between(f, declaration.object, member)
}

// uncdestr_has_in_expression ports hasMatchingInExpression: `'name' in object`, or a `&&` with one.
fn (mut c Checker) uncdestr_has_in_expression(t &estree.EsTree, node int, member int) bool {
	if node < 0 {
		return false
	}
	operator := t.string_of(node, .operator) or { '' }
	left := t.node(node, .left) or { return false }
	right := t.node(node, .right) or { return false }
	if t.typ(node) == .binary_expression && operator == 'in' {
		property := t.node(member, .property) or { return false }
		object := t.node(member, .object) or { return false }
		name := un_static_string_value(t, left) or { return false }
		return t.typ(property) == .identifier && name == uncdestr_name(t, property)
			&& c.un_text(t, right) == c.un_text(t, object)
	}
	return t.typ(node) == .logical_expression && operator == '&&'
		&& (c.uncdestr_has_in_expression(t, left, member)
			|| c.uncdestr_has_in_expression(t, right, member))
}

// uncdestr_is_guarded ports isInTypeGuardedBranch: the member is read where `'name' in object` holds,
// and the test narrows the type of the object.
fn (mut c Checker) uncdestr_is_guarded(t &estree.EsTree, member int) bool {
	mut child := member
	mut parent := t.nodes[member].parent
	for parent >= 0 {
		if t.typ(parent) in [.accessor_property, .function_declaration, .method_definition,
			.property_definition] {
			return false
		}
		guard := match t.typ(parent) {
			.conditional_expression, .if_statement {
				if t.node(parent, .consequent) or { -1 } == child {
					t.node(parent, .test) or { -1 }
				} else {
					-1
				}
			}
			.logical_expression {
				if (t.string_of(parent, .operator) or { '' }) == '&&'
					&& t.node(parent, .right) or { -1 } == child {
					t.node(parent, .left) or { -1 }
				} else {
					-1
				}
			}
			else {
				-1
			}
		}
		if c.uncdestr_has_in_expression(t, guard, member) {
			return true
		}
		child = parent
		parent = t.nodes[parent].parent
	}
	return false
}

// uncdestr_problem ports getProblem.
fn (mut c Checker) uncdestr_problem(f &UncdestrFile, node int) ?Finding {
	t := f.t
	object := un_unwrap_ts_expression(t, t.node(node, .object)?)
	declarations := f.declarations[c.un_text(t, object)] or { return none }
	if uncdestr_should_ignore(t, node) {
		return none
	}
	property := t.node(node, .property)?
	scope := c.unb_scope_of(f.root, t, node)
	is_name := t.typ(object) == .identifier
	read := UncdestrWrite{
		property:      uncdestr_name(t, property)
		root_name:     if is_name { uncdestr_name(t, object) } else { '' }
		root_variable: if is_name { c.uncdestr_find_variable(f, scope, object) } else { -1 }
		this_boundary: if t.typ(object) == .this_expression {
			uncdestr_this_boundary(t, object)
		} else {
			-1
		}
		start:         t.nodes[node].start
		scope:         scope
	}
	member := c.un_text(t, property)
	mut value := -1
	for i := declarations.len - 1; i >= 0; i-- {
		available := c.uncdestr_available_member(f, declarations[i].pattern, member, scope)
		if available >= 0 && c.uncdestr_is_matching(f, declarations[i], node, read) {
			value = available
			break
		}
	}
	if value < 0 || c.uncdestr_is_guarded(t, node) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'consistentDestructuring'
	}
	if un_is_type(t, t.nodes[node].parent, .member_expression)
		|| f.tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
		return finding
	}
	name := uncdestr_name(t, value)
	return c.unarrays2_with_suggestion(finding, 'consistentDestructuringSuggest', {
		'expression': c.un_text(t, node)
		'property':   name
	}, [unarrays2_replace(t, node, name)])
}

fn (mut c Checker) lint_unicorn_consistent_destructuring(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut f := UncdestrFile{
		root:   root
		t:      t
		tokens: c.un_tokens(t)
	}
	mut members := []int{}
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression {
				members << node
			}
			.assignment_expression {
				c.uncdestr_add_writes(mut f, t.node(node, .left) or { -1 })
			}
			.for_in_statement, .for_of_statement {
				left := t.node(node, .left) or { continue }
				if t.typ(left) != .variable_declaration {
					c.uncdestr_add_writes(mut f, left)
				}
			}
			.update_expression, .unary_expression {
				argument := t.node(node, .argument) or { continue }
				if t.typ(argument) == .member_expression && (t.typ(node) == .update_expression
					|| (t.string_of(node, .operator) or { '' }) == 'delete') {
					c.uncdestr_add_member_write(mut f, argument)
				}
			}
			.variable_declarator {
				c.uncdestr_add_declaration(mut f, node)
			}
			else {}
		}
	}
	if f.declarations.len > 0 {
		for node in members {
			stats.checked++
			if finding := c.uncdestr_problem(&f, node) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
