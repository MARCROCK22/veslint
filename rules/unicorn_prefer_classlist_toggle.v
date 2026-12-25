module rules

import estree
import time

// Port of the `unicorn/prefer-classlist-toggle` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and suggestion.

const updct_messages = {
	'prefer-classlist-toggle/error':      'Prefer using `Element#classList.toggle()` to toggle class names.'
	'prefer-classlist-toggle/suggestion': 'Replace with `Element#classList.toggle()`.'
}

fn (mut c Checker) lint_unicorn_prefer_classlist_toggle(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.if_statement, .conditional_expression] {
			continue
		}
		stats.checked++
		if finding := c.updct_clauses(t, tokens, node) {
			findings << finding
		} else if finding := c.updct_method_name(t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// updct_problem ports getProblem: a fix for a statement, a suggestion for an expression.
fn (c &Checker) updct_problem(t &estree.EsTree, node int, value int, fix ?Fix) Finding {
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-classlist-toggle/error'
	}
	change := fix or { return finding }
	if t.typ(value) == .if_statement || unc_is_expression_statement(t, value)
		|| unc_is_expression_statement(t, t.nodes[value].parent) {
		return Finding{
			...finding
			has_fix: true
			fix:     change
		}
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'prefer-classlist-toggle/suggestion'
				fix:        change
			},
		]
	}
}

// updct_is_class_list ports isClassList.
fn updct_is_class_list(t &estree.EsTree, node int) bool {
	return un_is_member(t, node, properties: ['classList'], computed: false)
}

// updct_is_call ports isClassListMethodCall.
fn updct_is_call(t &estree.EsTree, node int, methods []string) bool {
	if !un_is_method_call(t, node,
		methods:          methods
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	return updct_is_class_list(t, t.node(callee, .object) or { return false })
}

// updct_is_same ports isSameElementAndClassName.
fn (mut c Checker) updct_is_same(t &estree.EsTree, a int, b int) bool {
	list_a := t.node(t.node(a, .callee) or { return false }, .object) or { return false }
	list_b := t.node(t.node(b, .callee) or { return false }, .object) or { return false }
	return c.unb_is_same_reference(t, list_a, list_b)
		&& c.unb_is_same_reference(t, (t.list(a, .arguments) or { return false })[0], (t.list(b, .arguments) or {
			return false
		})[0])
}

// updct_contains_call ports getClassListContainsCall: the condition asks for the class that the call
// adds or removes.
fn (mut c Checker) updct_contains_call(t &estree.EsTree, condition int, negative bool, call int) ?int {
	if !negative {
		if !un_is_logic_not(t, condition) {
			return none
		}
		return c.updct_contains_call(t, t.node(condition, .argument)?, true, call)
	}
	node := if t.typ(condition) == .chain_expression {
		t.node(condition, .expression)?
	} else {
		condition
	}
	return if updct_is_call(t, node, ['contains']) && c.updct_is_same(t, node, call) {
		node
	} else {
		none
	}
}

fn (c &Checker) updct_condition_text(t &estree.EsTree, tokens &SourceTokens, node int, negative bool) string {
	return if negative {
		c.unb_negated_expression_text(t, tokens, node)
	} else {
		c.undom_force_text(t, tokens, node)
	}
}

// updct_is_optional: the classList of the call is read with `?.`.
fn updct_is_optional(t &estree.EsTree, call int) bool {
	callee := t.node(call, .callee) or { return false }
	return t.flag(t.node(callee, .object) or { return false }, .optional) or { false }
}

fn updct_method(t &estree.EsTree, call int) string {
	callee := t.node(call, .callee) or { return '' }
	return t.string_of(t.node(callee, .property) or { return '' }, .name) or { '' }
}

fn updct_clause(t &estree.EsTree, clause int) int {
	mut node := un_single_statement(t, clause)
	for typ in [estree.NodeType.expression_statement, .chain_expression] {
		if un_is_type(t, node, typ) {
			node = t.node(node, .expression) or { return -1 }
		}
	}
	return node
}

// updct_clauses is the first listener: `if (a) b.classList.add('c'); else b.classList.remove('c');`.
fn (mut c Checker) updct_clauses(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	consequent := updct_clause(t, t.node(node, .consequent)?)
	alternate := updct_clause(t, t.node(node, .alternate)?)
	if !updct_is_call(t, consequent, ['add', 'remove'])
		|| !updct_is_call(t, alternate, ['add', 'remove'])
		|| updct_method(t, consequent) == updct_method(t, alternate)
		|| !c.updct_is_same(t, consequent, alternate) {
		return none
	}
	return c.updct_problem(t, node, node, c.updct_clauses_fix(t, tokens, node, consequent, alternate))
}

fn (mut c Checker) updct_clauses_fix(t &estree.EsTree, tokens &SourceTokens, node int, consequent int, alternate int) ?Fix {
	// The whole statement is replaced, a comment inside it would be dropped.
	if tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
		return none
	}
	class_list := t.node(t.node(consequent, .callee)?, .object)?
	element := c.un_parenthesized_text(t, tokens, t.node(class_list, .object)?)
	class_name := c.un_parenthesized_text(t, tokens, (t.list(consequent, .arguments)?)[0])
	negative := updct_method(t, consequent) == 'remove'
	test := t.node(node, .test)?
	mut optional := updct_is_optional(t, consequent) || updct_is_optional(t, alternate)
	mut force := ''
	if contains := c.updct_contains_call(t, test, negative, consequent) {
		optional = optional || updct_is_optional(t, contains)
	} else {
		force = ', ${c.updct_condition_text(t, tokens, test, negative)}'
	}
	mark := if optional { '?' } else { '' }
	mut text := '${element}${mark}.classList.toggle(${class_name}${force})'
	is_expression := t.typ(node) == .conditional_expression
	if !is_expression {
		text += ';'
	}
	if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), text) {
		text = ';${text}'
	}
	mut fixes := [fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)]
	if is_expression {
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	}
	has_fix, fix := c.merge_fixes(fixes) or { return none }
	return if has_fix { fix } else { none }
}

