module rules

import regexpp
import time

// Port of the `regexp/no-trivially-nested-assertion` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its fix: a lookaround whose only element is another assertion.

const regexp_no_trivially_nested_assertion_messages = {
	'unexpected': 'Unexpected trivially nested assertion.'
}

fn (mut c Checker) lint_regexp_no_trivially_nested_assertion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind != .assertion { continue }
			if ast.nodes[n.parent].kind == .quantifier || !a.is_lookaround(i) {
				continue
			}
			if n.alternatives.len != 1 || ast.nodes[n.alternatives[0]].elements.len != 1 {
				continue
			}
			nested := ast.nodes[n.alternatives[0]].elements[0]
			if ast.nodes[nested].kind != .assertion {
				continue
			}
			if n.negate && a.is_lookaround(nested) && ast.nodes[nested].negate
				&& a.contains_capturing_group(nested) {
				// Without both negations the group would capture.
				continue
			}
			replacement := if n.negate {
				rxtna_negated_raw(ast, nested) or { continue }
			} else {
				rx_raw(ast, nested)
			}
			range := rx_node_range(ast, i)
			findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {}), c.rx_fix_replace_node(t,
				&re, range, replacement))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxtna_negated_raw ports getNegatedRaw; none for `^` and `$`.
fn rxtna_negated_raw(ast &regexpp.Ast, assertion int) ?string {
	n := ast.nodes[assertion]
	sign := if n.negate { '=' } else { '!' }
	return match n.assertion_kind {
		.word {
			if n.negate { '\\b' } else { '\\B' }
		}
		.lookahead { '(?${sign}${ast.slice(n.start + 3, n.end)}' }
		.lookbehind { '(?<${sign}${ast.slice(n.start + 4, n.end)}' }
		else { none }
	}
}
