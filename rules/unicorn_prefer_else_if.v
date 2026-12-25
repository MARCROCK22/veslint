module rules

import estree
import math
import time

// Port of the `unicorn/prefer-else-if` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its fix and its suggestion.

const upei_messages = {
	'prefer-else-if': 'Prefer `else if` over an adjacent `if` with a related condition.'
	'suggestion':     'Insert `else` before this `if`.'
}

// UpeiComparison is a ComparisonInfo: what the conditions compare, and the keys of the values.
struct UpeiComparison {
	discriminant int
	keys         map[string]bool
}

fn (mut c Checker) lint_unicorn_prefer_else_if(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut x := c.unexits_context(root, t, tokens, abs_path)
	x.asks_branch_exit = true
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		if t.typ(t.nodes[node].parent) !in [.block_statement, .static_block, .switch_case]
			&& !unb_is_in_program(t, node) {
			continue
		}
		previous := unc_previous_node(t, node)
		if !un_is_type(t, previous, .if_statement) {
			continue
		}
		finding, found := c.upei_problem(mut x, previous, node, mut types)!
		if found {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upei_literal_key ports getStaticEqualityNodeKey; none for a node that is not a
// isStaticEqualityValue.
fn upei_literal_key(t &estree.EsTree, node int) ?string {
	if un_is_undefined(t, node) {
		return 'undefined:undefined'
	}
	if value := un_static_string_value(t, node) {
		return 'string:${value}'
	}
	if t.typ(node) != .literal || un_is_regex_literal(t, node) {
		return none
	}
	bigint := t.string_of(node, .bigint) or { '' }
	if bigint != '' {
		return 'bigint:${bigint}'
	}
	value := t.get(node, .value)
	return match value {
		f64 { 'number:${math.f64_bits(value)}' }
		bool { 'boolean:${value}' }
		else { 'object:null' }
	}
}

// upei_is_static_reference ports isStaticReference.
fn upei_is_static_reference(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) in [.identifier, .this_expression, .super] {
		return true
	}
	if t.typ(node) != .member_expression {
		return false
	}
	property := t.node(node, .property) or { return false }
	// isStaticMemberProperty
	is_static := if t.flag(node, .computed) or { false } {
		(t.typ(property) == .literal && !un_is_regex_literal(t, property))
			|| un_static_string_value(t, property) != none
	} else {
		t.typ(property) in [.identifier, .private_identifier]
	}
	return is_static && upei_is_static_reference(t, t.node(node, .object) or { return false })
}

fn upei_is_negation(t &estree.EsTree, node int) bool {
	return t.typ(node) == .unary_expression && (t.string_of(node, .operator) or { '' }) == '!'
}

// upei_boolean_comparison ports getBooleanComparisonInfo: a boolean, maybe negated or in `Boolean(…)`.
fn (mut c Checker) upei_boolean_comparison(x &UnexitsContext, test int, mut types UnbTypeContext) !(UpeiComparison, bool) {
	t := x.t
	no := UpeiComparison{}
	mut node := un_unwrap_ts_expression(t, test)
	mut is_value := true
	for upei_is_negation(t, node) {
		is_value = !is_value
		node = un_unwrap_ts_expression(t, t.node(node, .argument) or { return no, false })
	}
	if t.typ(node) == .call_expression {
		callee := t.node(node, .callee) or { return no, false }
		arguments := t.list(node, .arguments) or { return no, false }
		if t.typ(callee) == .identifier && (t.string_of(callee, .name) or { '' }) == 'Boolean'
			&& arguments.len == 1 {
			ts := t.ts_node(callee) or { return no, false }
			if c.es_is_global_reference(x.root, ts) {
				node = un_unwrap_ts_expression(t, arguments[0])
			}
		}
	}
	if unuu_contains_optional_chain(t, node) || !upei_is_static_reference(t, node)
		|| !c.unb_is_boolean(t, node, mut types)! {
		return no, false
	}
	return UpeiComparison{
		discriminant: node
		keys:         {
			'boolean:${is_value}': true
		}
	}, true
}

// upei_comparison ports getComparisonInfo.
fn (mut c Checker) upei_comparison(x &UnexitsContext, test int, mut types UnbTypeContext) !(UpeiComparison, bool) {
	info, is_boolean := c.upei_boolean_comparison(x, test, mut types)!
	if is_boolean {
		return info, true
	}
	t := x.t
	no := UpeiComparison{}
	mut discriminant := -1
	mut keys := map[string]bool{}
	for comparison in unc_logical_equality_comparisons(t, test, '||', ['===']) {
		left := t.node(comparison, .left) or { return no, false }
		right := t.node(comparison, .right) or { return no, false }
		left_key := upei_literal_key(t, left) or { '' }
		right_key := upei_literal_key(t, right) or { '' }
		if (left_key == '') == (right_key == '') {
			return no, false
		}
		candidate := if left_key != '' { right } else { left }
		if unuu_contains_optional_chain(t, candidate) || !upei_is_static_reference(t, candidate)
			|| (discriminant >= 0 && !c.unb_is_same_reference(t, discriminant, candidate)) {
			return no, false
		}
		if discriminant < 0 {
			discriminant = candidate
		}
		keys[if left_key != '' { left_key } else { right_key }] = true
	}
	return UpeiComparison{discriminant, keys}, discriminant >= 0
}

// upei_chain ports getIfStatementChain: the `if`s of the chain, none of them if it ends with an `else`.
fn upei_chain(t &estree.EsTree, from int) []int {
	mut chain := [from]
	mut node := from
	for {
		alternate := t.node(node, .alternate) or { return chain }
		if t.typ(alternate) != .if_statement {
			return []
		}
		node = alternate
		chain << node
	}
	return chain
}

// upei_chain_comparison ports getChainComparisonInfo.
fn (mut c Checker) upei_chain_comparison(x &UnexitsContext, chain []int, mut types UnbTypeContext) !(UpeiComparison, bool) {
	mut discriminant := -1
	mut keys := map[string]bool{}
	for statement in chain {
		info, found := c.upei_comparison(x, unexits_test(x.t, statement), mut types)!
		if !found || (discriminant >= 0
			&& !c.unb_is_same_reference(x.t, discriminant, info.discriminant)) {
			return UpeiComparison{}, false
		}
		if discriminant < 0 {
			discriminant = info.discriminant
		}
		for key, _ in info.keys {
			keys[key] = true
		}
	}
	return UpeiComparison{discriminant, keys}, true
}

// upei_reference_prefixes ports getReferencePrefixes: `a.b.c`, `a.b` and `a`.
fn upei_reference_prefixes(t &estree.EsTree, from int) []int {
	mut node := un_unwrap_ts_expression(t, from)
	mut prefixes := [node]
	for t.typ(node) == .member_expression {
		node = un_unwrap_ts_expression(t, t.node(node, .object) or { break })
		prefixes << node
	}
	return prefixes
}

// upei_mutation_targets ports getMutationTargets.
fn upei_mutation_targets(t &estree.EsTree, node int) []int {
	match t.typ(node) {
		.assignment_expression {
			return [t.node(node, .left) or { return [] }]
		}
		.update_expression {
			return [t.node(node, .argument) or { return [] }]
		}
		.unary_expression {
			if (t.string_of(node, .operator) or { '' }) == 'delete' {
				return [t.node(node, .argument) or { return [] }]
			}
		}
		.variable_declaration {
			if (t.string_of(node, .kind) or { '' }) == 'var' {
				mut out := []int{}
				for declarator in t.list(node, .declarations) or { []int{} } {
					out << t.node(declarator, .id) or { continue }
				}
				return out
			}
		}
		.for_in_statement, .for_of_statement {
			left := t.node(node, .left) or { return [] }
			if t.typ(left) != .variable_declaration {
				return [left]
			}
		}
		else {}
	}
	return []
}

// upei_mutates ports hasDirectDiscriminantMutation: the node, functions excluded, writes one of the
// references.
fn (mut c Checker) upei_mutates(t &estree.EsTree, node int, references []int) bool {
	if unb_is_function(t, node) {
		return false
	}
	for target in upei_mutation_targets(t, node) {
		for assigned in unc_assignment_targets(t, target) {
			for reference in references {
				if c.unb_is_same_reference(t, assigned, reference) {
					return true
				}
			}
		}
	}
	for child in t.children(node) {
		if c.upei_mutates(t, child, references) {
			return true
		}
	}
	return false
}

// upei_ends_with_dangling_if ports endsWithDanglingIf: an `else` after the statement would be of an
// `if` in it.
fn upei_ends_with_dangling_if(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.if_statement {
			upei_ends_with_dangling_if(t, t.node(node, .alternate) or { return true })
		}
		.for_statement, .for_in_statement, .for_of_statement, .while_statement, .labeled_statement,
		.with_statement {
			upei_ends_with_dangling_if(t, t.node(node, .body) or { return false })
		}
		else {
			false
		}
	}
}

