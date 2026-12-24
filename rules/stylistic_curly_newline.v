module rules

import estree
import time
import x.json2

// Port of the `@stylistic/curly-newline` rule of @stylistic/eslint-plugin 6.1.1, with its option
// (`"always"`, `"never"`, or `multiline`, `minElements` and `consistent`, for every block or per
// kind of block) and its fixes.

const sscn_messages = {
	'unexpectedLinebreakBeforeClosingBrace': 'Unexpected line break before this closing brace.'
	'unexpectedLinebreakAfterOpeningBrace':  'Unexpected line break after this opening brace.'
	'expectedLinebreakBeforeClosingBrace':   'Expected a line break before this closing brace.'
	'expectedLinebreakAfterOpeningBrace':    'Expected a line break after this opening brace.'
}

// The kinds of block with an option of their own (Specialization).
const sscn_specializations = ['IfStatementConsequent', 'IfStatementAlternative', 'DoWhileStatement',
	'ForInStatement', 'ForOfStatement', 'ForStatement', 'WhileStatement', 'SwitchStatement',
	'SwitchCase', 'TryStatementBlock', 'TryStatementHandler', 'TryStatementFinalizer',
	'BlockStatement', 'ArrowFunctionExpression', 'FunctionDeclaration', 'FunctionExpression',
	'Property', 'ClassBody', 'StaticBlock', 'WithStatement', 'TSModuleBlock']

// SscnStyle is a normalized option; min_elements is max_i32 for Infinity.
struct SscnStyle {
	multiline    bool
	min_elements int = max_i32
	consistent   bool
}

struct SscnOptions {
	base    SscnStyle
	special map[string]SscnStyle
}

fn (o SscnOptions) style(specialization string) SscnStyle {
	return o.special[specialization] or { o.base }
}

// sscn_style ports normalizeOptionValue.
fn sscn_style(value json2.Any) SscnStyle {
	if value is string {
		if value == 'always' {
			return SscnStyle{
				min_elements: 0
			}
		}
		if value == 'never' {
			return SscnStyle{}
		}
	}
	if value is map[string]json2.Any {
		return SscnStyle{
			consistent:   sty_option_bool(value, 'consistent') or { false }
			min_elements: sty_option_count(value['minElements'] or { json2.Any(json2.Null{}) })
			multiline:    sty_option_bool(value, 'multiline') or { false }
		}
	}
	return SscnStyle{
		consistent: true
	}
}

fn sscn_options(given []json2.Any) !SscnOptions {
	options := sty_options(given, [])
	object := sty_option_object(options, 0)
	mut special := map[string]SscnStyle{}
	for name in sscn_specializations {
		if value := object[name] {
			special[name] = sscn_style(value)
		}
	}
	return SscnOptions{
		base:    sscn_style(if options.len > 0 { options[0] } else { json2.Any(json2.Null{}) })
		special: special
	}
}

// sscn_specialization is the kind of a block the rule checks it as, '' for a node it does not check.
fn sscn_specialization(t &estree.EsTree, node int) string {
	typ := t.typ(node)
	if typ in [.switch_statement, .class_body, .static_block, .ts_module_block] {
		return typ.type_name()
	}
	parent := t.nodes[node].parent
	if typ != .block_statement || parent < 0 {
		return ''
	}
	parent_type := t.typ(parent)
	match parent_type {
		.do_while_statement, .for_in_statement, .for_of_statement, .for_statement,
		.while_statement, .arrow_function_expression, .function_declaration, .with_statement {
			return parent_type.type_name()
		}
		.function_expression {
			holder := t.nodes[parent].parent
			if holder >= 0 && t.typ(holder) == .property && (t.flag(holder, .method) or { false }) {
				return 'Property'
			}
			return parent_type.type_name()
		}
		.if_statement {
			return if t.node(parent, .consequent) or { -1 } == node {
				'IfStatementConsequent'
			} else {
				'IfStatementAlternative'
			}
		}
		.try_statement {
			return if t.node(parent, .block) or { -1 } == node {
				'TryStatementBlock'
			} else {
				'TryStatementFinalizer'
			}
		}
		.catch_clause {
			return 'TryStatementHandler'
		}
		.switch_case {
			statements := t.list(parent, .consequent) or { []int{} }
			return if statements.len == 1 { 'SwitchCase' } else { 'BlockStatement' }
		}
		else {
			return 'BlockStatement'
		}
	}
}

