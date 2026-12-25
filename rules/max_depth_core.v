module rules

import estree
import json2
import time

// Port of the `max-depth` rule of ESLint 10.17.0.

const mxd_messages = {
	'tooDeeply': 'Blocks are nested too deeply ({{depth}}). Maximum allowed is {{maxDepth}}.'
}

fn mxd_options(options []json2.Any) !CliLimit {
	limit, _ := cli_limit(core_max_depth, options, ['maximum', 'max'], 4)!
	return limit
}

fn (mut c Checker) lint_core_max_depth(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	limit := mxd_options(c.rule_options(core_max_depth))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	// How many blocks are open in each function (the Program and static blocks too).
	mut depths := []int{}
	for step in t.steps() {
		node := step.node
		if t.typ(node) in [.program, .static_block] || cli_is_function(t, node) {
			if step.leave {
				depths.pop()
			} else {
				depths << 0
			}
			continue
		}
		if !mxd_is_block(t, node) {
			continue
		}
		if step.leave {
			depths[depths.len - 1]--
			continue
		}
		stats.checked++
		depths[depths.len - 1]++
		depth := depths.last()
		if limit.exceeded_by(depth) {
			findings << Finding{
				stmt:       c.cli_first_token(t, node)
				message_id: 'tooDeeply'
				data:       {
					'depth':    depth.str()
					'maxDepth': limit.text()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// mxd_is_block: a statement that counts as a level, which an `else if` is not.
fn mxd_is_block(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.if_statement {
			parent := t.nodes[node].parent
			!(un_is_type(t, parent, .if_statement) && (t.node(parent, .alternate) or { -1 }) == node)
		}
		.switch_statement, .try_statement, .do_while_statement, .while_statement, .with_statement,
		.for_statement, .for_in_statement, .for_of_statement {
			true
		}
		else {
			false
		}
	}
}
