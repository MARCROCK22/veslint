module rules

import estree
import json2
import time

// Port of the `import-x/newline-after-import` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_newline_after_import_messages = {
	'newline': 'Expected {{count}} empty line{{lineSuffix}} after {{type}} statement not followed by another {{type}}.'
}

struct IxNewlineAfterImport {
	count             int = 1
	exact_count       bool
	consider_comments bool
}

fn ix_newline_after_import_options(options []json2.Any) !IxNewlineAfterImport {
	o := option_object(import_x_newline_after_import, options, ['count', 'exactCount',
		'considerComments'])!
	return IxNewlineAfterImport{
		count:             int(ix_number(o, 'count', 1)!)
		exact_count:       o.bool_value('exactCount')!
		consider_comments: o.bool_value('considerComments')!
	}
}

// IxLines is one run of the rule on a file.
struct IxLines {
	t      &estree.EsTree
	tokens &SourceTokens
	o      IxNewlineAfterImport
mut:
	findings []Finding
}

// end_line ports getEndLine: where the code that ends at `end` and its trailing comments end.
fn (l &IxLines) end_line(end int) int {
	comments := ix_trailing_comments(l.t, l.tokens, end)
	return ix_line(l.t, if comments.len > 0 { comments[comments.len - 1].end } else { end })
}

// statement_end ports getStatementEnd: without semicolons, the `;` that starts the next line ends the
// statement before it, whose own code ends at the token before.
fn (l &IxLines) statement_end(c &Checker, node int, next int) int {
	end := l.t.nodes[node].end
	last := un_last_token(l.t, l.tokens, node) or { return end }
	before := l.tokens.before(last.start, false) or { return end }
	last_line := ix_line(l.t, last.start)
	if c.token_is(last, ';') && last_line == ix_line(l.t, l.t.nodes[next].start)
		&& ix_line(l.t, before.end) < last_line {
		return before.end
	}
	return end
}

// next_comment is the first comment on the lines the statement wants empty, before the next one.
fn (l &IxLines) next_comment(end_line int, next int) ?SourceToken {
	if !l.o.consider_comments {
		return none
	}
	for comment in l.tokens.comments {
		line := ix_line(l.t, comment.start)
		if line > end_line && line <= end_line + l.o.count + 1
			&& (next < 0 || line < ix_line(l.t, l.t.nodes[next].start)) {
			return comment
		}
	}
	return none
}

// report ports what checkForNewLine and commentAfterImport report.
fn (mut l IxLines) report(c &Checker, node int, end int, line_difference int, kind string) ! {
	expected := l.o.count + 1
	start := l.t.nodes[node].start
	end_line := ix_line(l.t, end)
	place := if ix_line(l.t, start) == end_line { start } else { l.t.line_starts[end_line - 1] }
	finding := Finding{
		stmt:       c.position_range(place, place)
		no_end:     true
		message_id: 'newline'
		data:       {
			'count':      l.o.count.str()
			'lineSuffix': if l.o.count > 1 { 's' } else { '' }
			'type':       kind
		}
	}
	// A trailing comment may be about its line or the next one: the lines are not added around it.
	mut fixes := []Fix{}
	if !(l.o.exact_count && expected < line_difference)
		&& ix_trailing_comments(l.t, l.tokens, end).len == 0 {
		fixes << fix_insert_at(end, '\n'.repeat(expected - line_difference))
	}
	l.findings << c.with_fixes(finding, fixes)!
}

// check_next ports checkForNewLine.
fn (mut l IxLines) check_next(c &Checker, node int, end int, next int, kind string) ! {
	t := l.t
	mut place := next
	mut class := next
	if t.typ(next) in [.export_default_declaration, .export_named_declaration] {
		class = prm_child(t, next, .declaration)
	}
	if class >= 0 && t.typ(class) == .class_declaration {
		decorators := t.list(class, .decorators) or { []int{} }
		if decorators.len > 0 {
			place = decorators[0]
		}
	}
	difference := ix_line(t, t.nodes[place].start) - l.end_line(end)
	expected := l.o.count + 1
	if difference < expected || (l.o.exact_count && difference != expected) {
		l.report(c, node, end, difference, kind)!
	}
}

