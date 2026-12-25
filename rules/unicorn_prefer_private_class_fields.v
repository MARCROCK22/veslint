module rules

import estree
import time

// Port of the `unicorn/prefer-private-class-fields` rule of eslint-plugin-unicorn 81.0.2: the class
// members with a leading underscore, which become private with their `this._name` accesses when nothing
// else can reach them.

const unppf_messages = {
	'prefer-private-class-fields':              'Prefer the private class field `{{replacement}}` over the underscore-prefixed `{{original}}`.'
	'prefer-private-class-fields/bound-method': 'Convert to a private arrow-function field.'
}

// UnppfCandidate are the members of a class with the same underscore name.
struct UnppfCandidate {
	name string
mut:
	members []int
}

enum UnppfAccess {
	blocked
	convertible
	ignored
	written
}

// UnppfFile is what the listeners collect before Program:exit.
struct UnppfFile {
mut:
	accesses         map[string][]int // `x._name`, by name
	blocking         map[string]bool  // names with a reference no private field can have
	observed         map[int]bool     // the class bodies whose `this` is enumerated
	unknown_computed bool             // `this[expression]`
	class_bodies     []int
	candidates       map[int][]UnppfCandidate // by class body
}

fn (mut c Checker) lint_unicorn_prefer_private_class_fields(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut file := UnppfFile{}
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression { file.member_expression(t, node) }
			.this_expression { file.this_expression(t, node) }
			.property { file.property(t, node) }
			.class_body { file.class_body(t, node) }
			else {}
		}
	}
	for class_body in file.class_bodies {
		for candidate in file.candidates[class_body] or { continue } {
			stats.checked++
			findings << c.unppf_problem(t, tokens, &file, class_body, candidate)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut f UnppfFile) member_expression(t &estree.EsTree, node int) {
	property := unclasses_child(t, node, .property)
	if !unclasses_flag(t, node, .computed) {
		name := unclasses_text(t, property, .name)
		if un_is_type(t, property, .identifier) && name.starts_with('_') {
			f.accesses[name] << node
		}
		return
	}
	if name := unclasses_static_name(t, property, true) {
		if name.starts_with('_') {
			f.blocking[name] = true
		}
	} else if unclasses_is_this(t, unclasses_child(t, node, .object)) {
		f.unknown_computed = true
	}
}

fn (mut f UnppfFile) this_expression(t &estree.EsTree, node int) {
	expression := unb_outermost_chain_and_ts(t, node)
	if !unppf_is_observation(t, expression, t.nodes[expression].parent) {
		return
	}
	owner := unclasses_this_owner(t, node)
	if owner >= 0 {
		f.observed[owner] = true
	}
}

// property: `const {_foo} = this` has no private equivalent.
fn (mut f UnppfFile) property(t &estree.EsTree, node int) {
	pattern := t.nodes[node].parent
	if !un_is_type(t, pattern, .object_pattern) {
		return
	}
	if name := unclasses_key_name(t, node) {
		if name.starts_with('_') {
			f.blocking[name] = true
		}
	} else if unclasses_flag(t, node, .computed)
		&& unclasses_is_this(t, unppf_destructured_object(t, pattern)) {
		f.unknown_computed = true
	}
}

fn (mut f UnppfFile) class_body(t &estree.EsTree, node int) {
	f.class_bodies << node
	mut candidates := []UnppfCandidate{}
	for member in unclasses_list(t, node, .body) {
		if !unppf_is_candidate(t, member) {
			continue
		}
		name := unclasses_text(t, unclasses_child(t, member, .key), .name)
		// `#constructor` is a syntax error.
		if name[1..] == 'constructor' || !un_is_identifier_name(name[1..])
			|| unppf_has_private_member(t, node, name[1..]) {
			continue
		}
		mut added := false
		for mut candidate in candidates {
			if candidate.name == name {
				candidate.members << member
				added = true
			}
		}
		if !added {
			candidates << UnppfCandidate{
				name:    name
				members: [member]
			}
		}
	}
	if candidates.len > 0 {
		f.candidates[node] = candidates
	}
}

// unppf_is_candidate ports isCandidateMember.
fn unppf_is_candidate(t &estree.EsTree, member int) bool {
	if t.typ(member) !in [.property_definition, .method_definition, .accessor_property] {
		return false
	}
	key := unclasses_child(t, member, .key)
	if unclasses_flag(t, member, .computed) || !un_is_type(t, key, .identifier)
		|| !unclasses_text(t, key, .name).starts_with('_') {
		return false
	}
	return t.string_of(member, .accessibility) == none && !unclasses_flag(t, member, .declare_)
		&& !unclasses_flag(t, member, .readonly) && !unclasses_flag(t, member, .override)
		&& !unclasses_has_decorators(t, member)
}

// unppf_has_private_member ports hasPrivateMember.
fn unppf_has_private_member(t &estree.EsTree, class_body int, name string) bool {
	for member in unclasses_list(t, class_body, .body) {
		key := unclasses_child(t, member, .key)
		if un_is_type(t, key, .private_identifier) && unclasses_text(t, key, .name) == name {
			return true
		}
	}
	return false
}

// unppf_may_have_name ports mayHaveMemberNamed.
fn unppf_may_have_name(t &estree.EsTree, member int, name string) bool {
	member_name := unclasses_key_name(t, member) or { return unclasses_flag(t, member, .computed) }
	return member_name == name
}

// unppf_destructured_object ports getDestructuredObject: what a destructuring pattern reads from.
fn unppf_destructured_object(t &estree.EsTree, pattern int) int {
	parent := t.nodes[pattern].parent
	if un_is_type(t, parent, .variable_declarator) && unclasses_child(t, parent, .id) == pattern {
		return unclasses_child(t, parent, .init)
	}
	if un_is_type(t, parent, .assignment_expression)
		&& unclasses_child(t, parent, .left) == pattern {
		return unclasses_child(t, parent, .right)
	}
	return -1
}

// unppf_is_observation ports isObjectObservationExpression: the expression is spread, destructured with
// a rest element or enumerated.
fn unppf_is_observation(t &estree.EsTree, expression int, parent int) bool {
	if parent < 0 {
		return false
	}
	match t.typ(parent) {
		.spread_element {
			return true
		}
		.variable_declarator, .assignment_expression {
			pattern := unclasses_child(t, parent, if t.typ(parent) == .variable_declarator {
				estree.Key.id
			} else {
				estree.Key.left
			})
			return un_is_type(t, pattern, .object_pattern)
				&& unclasses_list(t, pattern, .properties).any(t.typ(it) == .rest_element)
		}
		.call_expression {
			callee := unclasses_child(t, parent, .callee)
			if expression !in unclasses_list(t, parent, .arguments)
				|| !un_is_type(t, callee, .member_expression) {
				return false
			}
			object := unclasses_child(t, callee, .object)
			if !un_is_type(t, object, .identifier) {
				return false
			}
			name := unclasses_property_name(t, callee) or { return false }
			return match unclasses_text(t, object, .name) {
				'Object' { name in ['assign', 'entries', 'keys', 'values'] }
				'JSON' { name == 'stringify' }
				else { false }
			}
		}
		else {
			return false
		}
	}
}

// unppf_has_inheritance_conflict ports hasInheritanceCandidateConflict: the class extends another one,
// or a class that does has a member with the name.
fn unppf_has_inheritance_conflict(t &estree.EsTree, class_body int, name string, class_bodies []int) bool {
	if t.node(t.nodes[class_body].parent, .super_class) != none {
		return true
	}
	for other in class_bodies {
		if other != class_body && t.node(t.nodes[other].parent, .super_class) != none
			&& unclasses_list(t, other, .body).any(unppf_may_have_name(t, it, name)) {
			return true
		}
	}
	return false
}

// unppf_is_getter_setter_pair ports isGetterSetterPair.
fn unppf_is_getter_setter_pair(t &estree.EsTree, members []int) bool {
	if members.len != 2
		|| unclasses_flag(t, members[0], .static_) != unclasses_flag(t, members[1], .static_) {
		return false
	}
	kinds := members.map(unclasses_text(t, it, .kind))
	return kinds[0] != kinds[1] && kinds.all(it in ['get', 'set'])
}

// unppf_is_in_initializer ports isInFieldInitializerBeforeOrAtMember.
fn unppf_is_in_initializer(t &estree.EsTree, node int, member int, class_body int) bool {
	if unclasses_flag(t, member, .static_) {
		return false
	}
	element := unclasses_element(t, node)
	members := unclasses_list(t, class_body, .body)
	return un_is_type(t, element, .property_definition) && !unclasses_flag(t, element, .static_)
		&& members.index(element) <= members.index(member)
}

// unppf_access_state ports getMemberAccessState.
fn unppf_access_state(t &estree.EsTree, file &UnppfFile, access int, name string, member int, class_body int) UnppfAccess {
	outermost := t.nodes[unb_outermost_chain_and_ts(t, access)].parent
	if !unclasses_is_this(t, unclasses_child(t, access, .object))
		|| (un_is_type(t, outermost, .unary_expression)
			&& unclasses_text(t, outermost, .operator) == 'delete')
		|| unclasses_flag(t, access, .optional) || unclasses_is_in_element_definition(t, access) {
		return .blocked
	}
	owner := unclasses_this_owner(t, access)
	if owner != class_body {
		candidates := file.candidates[owner] or { []UnppfCandidate{} }
		return if candidates.any(it.name == name) { UnppfAccess.ignored } else { .blocked }
	}
	if unclasses_flag(t, member, .static_) || unclasses_is_in_static_context(t, access)
		|| (t.typ(member) == .property_definition
			&& unppf_is_in_initializer(t, access, member, class_body)) {
		return .blocked
	}
	if t.typ(member) == .method_definition && unclasses_text(t, member, .kind) == 'method'
		&& unb_is_left_hand_side(t, access) {
		return .written
	}
	return .convertible
}

// unppf_binding_statement ports getConstructorBindingStatement: `this._name = this._name.bind(this);` in
// the constructor, -1 for another access.
fn unppf_binding_statement(t &estree.EsTree, access int, name string) int {
	assignment := t.nodes[access].parent
	if !un_is_type(t, assignment, .assignment_expression)
		|| unclasses_child(t, assignment, .left) != access
		|| unclasses_text(t, assignment, .operator) != '='
		|| !un_is_type(t, unclasses_child(t, access, .object), .this_expression) {
		return -1
	}
	call := unclasses_child(t, assignment, .right)
	if !un_is_method_call(t, call,
		methods:          ['bind']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || !un_is_type(t, unclasses_list(t, call, .arguments)[0], .this_expression) {
		return -1
	}
	method := unclasses_child(t, unclasses_child(t, call, .callee), .object)
	if !un_is_member(t, method, properties: [name], optional: false)
		|| !un_is_type(t, unclasses_child(t, method, .object), .this_expression) {
		return -1
	}
	statement := t.nodes[assignment].parent
	if !un_is_type(t, statement, .expression_statement) {
		return -1
	}
	block := t.nodes[statement].parent
	if !un_is_type(t, block, .block_statement) {
		return -1
	}
	function := t.nodes[block].parent
	constructor := if function >= 0 { t.nodes[function].parent } else { -1 }
	return if un_is_type(t, constructor, .method_definition)
		&& unclasses_text(t, constructor, .kind) == 'constructor'
		&& unclasses_child(t, unclasses_child(t, constructor, .value), .body) == block {
		statement
	} else {
		-1
	}
}

// unppf_is_method_only_reference: `arguments`, `eval` and `new.target` are not the same in an arrow
// function (hasMethodOnlyReference).
fn unppf_is_method_only_reference(t &estree.EsTree, node int) bool {
	return (t.typ(node) == .identifier && unclasses_text(t, node, .name) in [
		'arguments',
		'eval',
	])
		|| unc_is_new_target(t, node)
}

// unppf_bound_method ports getBoundMethodSuggestion: the method the constructor binds becomes a private
// field with an arrow function; none when that is not possible.
fn (c &Checker) unppf_bound_method(t &estree.EsTree, tokens &SourceTokens, member int, writes []int, accesses []int, name string, replacement string) ?Fix {
	function := unclasses_child(t, member, .value)
	signature := tokens.after(t.nodes[unclasses_child(t, member, .key)].end, false)?
	if writes.len != 1 || t.node(function, .body) == none || unclasses_flag(t, function, .generator)
		|| t.node(function, .type_parameters) != none || unclasses_flag(t, member, .optional) {
		return none
	}
	for parameter in unclasses_list(t, function, .params) {
		if unclasses_has_decorators(t, parameter) || (t.typ(parameter) == .identifier
			&& unclasses_text(t, parameter, .name) == 'this') {
			return none
		}
	}
	if accesses.any(unppf_is_in_initializer(t, it, member, t.nodes[member].parent))
		|| unc_contains_node(t, function, unppf_is_method_only_reference)
		|| tokens.comments_inside(t.nodes[member].start, t.nodes[member].end).any(it.start < signature.start) {
		return none
	}
	statement := unppf_binding_statement(t, writes[0], name)
	if statement < 0
		|| tokens.comments_inside(t.nodes[statement].start, t.nodes[statement].end).len > 0 {
		return none
	}
	async := if unclasses_flag(t, function, .async) { 'async ' } else { '' }
	mut fixes := [
		fix_replace_range(t.nodes[member].start, signature.start, '${replacement} = ${async}'),
	]
	before_body := tokens.before(t.nodes[unclasses_child(t, function, .body)].start, false)?
	fixes << fix_insert_at(before_body.end, ' =>')
	fixes << fix_insert_at(t.nodes[member].end, ';')
	for access in accesses {
		if !unclasses_is_inside(t, access, statement) {
			property := unclasses_child(t, access, .property)
			fixes << fix_replace_range(t.nodes[property].start, t.nodes[property].end, replacement)
		}
	}
	after := tokens.after(t.nodes[statement].end, false)?
	preserve_semicolon := c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[statement].start,
		false), c.token_text(after))
	fixes << c.unc_remove_statement(t, tokens, statement, statement, preserve_semicolon)
	_, fix := c.merge_fixes(fixes) or { return none }
	return fix
}

