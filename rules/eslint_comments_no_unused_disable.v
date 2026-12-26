module rules

// Port of the `@eslint-community/eslint-comments/no-unused-disable` rule of
// @eslint-community/eslint-plugin-eslint-comments 4.8.1, which reports nothing with ESLint 10.17.0. Its
// `create` returns no listeners: the plugin changes Linter#_verifyWithoutProcessors when it loads
// (lib/utils/patch.js), to turn on `reportUnusedDisableDirectives` and give its problems the name of the
// rule, and only the linter of eslintrc called that method, which ESLint does not have since version 10. The
// tests of the rule are for ESLint 9.0.0 and older. ESLint reports the unused directives by itself
// (linterOptions.reportUnusedDisableDirectives), and so does veslint; what is left of the rule is that it
// exists: it takes no options, and the directives that name it are of a known rule.
fn (mut c Checker) lint_eslint_comments_no_unused_disable(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return []Finding{}
}
