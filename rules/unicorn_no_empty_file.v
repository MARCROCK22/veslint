module rules

import estree
import json2
import time

// Port of the `unicorn/no-empty-file` rule of eslint-plugin-unicorn 81.0.2, with its option
// (`allowComments`), for JavaScript and for CSS. The listeners for HTML, JSON, Markdown, YAML and TOML have
// no use here.

const unnef_messages = {
	'no-empty-file': 'Empty files are not allowed.'
}

fn unnef_options(options []json2.Any) !bool {
	o := option_object(unicorn_no_empty_file, options, ['allowComments'])!
	return o.bool_value('allowComments')!
}

// unnef_check_options is unnef_options for check_options.
fn unnef_check_options(options []json2.Any) !bool {
	unnef_options(options)!
	return true
}

// unnef_is_empty ports isEmpty: isEmptyNode(node, isDirective).
fn unnef_is_empty(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.block_statement { (t.list(node, .body) or { []int{} }).all(unnef_is_empty(t, it)) }
		.empty_statement { true }
		else { unc_is_directive(t, node) }
	}
}

// unnef_is_triple_slash_directive ports isTripleSlashDirective:
// /^\/\s*<(?:reference|amd-dependency|amd-module)\s.*?\/>/iv on the value of a line comment.
fn (c &Checker) unnef_is_triple_slash_directive(comment SourceToken) bool {
	if comment.kind != .line_comment {
		return false
	}
	value := c.unb_comment_value(comment)
	if !value.starts_with('/') {
		return false
	}
	rest := uncomments_trim_start(value[1..])
	if !rest.starts_with('<') {
		return false
	}
	lower := rest[1..].to_lower_ascii()
	for name in ['reference', 'amd-dependency', 'amd-module'] {
		if lower.starts_with(name) {
			after := lower[name.len..]
			space, len := uncomments_char_at(after, 0)
			return len > 0 && is_js_space(space) && after[len..].contains('/>')
		}
	}
	return false
}

fn (mut c Checker) unnef_problem(comments []SourceToken, t &estree.EsTree) Finding {
	// ESLint's first directive, so that disables apply consistently.
	for comment in comments {
		if c.unb_is_disable_or_enable_directive(comment) {
			return c.uncomments_finding(comment, 'no-empty-file', map[string]string{})
		}
	}
	return Finding{
		stmt:       if c.is_svelte() {
			c.position_range(0, c.svelte.doc.src.len)
		} else {
			c.es_tree_position(t, t.root)
		}
		message_id: 'no-empty-file'
	}
}

fn (mut c Checker) lint_unicorn_no_empty_file(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	allow_comments := unnef_options(c.rule_options(unicorn_no_empty_file))!
	t := c.es_tree(root, abs_path) or { return findings }
	stats.checked++
	// A .vue file with a <template> is not empty. The Program of a .svelte file has a node for each
	// <script>, element and text of the file.
	if (c.is_vue() && c.vue.doc.template_body >= 0)
		|| (c.is_svelte() && c.svelte.doc.nodes[0].children.len > 0) {
		return findings
	}
	body := t.list(t.root, .body) or { []int{} }
	if body.any(!unnef_is_empty(t, it)) {
		return findings
	}
	comments := c.file_comments(root)
	tokens := c.un_tokens(t).tokens
	// A parser that does not understand the file gives a Program without tokens or comments: a .vue file
	// without a <script>.
	if tokens.len == 0 && comments.len == 0 && js_trim(c.file_text()) != '' {
		return findings
	}
	// TypeScript only reads triple-slash directives from comments before the first statement.
	first := if body.len > 0 { t.nodes[body[0]].start } else { c.src.len }
	if comments.any(it.end <= first && c.unnef_is_triple_slash_directive(it)) {
		return findings
	}
	if allow_comments && tokens.len == 0
		&& comments.any(!c.unb_is_disable_or_enable_directive(it))
		&& comments.all(it.kind != .shebang_comment) {
		return findings
	}
	findings << c.unnef_problem(comments, t)
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncss_no_empty_file is the rule on a .css file.
fn (mut f CssFile) uncss_no_empty_file() ! {
	allow_comments := unnef_options(f.options)!
	if f.root.children.len > 0
		|| (allow_comments && f.uncss_comments().any(!f.uncss_is_directive(it))) {
		return
	}
	finding := Finding{
		message_id: 'no-empty-file'
	}
	f.uncss_on_root()
	if f.directives.len > 0 {
		f.report_range(f.directives[0].start, f.directives[0].end, finding)
	} else {
		f.report_node(f.root, finding)
	}
}