// upei_problem ports getProblem; false for none.
fn (mut c Checker) upei_problem(mut x UnexitsContext, previous_statement int, statement int, mut types UnbTypeContext) !(Finding, bool) {
	t := x.t
	previous_chain := upei_chain(t, previous_statement)
	chain := upei_chain(t, statement)
	if previous_chain.len == 0 || chain.len == 0 {
		return Finding{}, false
	}
	consequents := previous_chain.map(t.node(it, .consequent) or { -1 })
	for consequent in consequents {
		if consequent < 0 || c.unexits_branch_always_exits(mut x, consequent) {
			return Finding{}, false
		}
	}
	previous, found_previous := c.upei_chain_comparison(x, previous_chain, mut types)!
	if !found_previous {
		return Finding{}, false
	}
	current, found_current := c.upei_chain_comparison(x, chain, mut types)!
	if !found_current || !c.unb_is_same_reference(t, previous.discriminant, current.discriminant) {
		return Finding{}, false
	}
	for key, _ in previous.keys {
		if key in current.keys {
			return Finding{}, false
		}
	}
	references := upei_reference_prefixes(t, previous.discriminant)
	for consequent in consequents {
		if c.upei_mutates(t, consequent, references) {
			return Finding{}, false
		}
	}
	at := c.es_tree_position(t, statement)
	if upei_ends_with_dangling_if(t, consequents.last()) {
		return Finding{
			stmt:       at
			message_id: 'prefer-else-if'
		}, true
	}
	fix := fix_insert_at(t.nodes[statement].start, 'else ')
	// canAutofix
	effects := UnSideEffect{
		consider_getters:                  true
		consider_implicit_type_conversion: true
	}
	if t.typ(un_unwrap_ts_expression(t, previous.discriminant)) == .identifier
		&& !consequents.any(un_has_side_effect(t, it, effects))
		&& !chain.any(un_has_side_effect(t, unexits_test(t, it), effects)) {
		return Finding{
			stmt:       at
			message_id: 'prefer-else-if'
			has_fix:    true
			fix:        fix
		}, true
	}
	return Finding{
		stmt:        at
		message_id:  'prefer-else-if'
		suggestions: [
			Suggestion{
				message_id: 'suggestion'
				fix:        fix
			},
		]
	}, true
}
