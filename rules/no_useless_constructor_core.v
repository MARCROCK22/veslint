module rules

// Port of the `no-useless-constructor` rule of ESLint 10.17.0 (it has no options), with its suggestion:
// typescript-eslint's rule of the same name (no_useless_constructor.v) asks before the same things this
// one asks again, so both report the same.
fn (mut c Checker) lint_core_no_useless_constructor(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.lint_no_useless_constructor(root, abs_path, mut stats)
}