// updct_method_name is the second listener: `element.classList[condition ? 'add' : 'remove']('a')`.
fn (mut c Checker) updct_method_name(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	if t.typ(node) != .conditional_expression {
		return none
	}
	first := un_static_string_value(t, t.node(node, .consequent)?)?
	second := un_static_string_value(t, t.node(node, .alternate)?)?
	member := t.nodes[node].parent
	if first !in ['add', 'remove'] || second !in ['add', 'remove'] || first == second
		|| !un_is_member(t, member, computed: true, optional: false)
		|| t.node(member, .property)? != node
		|| !updct_is_class_list(t, t.node(member, .object)?) {
		return none
	}
	call := t.nodes[member].parent
	if !un_is_call(t, call, optional: false, arguments_length: 1) || t.node(call, .callee)? != member {
		return none
	}
	return c.updct_problem(t, node, call, c.updct_method_name_fix(t, tokens, node, member, call,
		first == 'remove'))
}

fn (mut c Checker) updct_method_name_fix(t &estree.EsTree, tokens &SourceTokens, node int, member int, call int, negative bool) ?Fix {
	// The computed member access is rebuilt, a comment in it would be dropped.
	if tokens.comments_inside(t.nodes[member].start, t.nodes[member].end).len > 0 {
		return none
	}
	test := t.node(node, .test)?
	mut fixes := [c.un_replace_member_property(t, tokens, member, '.toggle')]
	if c.updct_contains_call(t, test, negative, call) == none {
		// The condition goes after the parentheses of the argument.
		_, end := c.un_parenthesized_range(t, tokens, (t.list(call, .arguments)?)[0])
		fixes << fix_insert_at(end, ', ${c.updct_condition_text(t, tokens, test, negative)}')
	}
	has_fix, fix := c.merge_fixes(fixes) or { return none }
	return if has_fix { fix } else { none }
}
