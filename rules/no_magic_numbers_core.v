module rules

import json2
import time

// Port of the `no-magic-numbers` rule of ESLint 10.17.0, with its options. typescript-eslint's rule of the
// same name (no_magic_numbers.v) ends in the listener of this one, which is there: nmag_core_literal.

fn cenmag_options(options []json2.Any) !NmagOptions {
	return nmag_options_of(core_no_magic_numbers, options)
}

fn (mut c Checker) lint_core_no_magic_numbers(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cenmag_options(c.rule_options(core_no_magic_numbers))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		value := nmag_literal_value(t, node) or { continue }
		stats.checked++
		if finding := c.nmag_core_literal(t, node, value, ceu_text(t, node, .raw), o) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
