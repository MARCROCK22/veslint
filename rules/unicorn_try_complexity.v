module rules

import estree
import json2
import time

// Port of the `unicorn/try-complexity` rule of eslint-plugin-unicorn 81.0.2, with its option `max`.

const utryc_messages = {
	'try-complexity': 'Try block has a complexity of {{complexity}}. Maximum allowed is {{max}}.'
}

fn utryc_options(options []json2.Any) !int {
	return unfunctions_integer_option(unicorn_try_complexity, options, 'max', 1, 1)!
}

fn (mut c Checker) lint_unicorn_try_complexity(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	max := utryc_options(c.rule_options(unicorn_try_complexity))!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .try_statement {
			continue
		}
		stats.checked++
		complexity := 1 + utryc_count(t, t.node(node, .block) or { continue })
		if complexity > max {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'try-complexity'
				data:       {
					'complexity': complexity.str()
					'max':        max.str()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// utryc_count counts the nodes under this one that increase the complexity and run with it: those of
// a function and of the initializer of a field that is not static run on their own
// (getExecutionContext).
fn utryc_count(t &estree.EsTree, node int) int {
	mut count := 0
	own_value := if t.typ(node) in [.accessor_property, .property_definition]
		&& !(t.flag(node, .static_) or { false }) {
		t.node(node, .value) or { -1 }
	} else {
		-1
	}
	for child in t.children(node) {
		if child == own_value || unb_is_function(t, child) {
			continue
		}
		if utryc_increases(t, child) {
			count++
		}
		count += utryc_count(t, child)
	}
	return count
}

// utryc_increases ports increasesComplexity, with the list of node types its listener has.
fn utryc_increases(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.assignment_expression {
			(t.string_of(node, .operator) or { '' }) in ['&&=', '||=', '??=']
		}
		.call_expression, .member_expression {
			t.flag(node, .optional) or { false }
		}
		.switch_case {
			t.node(node, .test) != none
		}
		.assignment_pattern, .catch_clause, .conditional_expression, .do_while_statement,
		.for_in_statement, .for_of_statement, .for_statement, .if_statement, .logical_expression,
		.while_statement {
			true
		}
		else {
			false
		}
	}
}
