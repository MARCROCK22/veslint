module rules

// `unicorn/prefer-json-parse-buffer` of eslint-plugin-unicorn 81.0.2: a deprecated rule, "Renamed
// to `unicorn/consistent-json-file-read`." (create-plugin.js, rules/utils/create-deprecated-rules.js),
// which reports nothing (`create: () => ({})`).

const upjpb_messages = map[string]string{}

fn (mut c Checker) lint_unicorn_prefer_json_parse_buffer(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return []Finding{}
}
