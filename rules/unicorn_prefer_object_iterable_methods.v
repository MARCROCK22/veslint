module rules

import estree
import time
import treesitter { node_end, node_start }

// Port of the `unicorn/prefer-object-iterable-methods` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const upobjiter_messages = {
	'prefer-object-iterable-methods': 'Prefer `Object.{{preferredMethod}}()` over `Object.{{currentMethod}}()`.'
}

const upobjiter_abrupt_completions = [estree.NodeType.break_statement, .continue_statement,
	.return_statement, .throw_statement]

const upobjiter_callback_methods = ['every', 'findIndex', 'findLastIndex', 'flatMap', 'forEach',
	'map', 'some', 'reduce', 'reduceRight']

fn (mut c Checker) lint_unicorn_prefer_object_iterable_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		f := match t.typ(node) {
			.for_of_statement { c.upobjiter_for_of(ctx, node) }
			.call_expression { c.upobjiter_callback(ctx, node) }
			else { continue }
		}
		stats.checked++
		if finding := f {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// UpobjiterUse is `Object.keys(object)` or `Object.entries(object)` with what takes its elements.
struct UpobjiterUse {
	method_call int
	binding     int
	target      int // the body where the binding is used
	can_fix     bool
}

fn upobjiter_is_object_method(t &estree.EsTree, node int, method string) bool {
	return un_is_method_call(t, node,
		objects:          ['Object']
		methods:          [method]
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

// upobjiter_nodes ports traverse: the nodes below, without what is inside of functions and classes.
fn upobjiter_nodes(t &estree.EsTree, node int, root int, mut out []int) {
	out << node
	if node != root
		&& (unb_is_function(t, node) || t.typ(node) in [.class_declaration, .class_expression]) {
		return
	}
	for child in t.children(node) {
		upobjiter_nodes(t, child, root, mut out)
	}
}

fn upobjiter_traverse(t &estree.EsTree, node int) []int {
	mut out := []int{}
	upobjiter_nodes(t, node, node, mut out)
	return out
}

// upobjiter_uses_arguments ports hasCallbackArguments: `arguments` in the callback itself or in its arrow
// functions.
fn upobjiter_uses_arguments(t &estree.EsTree, callback int) bool {
	if t.typ(callback) != .function_expression {
		return false
	}
	mut targets := t.list(callback, .params) or { []int{} }
	body := t.node(callback, .body) or { return false }
	targets << body
	return targets.any(upobjiter_has_arguments(t, it, it))
}

fn upobjiter_has_arguments(t &estree.EsTree, node int, root int) bool {
	if upsp_is_identifier_named(t, node, 'arguments') {
		return true
	}
	if node != root && t.typ(node) in [.class_declaration, .class_expression, .function_declaration,
		.function_expression] {
		return false
	}
	return t.children(node).any(upobjiter_has_arguments(t, it, root))
}

fn (mut c Checker) upobjiter_for_of(ctx &UnCtx, node int) ?Finding {
	t := ctx.t
	if t.flag(node, .await_) or { false } {
		return none
	}
	binding := upiterctor_for_of_pattern(t, t.node(node, .left)?)
	if binding < 0 {
		return none
	}
	body := t.node(node, .body)?
	return c.upobjiter_problem(ctx, UpobjiterUse{
		method_call: t.node(node, .right)?
		binding:     binding
		target:      body
		can_fix:     !upobjiter_traverse(t, body).any(t.typ(it) in upobjiter_abrupt_completions)
	})
}

fn (mut c Checker) upobjiter_callback(ctx &UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:           upobjiter_callback_methods
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	) {
		return none
	}
	callee := t.node(node, .callee)?
	method_call := t.node(callee, .object)?
	method := t.string_of(t.node(callee, .property)?, .name)?
	is_entries := upobjiter_is_object_method(t, method_call, 'entries')
	if !is_entries && !(method == 'map' && upobjiter_is_object_method(t, method_call, 'keys')) {
		return none
	}
	index := if method in ['reduce', 'reduceRight'] { 1 } else { 0 }
	if index == 1 && (t.list(node, .arguments) or { []int{} }).len != 2 {
		return none
	}
	// isSupportedCallback
	callback := un_argument_at(t, node, 0)
	if t.typ(callback) !in [.arrow_function_expression, .function_expression]
		|| (t.flag(callback, .async) or { false }) || (t.flag(callback, .generator) or { false }) {
		return none
	}
	params := t.list(callback, .params) or { []int{} }
	maximum := if is_entries { index + 2 } else { index + 1 }
	if params.len <= index || params.len > maximum
		|| (params.len != index + 1 && t.typ(params.last()) != .identifier)
		|| upobjiter_uses_arguments(t, callback) {
		return none
	}
	body := t.node(callback, .body)?
	if unb_is_function(t, body) || t.typ(body) in [.class_declaration, .class_expression] {
		return none
	}
	return c.upobjiter_problem(ctx, UpobjiterUse{
		method_call: method_call
		binding:     params[index]
		target:      body
		can_fix:     !upobjiter_traverse(t, body).any(t.typ(it) == .throw_statement)
	})
}

// upobjiter_problem ports getObjectMethodProblem.
fn (mut c Checker) upobjiter_problem(ctx &UnCtx, use UpobjiterUse) ?Finding {
	if upobjiter_is_object_method(ctx.t, use.method_call, 'keys') {
		return c.upobjiter_keys_problem(ctx, use)
	}
	if upobjiter_is_object_method(ctx.t, use.method_call, 'entries') {
		return c.upobjiter_entries_problem(ctx, use)
	}
	return none
}

// upobjiter_references ports getVariableReferencesInNode and the check of isWriteReference: the
// references of the binding in the node, none when it is written there.
fn (mut c Checker) upobjiter_references(ctx &UnCtx, binding int, node int) ?[]int {
	v := c.un_find_variable(ctx, binding)
	if v < 0 {
		return []int{}
	}
	tree := c.scope_tree(ctx.root)
	start, end := ctx.t.nodes[node].start, ctx.t.nodes[node].end
	mut out := []int{}
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if node_start(reference.identifier) < start || node_end(reference.identifier) > end {
			continue
		}
		if !reference.init && reference.write {
			return none
		}
		out << r
	}
	return out
}

// upobjiter_is_same_scoped_reference ports isSameScopedReference.
fn (mut c Checker) upobjiter_is_same_scoped_reference(ctx &UnCtx, a int, b int) bool {
	t := ctx.t
	left := un_unwrap_chain_and_ts_expression(t, a)
	right := un_unwrap_chain_and_ts_expression(t, b)
	if left < 0 || right < 0 {
		return false
	}
	if t.typ(left) == .identifier && t.typ(right) == .identifier {
		return c.unc_is_same_binding(ctx.root, t, left, right)
	}
	if t.typ(left) == .member_expression && t.typ(right) == .member_expression {
		if !c.unb_is_same_reference(t, left, right)
			|| !c.upobjiter_is_same_scoped_reference(ctx, t.node(left, .object) or { -1 }, t.node(right, .object) or { -1 }) {
			return false
		}
		return !(t.flag(left, .computed) or { false })
			|| c.upobjiter_is_same_scoped_reference(ctx, t.node(left, .property) or { -1 }, t.node(right, .property) or { -1 })
	}
	return c.unb_is_same_reference(t, left, right)
}

// upobjiter_has_object_write ports hasObjectWrite.
fn (mut c Checker) upobjiter_has_object_write(ctx &UnCtx, nodes []int, target int, object int) bool {
	t := ctx.t
	variable := un_unwrap_chain_and_ts_expression(t, object)
	if t.typ(variable) == .identifier && c.upobjiter_references(ctx, variable, target) == none {
		return true
	}
	for node in nodes {
		if t.typ(node) == .member_expression && un_is_left_hand_side(t, node)
			&& c.upobjiter_is_same_scoped_reference(ctx, t.node(node, .object) or { -1 }, object) {
			return true
		}
	}
	return false
}

// upobjiter_value_members ports getDirectValueMembers: the `object[key]` of the body, none when one of
// them is not a plain read.
fn (mut c Checker) upobjiter_value_members(ctx &UnCtx, nodes []int, object int, key_variable int) ?[]int {
	t := ctx.t
	mut out := []int{}
	for node in nodes {
		if !un_is_member(t, node, computed: true, optional: false)
			|| !c.upobjiter_is_same_scoped_reference(ctx, t.node(node, .object) or { -1 }, object) {
			continue
		}
		property := t.node(node, .property) or { continue }
		if t.typ(property) != .identifier || c.un_find_variable(ctx, property) != key_variable {
			continue
		}
		// isMutationTarget
		if un_is_left_hand_side(t, node)
			|| unc_is_reference_context(t, un_outermost_chain_and_ts_expression(t, node)) {
			return none
		}
		out << node
	}
	return out
}

// upobjiter_has_unsafe_side_effect ports hasUnsafeSideEffectAroundValueRead: something before or after a
// value read has a side effect.
fn upobjiter_has_unsafe_side_effect(t &estree.EsTree, nodes []int, members []int) bool {
	for node in nodes {
		start, end := t.nodes[node].start, t.nodes[node].end
		if members.any(end <= t.nodes[it].start || start >= t.nodes[it].end)
			&& unb_has_side_effect(t, node, false) {
			return true
		}
	}
	return false
}

// upobjiter_is_parameter_parenthesized ports isArrowParameterParenthesized.
fn (c &Checker) upobjiter_is_parameter_parenthesized(ctx &UnCtx, parameter int) bool {
	t := ctx.t
	if !un_is_type(t, t.nodes[parameter].parent, .arrow_function_expression) {
		return true
	}
	previous := ctx.tokens.before(t.nodes[parameter].start, false) or { return false }
	next := ctx.tokens.after(t.nodes[parameter].end, false) or { return false }
	return c.token_text(previous) == '(' && c.token_text(next) == ')'
}

fn (mut c Checker) upobjiter_keys_problem(ctx &UnCtx, use UpobjiterUse) ?Finding {
	t := ctx.t
	if t.typ(use.binding) != .identifier || t.node(use.binding, .type_annotation) != none {
		return none
	}
	references := c.upobjiter_references(ctx, use.binding, use.target)?
	object := un_argument_at(t, use.method_call, 0)
	nodes := upobjiter_traverse(t, use.target)
	if c.upobjiter_has_object_write(ctx, nodes, use.target, object) {
		return none
	}
	key_variable := c.un_find_variable(ctx, use.binding)
	members := c.upobjiter_value_members(ctx, nodes, object, key_variable)?
	if members.len == 0 {
		return none
	}
	// A TypeScript cast of the object (`(object as Type)[key]`) moves to the argument.
	mut replacement := ''
	objects := members.map(t.node(it, .object) or { -1 })
	if objects.any(unb_is_ts_wrapper(t, it)) {
		replacement = c.un_text(t, objects[0])
		if objects.any(c.un_text(t, it) != replacement) {
			return none
		}
	}
	tree := c.scope_tree(ctx.root)
	properties := members.map(t.node(it, .property) or { -1 })
	mut has_key_reference := false
	for r in references {
		if c.un_reference_node(t, tree.references[r].identifier) or { -1 } !in properties {
			has_key_reference = true
			break
		}
	}
	value_name := un_available_variable_name(tree, 'value', un_scopes(tree, c.un_scope_of(ctx,
		use.binding)), fn (_ string) bool {
		return true
	}) or { 'value' }
	mut binding_text := value_name
	if has_key_reference {
		binding_text = '[${t.string_of(use.binding, .name)?}, ${value_name}]'
		if !c.upobjiter_is_parameter_parenthesized(ctx, use.binding) {
			binding_text = '(${binding_text})'
		}
	}
	preferred := if has_key_reference { 'entries' } else { 'values' }
	finding := c.upobjiter_finding(t, use.method_call, 'keys', preferred)?
	// Moving the cast replaces the argument: not with a comment in it.
	if !use.can_fix || c.upobjiter_has_comments(ctx, use.binding, members)
		|| upobjiter_has_unsafe_side_effect(t, nodes, members)
		|| (replacement != '' && c.upobjiter_has_comments(ctx, object, [])) {
		return finding
	}
	method_fix := c.upobjiter_method_fix(t, use.method_call, preferred)?
	mut fixes := c.upobjiter_replace(ctx, use.binding, binding_text)
	fixes << method_fix
	for member in members {
		fixes << c.upobjiter_replace(ctx, member, value_name)
	}
	if replacement != '' {
		fixes << fix_replace_range(t.nodes[object].start, t.nodes[object].end, replacement)
	}
	return c.uncollections_add_fix(finding, fixes)
}

fn (mut c Checker) upobjiter_entries_problem(ctx &UnCtx, use UpobjiterUse) ?Finding {
	t := ctx.t
	// isSupportedObjectEntriesBinding
	if t.typ(use.binding) != .array_pattern {
		return none
	}
	elements := t.list(use.binding, .elements) or { return none }
	if elements.len > 2 || elements.all(it < 0) || elements.any(it >= 0
		&& (t.typ(it) != .identifier || t.node(it, .type_annotation) != none)) {
		return none
	}
	mut counts := [0, 0]
	for i, element in elements {
		if element >= 0 {
			references := c.upobjiter_references(ctx, element, use.target)?
			counts[i] = references.len
		}
	}
	// getPreferredObjectEntriesMethod
	if counts[0] == counts[1] || (counts[0] > 0 && counts[1] > 0) {
		return none
	}
	preferred := if counts[0] == 0 { 'values' } else { 'keys' }
	used := if counts[0] == 0 { elements[1] } else { elements[0] }
	finding := c.upobjiter_finding(t, use.method_call, 'entries', preferred)?
	if !use.can_fix || c.upobjiter_has_comments(ctx, use.binding, []) {
		return finding
	}
	method_fix := c.upobjiter_method_fix(t, use.method_call, preferred)?
	mut fixes := c.upobjiter_replace(ctx, use.binding, t.string_of(used, .name)?)
	fixes << method_fix
	return c.uncollections_add_fix(finding, fixes)
}

fn (c &Checker) upobjiter_finding(t &estree.EsTree, method_call int, current string, preferred string) ?Finding {
	return Finding{
		stmt:       c.es_tree_position(t, t.node(t.node(method_call, .callee)?, .property)?)
		message_id: 'prefer-object-iterable-methods'
		data:       {
			'currentMethod':   current
			'preferredMethod': preferred
		}
	}
}

fn (c &Checker) upobjiter_method_fix(t &estree.EsTree, method_call int, method string) ?Fix {
	property := t.node(t.node(method_call, .callee)?, .property)?
	return fix_replace_range(t.nodes[property].start, t.nodes[property].end, method)
}

// upobjiter_has_comments ports hasCommentsInside, of the node and of the others.
fn (c &Checker) upobjiter_has_comments(ctx &UnCtx, node int, others []int) bool {
	t := ctx.t
	return ctx.tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0
		|| others.any(ctx.tokens.comments_inside(t.nodes[it].start, t.nodes[it].end).len > 0)
}

// upobjiter_replace ports replaceNode.
fn (c &Checker) upobjiter_replace(ctx &UnCtx, node int, text string) []Fix {
	mut fixes := [fix_replace_range(ctx.t.nodes[node].start, ctx.t.nodes[node].end, text)]
	fixes << c.un_fix_space_around_keyword(ctx.t, ctx.tokens, node)
	return fixes
}
