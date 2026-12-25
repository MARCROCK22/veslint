module rules

import jsregexp
import time

// Port of the `regexp/sort-flags` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix: the flags of a regular expression (also of one whose pattern is not known or not valid) that
// are not in alphabetical order.

const regexp_sort_flags_messages = {
	'sortFlags': "The flags '{{flags}}' should be in the order '{{sortedFlags}}'."
}

fn (mut c Checker) lint_regexp_sort_flags(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if !re.visited() {
			continue
		}
		stats.checked++
		if re.flags_string == '' || !re.owns_flags {
			continue
		}
		mut flags := jsregexp.runes_of_string(re.flags_string)
		flags.sort(a < b)
		sorted := jsregexp.string_of_runes(flags)
		if sorted == re.flags_string {
			continue
		}
		findings << rx_with_fix(c.rx_flags_report(t, re.regexp_node, re.flags_node, 'sortFlags',
			{
				'flags':       re.flags_string
				'sortedFlags': sorted
			}), c.rx_fix_replace_flags(t, &re, sorted, false))
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