fn (mut c Checker) lint_stylistic_curly_newline(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := sscn_options(c.rule_options(stylistic_curly_newline))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		if step.leave {
			continue
		}
		specialization := sscn_specialization(t, step.node)
		if specialization == '' {
			continue
		}
		stats.checked++
		c.sscn_check(t, tokens, step.node, options.style(specialization), mut findings)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// sscn_check ports check.
fn (c &Checker) sscn_check(t &estree.EsTree, tokens &SourceTokens, node int, style SscnStyle, mut findings []Finding) {
	close_brace := un_last_token(t, tokens, node) or { return }
	mut open_brace := SourceToken{}
	mut count := 0
	match t.typ(node) {
		.switch_statement {
			cases := t.list(node, .cases) or { []int{} }
			before := if cases.len > 0 { t.nodes[cases[0]].start } else { close_brace.start }
			open_brace = tokens.before(before, false) or { return }
			count = cases.len
		}
		.static_block {
			open_brace = c.un_token_after_punctuator(tokens, t.nodes[node].start, '{') or { return }
			count = (t.list(node, .body) or { []int{} }).len
		}
		else {
			open_brace = tokens.after(t.nodes[node].start, false) or { return }
			count = (t.list(node, .body) or { []int{} }).len
		}
	}
	first_any := tokens.after(open_brace.end, true) or { return }
	last_any := tokens.before(close_brace.start, true) or { return }
	needs_line_breaks := count >= style.min_elements
		|| (style.multiline && count > 0 && !sty_same_line(t, last_any, first_any))
	// Tokens or comments tell whether the block is multiline, but only tokens tell whether line
	// breaks are needed, which allows a comment after the opening brace.
	first := tokens.after(open_brace.end, false) or { return }
	last := tokens.before(close_brace.start, false) or { return }
	if needs_line_breaks {
		if sty_same_line(t, open_brace, first) {
			findings << c.slay_finding(open_brace.start, open_brace.end, 'expectedLinebreakAfterOpeningBrace', sscn_fix(first_any, fix_insert_at(open_brace.end, '\n')))
		}
		if sty_same_line(t, last, close_brace) {
			findings << c.slay_finding(close_brace.start, close_brace.end, 'expectedLinebreakBeforeClosingBrace', sscn_fix(last_any, fix_insert_at(close_brace.start, '\n')))
		}
		return
	}
	// Some comment-only blocks cannot be collapsed onto a single line.
	if count == 0 {
		for comment in tokens.comments_inside(open_brace.end, close_brace.start) {
			if comment.kind == .line_comment
				|| slay_line(t, comment.start) != slay_line(t, comment.end) {
				return
			}
		}
	}
	break_first := !sty_same_line(t, open_brace, first)
	break_last := !sty_same_line(t, last, close_brace)
	if (!style.consistent && break_first) || (style.consistent && break_first && !break_last) {
		findings << c.slay_finding(open_brace.start, open_brace.end, 'unexpectedLinebreakAfterOpeningBrace', sscn_fix(first_any, fix_remove_range(open_brace.end, first.start)))
	}
	if (!style.consistent && break_last) || (style.consistent && !break_first && break_last) {
		findings << c.slay_finding(close_brace.start, close_brace.end, 'unexpectedLinebreakBeforeClosingBrace', sscn_fix(last_any, fix_remove_range(last.end, close_brace.start)))
	}
}

// sscn_fix is the fix, none when a comment is next to the brace.
fn sscn_fix(neighbor SourceToken, fix Fix) ?Fix {
	if neighbor.is_comment() {
		return none
	}
	return fix
}
