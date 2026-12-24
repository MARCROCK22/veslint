module rules

import estree
import time
import x.json2

// Port of the `@stylistic/lines-around-comment` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`beforeBlockComment`, `afterBlockComment`, `beforeLineComment`, `afterLineComment`,
// `afterHashbangComment`, the `allow…Start` and `allow…End` of blocks, classes, objects, arrays,
// interfaces, types, enums and modules, `ignorePattern` and `applyDefaultIgnorePatterns`) and its
// fixes.

const slac_messages = {
	'after':  'Expected line after comment.'
	'before': 'Expected line before comment.'
}

// The targets of the allow options but `Block`, whose exception is for `Class`.
const slac_targets = ['Class', 'Object', 'Array', 'Interface', 'Type', 'Enum', 'Module']

struct SlacOptions {
	before_block   bool
	after_block    bool
	before_line    bool
	after_line     bool
	after_hashbang bool
	apply_defaults bool
	ignore_pattern SlayPattern
	flags          map[string]json2.Any
}

fn (o SlacOptions) flag(name string) ?bool {
	return sty_option_bool(o.flags, name)
}

fn slac_options(given []json2.Any) !SlacOptions {
	options := sty_options(given, decoded_default_options(stylistic_lines_around_comment))
	object := sty_option_object(options, 0)
	return SlacOptions{
		before_block:   sty_option_bool(object, 'beforeBlockComment') or { false }
		after_block:    sty_option_bool(object, 'afterBlockComment') or { false }
		before_line:    sty_option_bool(object, 'beforeLineComment') or { false }
		after_line:     sty_option_bool(object, 'afterLineComment') or { false }
		after_hashbang: sty_option_bool(object, 'afterHashbangComment') or { false }
		apply_defaults: sty_option_bool(object, 'applyDefaultIgnorePatterns') or { true }
		ignore_pattern: slay_pattern(object, 'ignorePattern')!
		flags:          object
	}
}

// slac_node_types is ALLOW_NODE_TYPES.
fn slac_node_types(target string) []estree.NodeType {
	return match target {
		'Block' {
			[estree.NodeType.class_body, .block_statement, .static_block, .switch_case,
				.switch_statement]
		}
		'Class' { [estree.NodeType.class_body] }
		'Object' { [estree.NodeType.object_expression, .object_pattern] }
		'Array' { [estree.NodeType.array_expression, .array_pattern] }
		'Interface' { [estree.NodeType.ts_interface_body] }
		'Type' { [estree.NodeType.ts_type_literal] }
		'Enum' { [estree.NodeType.ts_enum_body, .ts_enum_declaration] }
		else { [estree.NodeType.ts_module_block] }
	}
}

struct SlacCtx {
	c       &Checker
	t       &estree.EsTree
	tokens  &SourceTokens
	options SlacOptions
	// The lines with the start or the end of a comment and the empty ones.
	skipped    map[int]bool
	line_count int
}

