module rules

import json2
import time

// Port of the `unicorn/id-match` rule of eslint-plugin-unicorn 81.0.2: the `id-match` rule of ESLint
// 10.17.0 (id_match.v) with the `checkNamedSpecifiers` option.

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
