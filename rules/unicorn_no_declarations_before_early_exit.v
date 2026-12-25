module rules

import estree
import time
import treesitter { node_start }

// Port of the `unicorn/no-declarations-before-early-exit` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fix.

const undbe_messages = {
	'no-declarations-before-early-exit': 'Move this declaration after the early exit.'
}

fn (mut c Checker) lint_unicorn_no_declarations_before_early_exit(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut x := c.unexits_context(root, t, tokens, abs_path)
	x.asks_branch_exit = true
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.program, .block_statement]
			|| (typ == .block_statement && c.svelte_wrapper_es_statement(t, node)) {
			continue
		}
		statements := unexits_body(t, node)
		if statements.len < 2 || (typ == .program && !unb_is_in_program(t, statements[0])) {
			continue
		}
		stats.checked++
		// The declarations without a guard yet.
		mut pending := []int{}
		for guard_index, statement in statements {
			if unexits_is_lexical_declaration(t, statement) && !(t.flag(statement, .declare_) or { false }) {
				pending << guard_index
				continue
			}
			if pending.len == 0 || !c.undbe_is_guard(mut x, statement) {
				continue
			}
			for index in pending {
				for declarator in t.list(statements[index], .declarations) or { []int{} } {
					if finding := c.undbe_problem(x, statements, index, declarator, guard_index) {
						findings << finding
					}
				}
			}
			pending.clear()
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// undbe_is_guard ports isGuardStatement: an `if` where exactly one branch always exits.
fn (mut c Checker) undbe_is_guard(mut x UnexitsContext, node int) bool {
	if x.t.typ(node) != .if_statement {
		return false
	}
	consequent := x.t.node(node, .consequent) or { return false }
	alternate := x.t.node(node, .alternate) or { -1 }
	alternate_exits := alternate >= 0 && c.unexits_branch_always_exits(mut x, alternate)
	return c.unexits_branch_always_exits(mut x, consequent) != alternate_exits
}

// undbe_is_react_hook_call ports isReactHookCall: `useFoo(…)` or `Namespace.useFoo(…)`.
fn undbe_is_react_hook_call(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .call_expression) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	if t.typ(callee) == .identifier {
		return unc_is_react_hook_name(t.string_of(callee, .name) or { '' })
	}
	if t.typ(callee) != .member_expression || (t.flag(callee, .computed) or { false }) {
		return false
	}
	object := t.node(callee, .object) or { return false }
	property := t.node(callee, .property) or { return false }
	if t.typ(object) != .identifier || t.typ(property) != .identifier {
		return false
	}
	name := t.string_of(object, .name) or { '' }
	return name.len > 0 && name[0].is_capital()
		&& unc_is_react_hook_name(t.string_of(property, .name) or { '' })
}

// undbe_is_simple_initializer ports isSimpleInitializer.
fn undbe_is_simple_initializer(t &estree.EsTree, node int) bool {
	return node < 0 || t.typ(node) == .literal || (t.typ(node) == .template_literal
		&& (t.list(node, .expressions) or { []int{} }).len == 0)
}

// undbe_has_common_referenced_variable ports hasCommonReferencedVariable.
fn (mut c Checker) undbe_has_common_referenced_variable(x &UnexitsContext, a int, b int) bool {
	tree := c.scope_tree(x.root)
	mut mentioned := map[string]bool{}
	for r in c.unc_references_inside(x.root, x.t, b) {
		mentioned[tree.references[r].name] = true
	}
	return mentioned.len > 0
		&& c.unc_references_inside(x.root, x.t, a).any(tree.references[it].name in mentioned)
}

// undbe_is_in_function_declaration ports isInFunctionDeclaration: a function declaration between the
// scope of the reference and the declaration's.
fn (mut c Checker) undbe_is_in_function_declaration(x &UnexitsContext, from int, declaration_scope int) bool {
	tree := c.scope_tree(x.root)
	for scope := from; scope >= 0 && scope != declaration_scope; scope = tree.scopes[scope].upper {
		if un_is_type(x.t, c.es_index_of(x.t, tree.scopes[scope].block) or { -1 }, .function_declaration) {
			return true
		}
	}
	return false
}

