module rules

// `unicorn/better-regex` of eslint-plugin-unicorn 81.0.2: a deprecated rule, "Removed. Prefer
// `eslint-plugin-regexp`" (create-plugin.js, rules/utils/create-deprecated-rules.js), which reports
// nothing (`create: () => ({})`).

const ubr_messages = map[string]string{}

fn (mut c Checker) lint_unicorn_better_regex(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return []Finding{}
}
