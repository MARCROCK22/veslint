module rules

import estree
import time
import x.json2

// Port of the `@stylistic/max-statements-per-line` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`max`, 1 by default, and `ignoredNodes`) and its fixes.

const smsl_messages = {
	'exceed': 'This line has {{numberOfStatementsOnThisLine}} {{statements}}. Maximum allowed is {{maxStatementsPerLine}}.'
}

const smsl_listening_nodes = ['BreakStatement', 'ClassDeclaration', 'ContinueStatement',
	'DebuggerStatement', 'DoWhileStatement', 'ExpressionStatement', 'ForInStatement', 'ForOfStatement',
	'ForStatement', 'FunctionDeclaration', 'IfStatement', 'ImportDeclaration', 'LabeledStatement',
	'ReturnStatement', 'SwitchStatement', 'ThrowStatement', 'TryStatement', 'VariableDeclaration',
	'WhileStatement', 'WithStatement', 'ExportNamedDeclaration', 'ExportDefaultDeclaration',
	'ExportAllDeclaration']

struct SmslOptions {
	max   int
	nodes []string
}

fn smsl_options(given []json2.Any) !SmslOptions {
	options := sty_options(given, decoded_default_options(stylistic_max_statements_per_line))
	object := sty_option_object(options, 0)
	mut ignored := []string{}
	if list := object['ignoredNodes'] {
		if list is []json2.Any {
			for item in list {
				if item is string {
					ignored << item
				}
			}
		}
	}
	return SmslOptions{
		max:   if value := object['max'] { sty_option_count(value) } else { 1 }
		nodes: smsl_listening_nodes.filter(it !in ignored)
	}
}

struct SmslCtx {
	c      &Checker
	lint   &estree.EsTree // the tree of the code veslint parses, for a .svelte file
	t      &estree.EsTree
	tokens &SourceTokens
	max    int
mut:
	last_line   int
	count       int
	first_extra int = -1
	findings    []Finding
}

fn (mut c Checker) lint_stylistic_max_statements_per_line(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := smsl_options(c.rule_options(stylistic_max_statements_per_line))!
	lint := c.es_tree(root, abs_path) or { return []Finding{} }
	t, tokens := c.file_view(lint)
	mut x := SmslCtx{
		c:      c
		lint:   lint
		t:      t
		tokens: tokens
		max:    options.max
	}
	for step in t.steps() {
		if t.typ(step.node).type_name() !in options.nodes {
			continue
		}
		// A `$:` statement is a SvelteReactiveStatement, and a template expression in no statement.
		if c.svelte_wrapper_es_statement(lint, step.node)
			|| c.svelte_reactive_es_statement(lint, step.node) {
			continue
		}
		if step.leave {
			x.leave(step.node)
		} else {
			stats.checked++
			x.enter(step.node)
		}
	}
	x.report()
	stats.eval_ms += ms(sw.elapsed())
	return x.findings
}

// report ports reportFirstExtraStatementAndClear.
fn (mut x SmslCtx) report() {
	node := x.first_extra
	x.first_extra = -1
	if node < 0 {
		return
	}
	t := x.t
	start := t.nodes[node].start
	mut fix := ?Fix(none)
	if previous := x.tokens.before(start, false) {
		// Only after a previous statement, and not in a block that starts on the same line.
		parent := t.nodes[node].parent
		in_program := t.typ(parent) == .program
		// The parent of a script's statement is its SvelteScriptElement in a .svelte file.
		parent_start := if in_program {
			x.c.svelte_script_start(start)
		} else {
			t.nodes[parent].start
		}
		if (x.c.token_is(previous, ';') || x.c.token_is(previous, '}'))
			&& ((in_program && !x.c.is_svelte()) || slay_line(t, parent_start) < slay_line(t, start)) {
			if next := x.tokens.after(previous.end, true) {
				line := x.c.src[t.line_starts[t.line_of(start)]..]
				fix = fix_replace_range(previous.end, next.start, '\n' +
					line[..slay_space_prefix(line)])
			}
		}
	}
	x.findings << Finding{
		stmt:       x.c.position_range(start, t.nodes[node].end)
		message_id: 'exceed'
		data:       {
			'numberOfStatementsOnThisLine': x.count.str()
			'maxStatementsPerLine':         x.max.str()
			'statements':                   if x.count == 1 { 'statement' } else { 'statements' }
		}
		has_fix:    fix != none
		fix:        fix or { Fix{} }
	}
}

// enter ports enterStatement.
fn (mut x SmslCtx) enter(node int) {
	t := x.t
	parent := t.nodes[node].parent
	// A statement that is the direct child of a control statement counts with it, but an `else`.
	if parent >= 0 && t.typ(parent) in [.do_while_statement, .for_statement, .for_in_statement,
		.for_of_statement, .if_statement, .labeled_statement, .while_statement,
		.export_default_declaration, .export_named_declaration]
		&& t.node(parent, .alternate) or { -1 } != node
		&& !x.c.svelte_reactive_es_statement(x.lint, parent) {
		return
	}
	line := slay_line(t, t.nodes[node].start)
	if line == x.last_line {
		x.count++
	} else {
		x.report()
		x.count = 1
		x.last_line = line
	}
	if x.count == x.max + 1 && x.first_extra < 0 {
		x.first_extra = node
	}
}

// leave ports leaveStatement.
fn (mut x SmslCtx) leave(node int) {
	mut line := slay_line(x.t, x.t.nodes[node].end)
	if line != slay_line(x.t, x.t.nodes[node].start) {
		if last := x.c.slay_last_token_not_semicolon(x.t, x.tokens, node) {
			line = slay_line(x.t, last.end)
		}
	}
	if line != x.last_line {
		x.report()
		x.count = 1
		x.last_line = line
	}
}
