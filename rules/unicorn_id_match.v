module rules

import json2
import time

// Port of the `unicorn/id-match` rule of eslint-plugin-unicorn 81.0.2: the `id-match` rule of ESLint
// 10.17.0 (id_match.v) with the `checkNamedSpecifiers` option, and the names of CSS.

fn unidm_options(options []json2.Any) !IdmOptions {
	return idm_options(unicorn_id_match, options)
}

fn (mut c Checker) lint_unicorn_id_match(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := unidm_options(c.rule_options(unicorn_id_match))!
	findings := c.idm_lint(root, abs_path, o, mut stats)!
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncss_id_match is the rule on a .css file.
fn (mut f CssFile) uncss_id_match() ! {
	mut c := f.checker
	o := unidm_options(f.options)!
	pattern := [c.unc_regexp(o.pattern, 'u')!]
	for name in f.uncss_names() {
		tested := if name.is_dashed { name.name.trim_string_left('--') } else { name.name }
		if !unc_matches_any_regexp(tested, pattern) {
			f.at(name.step, name.selector)
			f.uncss_report_indexes(name.start, name.end, Finding{
				message_id: 'notMatch'
				data:       {
					'name':    name.name
					'pattern': o.pattern
				}
			})
		}
	}
}
