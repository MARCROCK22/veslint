module rules

import estree
import json2
import time

// Port of the `complexity` rule of ESLint 10.17.0, on the code path events of the codepath module:
// the cyclomatic complexity of each function, class field initializer and class static block.

const cplx_messages = {
	'complex': '{{name}} has a complexity of {{complexity}}. Maximum allowed is {{max}}.'
}

struct CplxOptions {
	limit    CliLimit
	modified bool // variant: "modified": a switch counts as one, whatever its cases
}

fn cplx_options(options []json2.Any) !CplxOptions {
	limit, o := cli_limit(core_complexity, options, ['maximum', 'max', 'variant'], 20)!
	return CplxOptions{
		limit:    limit
		modified: o.string_value('variant', ['classic', 'modified'])! == 'modified'
	}
}

fn (mut c Checker) lint_complexity(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := cplx_options(c.rule_options(core_complexity))!
	mut findings := []Finding{}
	an := c.code_path_analysis(root, abs_path) or { return findings }
	t := c.es_tree(root, abs_path) or { return findings }
	// The complexity of each code path that is open.
	mut counts := []int{}
	for ev in an.events {
		match ev.kind {
			.code_path_start {
				counts << 1
			}
			.enter_node {
				if counts.len > 0 && cplx_increases(t, ev.node, opts.modified) {
					counts[counts.len - 1]++
				}
			}
			.code_path_end {
				count := counts.pop()
				origin := an.code_paths[ev.code_path].origin
				if origin == .program {
					continue
				}
				stats.checked++
				if !opts.limit.exceeded_by(count) {
					continue
				}
				findings << Finding{
					stmt:       match origin {
						.class_field_initializer { c.es_tree_position(t, ev.node) }
						.class_static_block { c.cli_first_token(t, ev.node) }
						else { c.es_tree_function_head(t, ev.node) }
					}
					message_id: 'complex'
					data:       {
						'name':       match origin {
							.class_field_initializer { 'Class field initializer' }
							.class_static_block { 'Class static block' }
							else { c.cli_function_name(t, ev.node) }
						}
						'complexity': count.str()
						'max':        opts.limit.text()
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cplx_increases: the node adds a path to the code path it is in.
fn cplx_increases(t &estree.EsTree, node int, modified bool) bool {
	return match t.typ(node) {
		.catch_clause, .conditional_expression, .logical_expression, .for_statement,
		.for_in_statement, .for_of_statement, .if_statement, .while_statement, .do_while_statement,
		.assignment_pattern {
			true
		}
		// Not the `default`.
		.switch_case {
			!modified && t.node(node, .test) != none
		}
		.switch_statement {
			modified
		}
		.assignment_expression {
			(t.string_of(node, .operator) or { '' }) in ['&&=', '||=', '??=']
		}
		.member_expression, .call_expression {
			t.flag(node, .optional) or { false }
		}
		else {
			false
		}
	}
}
