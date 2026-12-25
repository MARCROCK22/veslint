module rules

import estree
import json2
import time

// Port of the `unicorn/default-export-style` rule of eslint-plugin-unicorn 81.0.2, with its options
// `functions` and `classes`.

const udes_messages = {
	'default-export-style/inline':              'Prefer declaring this default-exported {{kind}} inline.'
	'default-export-style/separate':            'Prefer declaring this default-exported {{kind}} as a separate {{style}}.'
	'default-export-style/suggestion-inline':   'Use an inline default {{kind}} declaration.'
	'default-export-style/suggestion-separate': 'Use a separate const arrow function default export.'
}

struct UdesOptions {
	functions string
	classes   string
}

fn udes_options(options []json2.Any) !UdesOptions {
	o := option_object(unicorn_default_export_style, options, ['functions', 'classes'])!
	styles := ['inline', 'separate', 'ignore']
	functions := o.string_value('functions', styles)!
	classes := o.string_value('classes', styles)!
	return UdesOptions{
		functions: if functions == '' { 'inline' } else { functions }
		classes:   if classes == '' { 'inline' } else { classes }
	}
}

// style is the one expected of a `function` or a `class`.
fn (o UdesOptions) style(kind string) string {
	return if kind == 'class' { o.classes } else { o.functions }
}

// UdesDeclaration is a declaration whose name the next statement exports: `function` is the arrow
// function of a `const`, or the declaration itself.
struct UdesDeclaration {
	kind        string
	name        string
	declaration int
	function    int
}