// unppf_problem is the report of a member, the body of the loop of Program:exit.
fn (c &Checker) unppf_problem(t &estree.EsTree, tokens &SourceTokens, file &UnppfFile, class_body int, candidate UnppfCandidate) Finding {
	name := candidate.name
	members := candidate.members
	replacement := '#${name[1..]}'
	problem := Finding{
		stmt:       c.es_tree_position(t, unclasses_child(t, members[0], .key))
		message_id: 'prefer-private-class-fields'
		data:       {
			'original':    name
			'replacement': replacement
		}
	}
	// Two private members with the same name are a syntax error, but a getter and its setter.
	if members.len > 1 && !unppf_is_getter_setter_pair(t, members) {
		return problem
	}
	mut is_blocked := file.unknown_computed || name in file.blocking || class_body in file.observed
		|| unclasses_list(t, class_body, .body).any(it !in members
			&& unppf_may_have_name(t, it, name))
		|| unppf_has_inheritance_conflict(t, class_body, name, file.class_bodies)
	mut convertible := []int{}
	mut writes := []int{}
	for access in file.accesses[name] or { []int{} } {
		match unppf_access_state(t, file, access, name, members[0], class_body) {
			.blocked { is_blocked = true }
			.convertible { convertible << access }
			.written { writes << access }
			.ignored {}
		}
	}
	if is_blocked {
		return problem
	}
	if writes.len > 0 {
		fix := c.unppf_bound_method(t, tokens, members[0], writes, convertible, name, replacement) or {
			return problem
		}
		return Finding{
			...problem
			suggestions: [
				Suggestion{
					message_id: 'prefer-private-class-fields/bound-method'
					fix:        fix
				},
			]
		}
	}
	mut renamed := members.map(unclasses_child(t, it, .key))
	renamed << convertible.map(unclasses_child(t, it, .property))
	has_fix, fix := c.merge_fixes(renamed.map(fix_replace_range(t.nodes[it].start, t.nodes[it].end,
		replacement))) or { return problem }
	return Finding{
		...problem
		has_fix: has_fix
		fix:     fix
	}
}
