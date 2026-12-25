module rules

// The rules of @eslint-community/eslint-plugin-eslint-comments 4.8.1 on a .css file. They read it with
// what CSSSourceCode has: its directives (getDisableDirectives), its configuration comments
// (getInlineConfigNodes) and its comments; the reports are made while ESLint creates the rule, and the
// columns count from 1.

// uncss_ec_comments are the comments of the file; their columns count from 1.
fn (f &CssFile) uncss_ec_comments() []EcComment {
	mut out := []EcComment{cap: f.comments.len}
	for comment in f.comments {
		start := f.locator.place(comment.start)
		end := f.locator.place(comment.end)
		out << EcComment{
			start:      comment.start
			end:        comment.end
			value:      comment.value
			line:       start.line
			column:     start.column
			end_line:   end.line
			end_column: end.column
		}
	}
	return out
}

fn (f &CssFile) uncss_ec_area() EcDisabledArea {
	return uncss_ec_disabled_area(f.uncss_ec_comments())
}

// uncss_ec_directives ports getAllDirectiveComments: with `additional` directives, the plugin reads
// every comment (getAllDirectiveCommentsFromAllComments); without them, it takes ESLint's directives and
// then the other configuration comments that touch none of them
// (getAllDirectiveCommentsFromInlineConfigNodes), which it does not mark as ESLint's.
fn (f &CssFile) uncss_ec_directives(additional []string) []EcDirective {
	comments := f.uncss_ec_comments()
	if additional.len > 0 {
		return uncss_ec_directive_comments(comments, additional)
	}
	mut out := []EcDirective{}
	for comment in comments {
		if !f.directives.any(it.start == comment.start) {
			continue
		}
		label, value, justification := parse_directive(comment.value) or { continue }
		out << EcDirective{
			kind:        label
			value:       value
			description: justification
			eslint:      true
			comment:     comment
		}
	}
	directives := out.len
	for comment in comments {
		if out[..directives].any(it.comment.start <= comment.end && comment.start <= it.comment.end) {
			continue
		}
		parsed := ec_parse_directive_text(comment.value, []) or { continue }
		// Of the configuration comments (INLINE_CONFIG), only `eslint` is left. One without its end
		// keeps its `/*` in what the plugin reads.
		if parsed.kind != 'eslint' || !f.src[comment.start..comment.end].ends_with('*/') {
			continue
		}
		out << EcDirective{
			...parsed
			eslint:  false
			comment: comment
		}
	}
	return out
}

fn (mut f CssFile) uncss_ec_add(findings []Finding) {
	f.uncss_created()
	for finding in findings {
		f.uncss_add_loc(finding)
	}
}

fn (mut f CssFile) uncss_disable_enable_pair() ! {
	// The tree of a .css file has no tokens: with `allowWholeFile`, the rule does nothing.
	if !ec_dep_options(f.options)! {
		f.uncss_ec_add(uncss_ec_pair_findings(f.uncss_ec_area(), false, EcPos{}))
	}
}

fn (mut f CssFile) uncss_no_aggregating_enable() {
	f.uncss_ec_add(uncss_ec_aggregating_findings(f.uncss_ec_area()))
}

fn (mut f CssFile) uncss_no_duplicate_disable() {
	f.uncss_ec_add(uncss_ec_duplicate_findings(f.uncss_ec_area()))
}

fn (mut f CssFile) uncss_no_restricted_disable() ! {
	patterns := ec_nrd_options(f.options)!
	if patterns.len > 0 {
		f.uncss_ec_add(uncss_ec_restricted_findings(f.uncss_ec_area(), patterns)!)
	}
}

fn (mut f CssFile) uncss_no_unlimited_disable() {
	f.uncss_ec_add(uncss_ec_unlimited_findings(f.uncss_ec_directives([])))
}

fn (mut f CssFile) uncss_no_unused_enable() {
	f.uncss_ec_add(uncss_ec_unused_findings(f.uncss_ec_area()))
}

fn (mut f CssFile) uncss_no_use() ! {
	o := ec_nu_options(f.options)!
	f.uncss_ec_add(uncss_ec_use_findings(f.uncss_ec_directives(o.additional), o))
}

fn (mut f CssFile) uncss_require_description() ! {
	o := ec_rd_options(f.options)!
	f.uncss_ec_add(uncss_ec_description_findings(f.uncss_ec_directives(o.additional), o))
}
