module rules

import regexp_ast
import time

// Port of the `regexp/no-optional-assertion` rule of eslint-plugin-regexp 3.3.3 (it has no options): an
// assertion inside a quantifier that can match zero times, with nothing else that consumes
// characters beside it.

const regexp_no_optional_assertion_messages = {
	'optionalAssertion': "This assertion effectively optional and does not change the pattern. Either remove the assertion or change the parent quantifier '{{quantifier}}'."
}

fn (mut c Checker) lint_regexp_no_optional_assertion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		mut stack := []int{}
		for event in ast.visit_events() {
			i := event.node
			n := ast.nodes[i]
			if n.kind == .quantifier && n.min == 0 {
				if event.enter {
					stack << i
				} else {
					stack.pop()
				}
			} else if event.enter && n.kind == .assertion && stack.len > 0 {
				q := stack.last()
				if rxnoa_is_optional(a, i, q) {
					findings << c.rx_report(t, &re, rx_node_range(ast, i), 'optionalAssertion', {
						'quantifier': ast.slice(ast.nodes[ast.nodes[q].element].end, ast.nodes[q].end)
					})
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnoa_is_optional ports isOptional: between the assertion and the quantifier nothing else consumes
// characters.
fn rxnoa_is_optional(a &regexp_ast.Analysis, assertion int, quantifier int) bool {
	mut element := assertion
	for a.parent(element) != quantifier {
		parent := a.parent(element)
		p := a.node(parent)
		if p.kind == .alternative {
			if p.elements.any(it != element && !a.is_zero_length(it)) {
				return false
			}
			element = p.parent
		} else {
			if p.max > 1 && !a.is_zero_length(parent) {
				return false
			}
			element = parent
		}
	}
	return true
}