fn (mut c Checker) lint_unicorn_default_export_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := udes_options(c.rule_options(unicorn_default_export_style))!
	t := c.es_tree(root, abs_path) or { return findings }
	if t.statement_owners.len > 0 {
		// The body of the program of a .svelte file has its <script> elements, not their statements, so
		// the rule finds no export there.
		return findings
	}
	tokens := c.un_tokens(t)
	body := t.list(t.root, .body) or { []int{} }
	for index, statement in body {
		stats.checked++
		if t.typ(statement) == .export_default_declaration {
			declaration := t.node(statement, .declaration) or { continue }
			kind := udes_kind(t, declaration)
			if kind == '' || udes_name(t, declaration) == '' {
				continue
			}
			style := options.style(kind)
			if finding := c.udes_inline_declaration(root, t, tokens, statement, style, kind) {
				findings << finding
				break
			}
			continue
		}
		// Only a declaration followed by `export default <identifier>` can be reported.
		if index + 1 >= body.len || t.typ(body[index + 1]) != .export_default_declaration {
			continue
		}
		next := body[index + 1]
		exported := t.node(next, .declaration) or { continue }
		if t.typ(exported) != .identifier {
			continue
		}
		separate := udes_separate_declaration(t, statement) or { continue }
		if (t.string_of(exported, .name) or { '' }) != separate.name {
			continue
		}
		if finding := c.udes_separate(root, t, tokens, separate, next, options.style(separate.kind)) {
			between := UnbRange{t.nodes[statement].end, t.nodes[next].end}
			if c.unb_would_remove_comments(tokens, between, [], false) {
				findings << Finding{
					...finding
					has_fix:     false
					fix:         Fix{}
					suggestions: []
				}
			} else {
				findings << finding
			}
			break
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// udes_kind ports getKind, '' for what is neither a class nor a function.
fn udes_kind(t &estree.EsTree, node int) string {
	return match t.typ(node) {
		.class_declaration { 'class' }
		.function_declaration { 'function' }
		else { '' }
	}
}

// udes_name ports getName.
fn udes_name(t &estree.EsTree, node int) string {
	return t.string_of(t.node(node, .id) or { return '' }, .name) or { '' }
}

// udes_has_trailing_comment ports hasTrailingComment: a comment after the node, on its last line.
fn udes_has_trailing_comment(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	end := t.nodes[node].end
	line := t.line_of(end)
	return tokens.comments.any(it.start >= end && t.line_of(it.start) == line)
}

// udes_may_reassign ports mayReassignBinding: the variable is written again, or a direct `eval` could.
fn (mut c Checker) udes_may_reassign(root C.vt_node, t &estree.EsTree, v int) bool {
	return unb_has_write_after_initialization(c.scope_tree(root), v) || unc_has_direct_eval(t, t.root)
}

// udes_has_typescript_syntax ports hasTypeScriptSyntax.
fn udes_has_typescript_syntax(t &estree.EsTree, node int) bool {
	typ := t.typ(node)
	if typ.type_name().starts_with('TS') {
		return true
	}
	for key in [estree.Key.type_annotation, .type_parameters, .return_type, .super_type_arguments] {
		if t.node(node, key) != none {
			return true
		}
	}
	for key in [estree.Key.readonly, .override, .definite, .abstract_, .declare_] {
		if t.flag(node, key) or { false } {
			return true
		}
	}
	return (t.list(node, .implements_) or { []int{} }).len > 0
		|| (t.string_of(node, .accessibility) or { '' }) != ''
		|| ((t.flag(node, .optional) or { false }) && typ !in [.member_expression, .call_expression])
		|| (t.list(node, .decorators) or { []int{} }).len > 0
}

// udes_has_typescript_syntax_in_tree ports hasTypeScriptSyntaxInTree.
fn udes_has_typescript_syntax_in_tree(t &estree.EsTree, node int) bool {
	return unc_contains_node(t, node, udes_has_typescript_syntax)
}

// udes_has_other_references ports hasOtherReferences: something else than the initializer and the
// `allowed` identifier (-1 for none) uses the variable.
fn (mut c Checker) udes_has_other_references(root C.vt_node, t &estree.EsTree, v int, allowed int) bool {
	if v < 0 {
		return false
	}
	tree := c.scope_tree(root)
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if !reference.init && c.un_reference_node(t, reference.identifier) or { -1 } != allowed {
			return true
		}
	}
	return false
}

// udes_comment_count is getCommentsInside(node).length.
fn udes_comment_count(t &estree.EsTree, tokens &SourceTokens, node int) int {
	return tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len
}

// udes_separate_declaration ports getSeparateDeclaration.
fn udes_separate_declaration(t &estree.EsTree, statement int) ?UdesDeclaration {
	name := udes_name(t, statement)
	if name != '' {
		kind := udes_kind(t, statement)
		if kind == '' {
			return none
		}
		return UdesDeclaration{
			kind:        kind
			name:        name
			declaration: statement
			function:    statement
		}
	}
	// getVariableArrowFunction
	if t.typ(statement) != .variable_declaration || (t.string_of(statement, .kind) or { '' }) != 'const' {
		return none
	}
	declarations := t.list(statement, .declarations)?
	if declarations.len != 1 {
		return none
	}
	id := t.node(declarations[0], .id)?
	init := t.node(declarations[0], .init)?
	if t.typ(id) != .identifier || udes_has_typescript_syntax(t, id)
		|| t.typ(init) != .arrow_function_expression || udes_has_typescript_syntax_in_tree(t, init) {
		return none
	}
	return UdesDeclaration{
		kind:        'function'
		name:        t.string_of(id, .name) or { '' }
		declaration: statement
		function:    init
	}
}

// udes_can_convert ports canConvertFunctionToArrow and canConvertArrowToFunction, whose only
// difference is the type of the function.
fn udes_can_convert(t &estree.EsTree, tokens &SourceTokens, function int) bool {
	return !(t.flag(function, .generator) or { false })
		&& !udes_has_typescript_syntax_in_tree(t, function)
		&& udes_comment_count(t, tokens, function) == 0
		&& !unfunctions_has_unsafe_parameter(t, function)
		&& !unfunctions_has_unsafe_body(t, function)
}

// udes_arrow_to_inline ports suggestArrowToInlineFunction.
fn (mut c Checker) udes_arrow_to_inline(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, d UdesDeclaration, v int, export_declaration int) []Suggestion {
	exported := t.node(export_declaration, .declaration) or { return [] }
	if udes_comment_count(t, tokens, export_declaration) > 0
		|| udes_has_trailing_comment(t, tokens, export_declaration)
		|| udes_comment_count(t, tokens, d.declaration) > udes_comment_count(t, tokens, d.function)
		|| c.udes_has_other_references(root, t, v, exported)
		|| !udes_can_convert(t, tokens, d.function) {
		return []
	}
	head := 'export default ${unfunctions_async_text(t, d.function)}function ${d.name}'
	text := '${head}(${c.unfunctions_parameters_text(t, d.function)}) ${c.unfunctions_block_text(t, tokens, d.function)}'
	return [
		Suggestion{
			message_id: 'default-export-style/suggestion-inline'
			data:       {
				'kind': 'function'
			}
			fix:        fix_replace_range(t.nodes[d.declaration].start, t.nodes[export_declaration].end,
				text)
		},
	]
}

// udes_function_to_arrow ports suggestFunctionToSeparateArrow; `range_start` is where the replaced
// range starts.
fn (mut c Checker) udes_function_to_arrow(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, declaration int, v int, export_declaration int, range_start int) []Suggestion {
	exported := t.node(export_declaration, .declaration) or { return [] }
	allowed := if t.typ(exported) == .identifier { exported } else { -2 }
	if udes_comment_count(t, tokens, export_declaration) > udes_comment_count(t, tokens, declaration)
		|| udes_has_trailing_comment(t, tokens, export_declaration)
		|| c.udes_has_other_references(root, t, v, allowed)
		|| !udes_can_convert(t, tokens, declaration) {
		return []
	}
	name := udes_name(t, declaration)
	head := 'const ${name} = ${unfunctions_async_text(t, declaration)}(${c.unfunctions_parameters_text(t, declaration)})'
	body := c.un_text(t, t.node(declaration, .body) or { return [] })
	return [
		Suggestion{
			message_id: 'default-export-style/suggestion-separate'
			fix:        fix_replace_range(range_start, t.nodes[export_declaration].end,
				'${head} => ${body};${c.unb_linebreak()}export default ${name};')
		},
	]
}

// udes_separate ports reportSeparateDeclaration: a declaration and its `export default name;`.
fn (mut c Checker) udes_separate(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, d UdesDeclaration, export_declaration int, expected string) ?Finding {
	exported := t.node(export_declaration, .declaration)?
	v := c.unb_find_variable(root, t, exported)
	if expected == 'ignore' || c.udes_may_reassign(root, t, v) {
		return none
	}
	is_function := t.typ(d.declaration) == .function_declaration
	if is_function && ((t.flag(d.declaration, .generator) or { false })
		|| udes_has_typescript_syntax_in_tree(t, d.declaration)) {
		return none
	}
	if expected == 'inline' {
		finding := Finding{
			stmt:       c.es_tree_position(t, export_declaration)
			message_id: 'default-export-style/inline'
			data:       {
				'kind': d.kind
			}
		}
		if t.typ(d.declaration) == .variable_declaration {
			return Finding{
				...finding
				suggestions: c.udes_arrow_to_inline(root, t, tokens, d, v, export_declaration)
			}
		}
		if d.kind == 'class' && udes_has_typescript_syntax_in_tree(t, d.declaration) {
			return none
		}
		if udes_comment_count(t, tokens, export_declaration) > 0
			|| udes_has_trailing_comment(t, tokens, export_declaration) {
			return finding
		}
		has_fix, fix := c.merge_fixes([
			fix_insert_at(t.nodes[d.declaration].start, 'export default '),
			fix_remove_range(t.nodes[d.declaration].end, t.nodes[export_declaration].end),
		]) or { return finding }
		return Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	if !is_function {
		return none
	}
	return Finding{
		stmt:        c.es_tree_position(t, export_declaration)
		message_id:  'default-export-style/separate'
		data:        {
			'kind':  d.kind
			'style': 'const arrow function'
		}
		suggestions: c.udes_function_to_arrow(root, t, tokens, d.declaration, v, export_declaration,
			t.nodes[d.declaration].start)
	}
}

// udes_inline_declaration ports reportInlineDeclaration: `export default function name() {}`.
fn (mut c Checker) udes_inline_declaration(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, export_declaration int, expected string, kind string) ?Finding {
	declaration := t.node(export_declaration, .declaration)?
	if expected != 'separate' {
		return none
	}
	tree := c.scope_tree(root)
	name := udes_name(t, declaration)
	v := tree.find_variable(c.unb_scope_of(root, t, export_declaration), name, -1)
	if c.udes_may_reassign(root, t, v) || udes_has_typescript_syntax_in_tree(t, declaration)
		|| (t.flag(declaration, .generator) or { false }) {
		return none
	}
	if kind == 'function' {
		return Finding{
			stmt:        c.es_tree_position(t, export_declaration)
			message_id:  'default-export-style/separate'
			data:        {
				'kind':  kind
				'style': 'const arrow function'
			}
			suggestions: c.udes_function_to_arrow(root, t, tokens, declaration, v, export_declaration,
				t.nodes[export_declaration].start)
		}
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, export_declaration)
		message_id: 'default-export-style/separate'
		data:       {
			'kind':  kind
			'style': 'class declaration'
		}
	}
	if udes_comment_count(t, tokens, export_declaration) > udes_comment_count(t, tokens, declaration)
		|| udes_has_trailing_comment(t, tokens, export_declaration) {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(t.nodes[export_declaration].start, t.nodes[export_declaration].end,
			'${c.un_text(t, declaration)}${c.unb_linebreak()}export default ${name};')
	}
}