// undbe_problem ports getProblem, of a declarator of the statement `index` and the guard at
// `guard_index`.
fn (mut c Checker) undbe_problem(x &UnexitsContext, statements []int, index int, declarator int, guard_index int) ?Finding {
	t := x.t
	guard := statements[guard_index]
	id := t.node(declarator, .id) or { return none }
	if t.typ(id) != .identifier {
		return none
	}
	init := t.node(declarator, .init) or { -1 }
	// Not a React hook, which cannot go after an early exit, nor what suspends.
	if undbe_is_react_hook_call(t, init) || (init >= 0 && unc_contains_suspension_point(t, init)) {
		return none
	}
	simple := undbe_is_simple_initializer(t, init)
	if guard_index > index + 1 && !simple {
		return none
	}
	// The initializer would run after the condition of the guard.
	if !simple && c.undbe_has_common_referenced_variable(x, init, guard)
		&& (un_has_side_effect(t, init, UnSideEffect{})
			|| un_has_side_effect(t, unexits_test(t, guard), UnSideEffect{})) {
		return none
	}
	tree := c.scope_tree(x.root)
	declared := c.es_declared_variables(x.root, t.ts_node(declarator) or { return none })
	if declared.len == 0 {
		return none
	}
	variable := tree.variables[declared[0]]
	guard_end := t.nodes[guard].end
	mut references := 0
	mut in_function := false
	for r in variable.references {
		reference := tree.references[r]
		if reference.init {
			continue
		}
		if at := c.un_reference_node(t, reference.identifier) {
			if unc_is_in_type_query(t, at) {
				continue
			}
		}
		if node_start(reference.identifier) < guard_end {
			return none
		}
		references++
		in_function = in_function
			|| c.undbe_is_in_function_declaration(x, reference.from, variable.scope)
	}
	if references == 0 {
		return none
	}
	// A call before the end of the guard could run the function that reads the variable.
	if in_function && statements[index + 1..guard_index + 1].any(unb_contains_type(t, it, [
		.call_expression,
		.new_expression,
		.tagged_template_expression,
	])) {
		return none
	}
	has_fix := guard_index == index + 1 && simple
		&& c.undbe_should_fix(x, statements[index], guard)
	return Finding{
		stmt:       c.es_tree_position(t, id)
		message_id: 'no-declarations-before-early-exit'
		has_fix:    has_fix
		fix:        if has_fix { c.undbe_fix(x, statements[index], guard) } else { Fix{} }
	}
}

// undbe_should_fix ports shouldFix, but for the conditions of its caller.
fn (c &Checker) undbe_should_fix(x &UnexitsContext, declaration int, guard int) bool {
	t := x.t
	if (t.list(declaration, .declarations) or { []int{} }).len != 1 {
		return false
	}
	start, end := t.nodes[declaration].start, t.nodes[declaration].end
	if x.tokens.comments_inside(start, end).len > 0
		|| x.tokens.comments_exist_between(end, t.nodes[guard].start) {
		return false
	}
	if before := x.tokens.before(start, true) {
		if before.is_comment() {
			return false
		}
	}
	if after := x.tokens.after(t.nodes[guard].end, true) {
		if after.is_comment() {
			return false
		}
	}
	return true
}

// undbe_fix ports getFix: the guard goes first.
fn (c &Checker) undbe_fix(x &UnexitsContext, declaration int, guard int) Fix {
	t := x.t
	start, end := t.nodes[declaration].start, t.nodes[declaration].end
	guard_start, guard_end := t.nodes[guard].start, t.nodes[guard].end
	separator := c.src[end..guard_start]
	guard_last := x.tokens.before(guard_end, false) or { return Fix{} }
	has_linebreak := separator.contains_any('\r\n') || separator.contains('\u2028')
		|| separator.contains('\u2029')
	guard_semicolon := if !has_linebreak
		&& (c.unb_needs_semicolon(t, x.tokens, guard_last, none)
			|| c.unc_token_value(guard_last) in ['break', 'continue', 'debugger']) {
		';'
	} else {
		''
	}
	mut semicolon := ''
	if next := x.tokens.after(guard_end, false) {
		last := x.tokens.before(end, false) or { return Fix{} }
		value := c.unc_token_value(next)
		if c.unc_token_value(last) != ';' && value != '}' {
			line, _ := t.line_column(guard_last.end)
			next_line, _ := t.line_column(next.start)
			if line == next_line || c.unb_needs_semicolon(t, x.tokens, last, value) {
				semicolon = ';'
			}
		}
	}
	return fix_replace_range(start, guard_end, c.src[guard_start..guard_end] + guard_semicolon +
		separator + c.src[start..end] + semicolon)
}