fn (mut c Checker) lint_stylistic_lines_around_comment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := slac_options(c.rule_options(stylistic_lines_around_comment))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	if tokens.comments.len == 0 {
		return findings
	}
	src := c.file_text()
	lines := slay_lines(src)
	mut skipped := map[int]bool{}
	for i, line in lines {
		if slay_is_white_spaces(src[line.start..line.end]) {
			skipped[i + 1] = true
		}
	}
	for comment in tokens.comments {
		skipped[slay_line(t, comment.start)] = true
		skipped[slay_line(t, comment.end)] = true
	}
	x := SlacCtx{
		c:          c
		t:          t
		tokens:     tokens
		options:    options
		skipped:    skipped
		line_count: lines.len
	}
	for comment in tokens.comments {
		mut before := false
		mut after := options.after_hashbang
		if comment.kind == .line_comment {
			before = options.before_line
			after = options.after_line
		} else if comment.kind == .block_comment {
			before = options.before_block
			after = options.after_block
		}
		if before || after {
			stats.checked++
			x.check(comment, before, after, mut findings)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// code_around ports codeAroundComment: code before the comment on its line, or after it.
fn (x &SlacCtx) code_around(comment SourceToken) bool {
	if before := x.tokens.before(comment.start, false) {
		if sty_same_line(x.t, before, comment) {
			return true
		}
	}
	if after := x.tokens.after(comment.end, false) {
		if sty_same_line(x.t, comment, after) {
			return true
		}
	}
	return false
}

// parent_of ports getParentNodeOfToken, -1 for null: the comment is in a StaticBlock only inside its
// braces.
fn (x &SlacCtx) parent_of(comment SourceToken) int {
	node := sty_node_by_range_index(x.t, comment.start)
	if node >= 0 && x.t.typ(node) == .static_block {
		brace := un_first_token(x.t, x.tokens, node, 1) or { return -1 }
		return if comment.start >= brace.start { node } else { -1 }
	}
	return node
}

// at_boundary ports isCommentAtBoundary: isCommentAtParentStart or isCommentAtParentEnd.
fn (x &SlacCtx) at_boundary(comment SourceToken, parent int, target string, at_start bool) bool {
	if parent < 0 || x.t.typ(parent) !in slac_node_types(target) {
		return false
	}
	if !at_start {
		return slay_line(x.t, x.t.nodes[parent].end) - slay_line(x.t, comment.end) == 1
	}
	mut start := x.t.nodes[parent].start
	match x.t.typ(parent) {
		.static_block {
			start = (un_first_token(x.t, x.tokens, parent, 1) or { return false }).start
		}
		.switch_statement {
			discriminant := x.t.node(parent, .discriminant) or { return false }
			brace := x.c.un_token_after_punctuator(x.tokens, x.t.nodes[discriminant].end, '{') or {
				return false
			}
			start = brace.start
		}
		else {}
	}
	return slay_line(x.t, comment.start) - slay_line(x.t, start) == 1
}

// exception_allowed ports isExceptionAllowed.
fn (x &SlacCtx) exception_allowed(comment SourceToken, parent int, at_start bool) bool {
	boundary := if at_start { 'Start' } else { 'End' }
	if x.options.flag('allowBlock${boundary}') or { false } {
		class_refused := !(x.options.flag('allowClass${boundary}') or { true })
		if x.at_boundary(comment, parent, 'Block', at_start)
			&& !(class_refused && x.at_boundary(comment, parent, 'Class', at_start)) {
			return true
		}
	}
	for target in slac_targets {
		if x.options.flag('allow${target}${boundary}') or { false } {
			if x.at_boundary(comment, parent, target, at_start) {
				return true
			}
		}
	}
	return false
}

// check ports checkForEmptyLine.
fn (x &SlacCtx) check(comment SourceToken, want_before bool, want_after bool, mut findings []Finding) ! {
	value := x.c.slay_token_value(comment)
	if x.options.apply_defaults && slay_is_directive_comment(value) {
		return
	}
	if x.options.ignore_pattern.test(value)! {
		return
	}
	start_line := slay_line(x.t, comment.start)
	previous_line := start_line - 1
	next_line := slay_line(x.t, comment.end) + 1
	// Not at the top nor at the bottom of the file, and not on a line with code.
	before := want_before && previous_line >= 1
	after := want_after && next_line < x.line_count + 1
	if x.code_around(comment) {
		return
	}
	parent := x.parent_of(comment)
	if before && previous_line !in x.skipped && !x.exception_allowed(comment, parent, true) {
		beside := if previous := x.tokens.before(comment.start, true) {
			previous.is_comment() && sty_same_line(x.t, previous, comment)
		} else {
			false
		}
		if !beside {
			line_start := x.t.line_starts[start_line - 1]
			findings << x.c.slay_finding(comment.start, comment.end, 'before', fix_insert_at(line_start,
				'\n'))
		}
	}
	if after && next_line !in x.skipped && !x.exception_allowed(comment, parent, false) {
		beside := if next := x.tokens.after(comment.end, true) {
			next.is_comment() && sty_same_line(x.t, comment, next)
		} else {
			false
		}
		if !beside {
			findings << x.c.slay_finding(comment.start, comment.end, 'after', fix_insert_at(comment.end,
				'\n'))
		}
	}
}
