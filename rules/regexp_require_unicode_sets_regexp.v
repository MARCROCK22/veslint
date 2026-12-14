module rules

import refa
import regexpp
import time

// Port of the `regexp/require-unicode-sets-regexp` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its fix: a regular expression without the `v` flag.

const regexp_require_unicode_sets_regexp_messages = {
	'require': "Use the 'v' flag."
}

fn (mut c Checker) lint_regexp_require_unicode_sets_regexp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		if !re.has_flags_string || re.flags.unicode_sets {
			continue
		}
		report := c.rx_flags_report(t, re.regexp_node, re.flags_node, 'require', {})
		if re.flags.unicode && c.rxrus_is_compatible(&re) {
			findings << rx_with_fix(report, c.rx_fix_replace_flags(t, &re, re.flags_string.replace('u',
				'') + 'v', true))
		} else {
			findings << report
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxrus_is_compatible ports isCompatible: the pattern has the same meaning with the `v` flag.
fn (mut c Checker) rxrus_is_compatible(re &RxRegExp) bool {
	ast := &re.ast
	a := c.rx_analysis(re)
	flags := refa.Flags{
		...re.flags.refa_flags()
		unicode:      false
		unicode_sets: true
	}
	for event in ast.visit_events() {
		i := event.node
		if !event.enter || ast.nodes[i].kind != .character_class {
			continue
		}
		with_v := c.rx_analysis_of_changed(ast, flags, i, fn (mut n regexpp.Node) {
			n.unicode_sets = true
		})
		if !a.to_unicode_set(i).equals(with_v.to_unicode_set(i))
			|| rx_has_reserved_double_punctuator(rx_raw(ast, i)) {
			return false
		}
	}
	regexpp.parse_pattern(re.source.value, 0, re.source.value.len, regexpp.PatternFlags{
		unicode_sets: true
	}, regexpp.Options{}) or { return false }
	return true
}