// check_comment ports commentAfterImport.
fn (mut l IxLines) check_comment(c &Checker, node int, end int, comment SourceToken, kind string) ! {
	difference := ix_line(l.t, comment.start) - l.end_line(end)
	if difference < l.o.count + 1 {
		l.report(c, node, end, difference, kind)!
	}
}

// ix_is_nested: the call is in a function, a block, an object or a decorator (`level` is not 0).
fn ix_is_nested(t &estree.EsTree, node int) bool {
	mut n := t.nodes[node].parent
	for n >= 0 {
		if t.typ(n) in [.function_declaration, .function_expression, .arrow_function_expression,
			.block_statement, .object_expression, .decorator] {
			return true
		}
		n = t.nodes[n].parent
	}
	return false
}

fn (mut c Checker) lint_import_x_newline_after_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_newline_after_import_options(c.rule_options(import_x_newline_after_import))!
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut l := IxLines{
		t:      t
		tokens: c.un_tokens(t)
		o:      o
	}
	mut calls := []int{}
	for node in ix_nodes(t, [.import_declaration, .ts_import_equals_declaration, .call_expression]) {
		if t.typ(node) == .call_expression {
			if ix_is_static_require(t, node) && !ix_is_nested(t, node) {
				calls << node
			}
			continue
		}
		parent := t.nodes[node].parent
		body := c.ix_siblings(t, node)
		if body.len == 0 {
			continue
		}
		stats.checked++
		index := body.index(node)
		next := if index + 1 < body.len { body[index + 1] } else { -1 }
		if next >= 0 && t.typ(next) in [.import_declaration, .ts_import_equals_declaration] {
			continue
		}
		end := if next >= 0 { l.statement_end(c, node, next) } else { t.nodes[node].end }
		// Only a Program has comments, and the parent is a SvelteScriptElement in a .svelte file.
		if parent == t.root && !c.is_svelte() {
			if comment := l.next_comment(l.end_line(end), next) {
				l.check_comment(c, node, end, comment, 'import')!
				continue
			}
		}
		if next >= 0 {
			l.check_next(c, node, end, next, 'import')!
		}
	}
	body := ix_body(t, t.root).filter(!c.svelte_wrapper_es_statement(t, it))
	for i, call in calls {
		stats.checked++
		at := body.index(ix_statement_of(t, body, call))
		if at < 0 {
			continue
		}
		if i + 1 < calls.len && ix_statement_of(t, body, calls[i + 1]) == body[at] {
			continue
		}
		if at + 1 >= body.len
			|| (i + 1 < calls.len && ix_statement_of(t, body, calls[i + 1]) == body[at + 1]) {
			continue
		}
		next := body[at + 1]
		end := l.statement_end(c, body[at], next)
		call_line := ix_line(t, t.nodes[call].end)
		end_line := l.end_line(end)
		if !c.is_svelte() {
			line := if call_line > end_line { call_line } else { end_line }
			if comment := l.next_comment(line, next) {
				l.check_comment(c, body[at], end, comment, 'require')!
				continue
			}
		}
		l.check_next(c, body[at], end, next, 'require')!
	}
	stats.eval_ms += ms(sw.elapsed())
	return l.findings
}

// ix_statement_of is the first statement whose range has the node's (findNodeIndexInScopeBody).
fn ix_statement_of(t &estree.EsTree, body []int, node int) int {
	for statement in body {
		if t.nodes[statement].start <= t.nodes[node].start
			&& t.nodes[statement].end >= t.nodes[node].end {
			return statement
		}
	}
	return -1
}
