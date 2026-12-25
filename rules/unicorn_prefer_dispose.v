module rules

import estree
import time
import treesitter { node_start }

// Port of the `unicorn/prefer-dispose` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with its
// suggestion.

const unpdi_messages = {
	'prefer-dispose/error':      'Prefer `{{keyword}}` (Explicit Resource Management) over the `try`/`finally` disposal pattern.'
	'prefer-dispose/suggestion': 'Replace the `try`/`finally` with `{{keyword}}`.'
}

// Common names of the methods that release a resource.
const unpdi_methods = ['close', 'dispose', 'destroy', 'end']

struct UnpdiResource {
	name     string
	awaited  bool
	variable int = -1
	// The declaration, its place among the statements around it and the name it declares.
	declaration int
	index       int
	identifier  int
}

fn (mut c Checker) lint_unicorn_prefer_dispose(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .try_statement {
			continue
		}
		stats.checked++
		resources := c.unpdi_resources(mut ctx, node)
		if resources.len == 0 {
			continue
		}
		data := {
			'keyword': if resources.any(it.awaited) { 'await using' } else { 'using' }
		}
		mut suggestions := []Suggestion{}
		// What the fix drops may have comments.
		block := unpromises_child(t, node, .block)
		handler := unpromises_child(t, node, .handler)
		if tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).all(unpdi_is_inside(t,
			it, block) || unpdi_is_inside(t, it, handler))
			&& !c.unpdi_has_shadowing(ctx, block, handler, resources) {
			if fix := c.unpdi_fix(ctx, node, resources) {
				suggestions << Suggestion{
					message_id: 'prefer-dispose/suggestion'
					data:       data
					fix:        fix
				}
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'prefer-dispose/error'
			data:        data
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn unpdi_is_inside(t &estree.EsTree, token SourceToken, node int) bool {
	return node >= 0 && token.start >= t.nodes[node].start && token.end <= t.nodes[node].end
}

// unpdi_disposal ports parseDisposalStatement: the resource a statement of a `finally` block disposes.
fn unpdi_disposal(t &estree.EsTree, statement int) ?UnpdiResource {
	if t.typ(statement) != .expression_statement {
		return none
	}
	mut expression := t.node(statement, .expression)?
	mut awaited := false
	if t.typ(expression) == .await_expression {
		awaited = true
		expression = t.node(expression, .argument)?
	}
	if t.typ(expression) == .chain_expression {
		expression = t.node(expression, .expression)?
	}
	if !un_is_call(t, expression, arguments_length: 0) {
		return none
	}
	callee := t.node(expression, .callee)?
	object := unpromises_child(t, callee, .object)
	if t.typ(callee) != .member_expression || !un_is_type(t, object, .identifier) {
		return none
	}
	property := t.node(callee, .property)?
	if unpromises_flag(t, callee, .computed) {
		// `foo[Symbol.dispose]()` or `foo[Symbol.asyncDispose]()`
		name := unpromises_name(t, unpromises_child(t, property, .property))
		if t.typ(property) != .member_expression || unpromises_flag(t, property, .computed)
			|| unpromises_name(t, unpromises_child(t, property, .object)) != 'Symbol'
			|| name !in ['dispose', 'asyncDispose'] {
			return none
		}
		awaited = awaited || name == 'asyncDispose'
	} else if unpromises_name(t, property) !in unpdi_methods {
		return none
	}
	return UnpdiResource{
		name:    unpromises_name(t, object)
		awaited: awaited
	}
}

// unpdi_resolve ports resolveResource: with the declaration that can become a `using` one.
fn (mut c Checker) unpdi_resolve(ctx &UnCtx, disposal UnpdiResource, scope int, body []int) ?UnpdiResource {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	variable := tree.find_variable(scope, disposal.name, -1)
	def := c.unb_single_definition(ctx.root, variable)?
	if def.kind != .variable {
		return none
	}
	identifier := c.es_index_of(t, def.name)?
	declarator := t.nodes[identifier].parent
	if !un_is_type(t, declarator, .variable_declarator)
		|| unpromises_child(t, declarator, .id) != identifier
		|| t.node(declarator, .init) == none {
		return none
	}
	declaration := t.nodes[declarator].parent
	index := body.index(declaration)
	if t.string_of(declaration, .kind) or { '' } !in ['const', 'let']
		|| unpromises_list(t, declaration, .declarations).len != 1 || index < 0 {
		return none
	}
	return UnpdiResource{
		...disposal
		variable:    variable
		declaration: declaration
		index:       index
		identifier:  identifier
	}
}

// unpdi_is_in_async_context ports isInAsyncContext.
fn (c &Checker) unpdi_is_in_async_context(t &estree.EsTree, node int) bool {
	mut current := t.nodes[node].parent
	for current >= 0 {
		if unb_is_function(t, current) {
			return unpromises_flag(t, current, .async)
		}
		if t.typ(current) == .static_block {
			return false
		}
		current = t.nodes[current].parent
	}
	return c.ix_source_type() == 'module'
}

// unpdi_are_disposable ports areAllResourcesDisposable.
fn (mut c Checker) unpdi_are_disposable(mut ctx UnCtx, resources []UnpdiResource) !bool {
	for resource in resources {
		typ := c.unb_type_of(ctx.t, resource.identifier, ctx.abs_path, mut ctx.types.stats) or {
			return false
		}
		if !c.has_well_known_property(typ, 'dispose')!
			&& !(resource.awaited && c.has_well_known_property(typ, 'asyncDispose')!) {
			return false
		}
	}
	return true
}

// unpdi_resources ports findResources and areResourcesConvertible: the resources of the `try`, in the
// order of their declarations.
fn (mut c Checker) unpdi_resources(mut ctx UnCtx, node int) []UnpdiResource {
	t := ctx.t
	finalizer := t.node(node, .finalizer) or { return [] }
	parent := t.nodes[node].parent
	if t.typ(parent) != .block_statement && !unb_is_in_program(t, node) {
		return []
	}
	body := unpromises_list(t, parent, .body)
	scope := c.unb_scope_of(ctx.root, t, node)
	mut resources := []UnpdiResource{}
	for statement in unpromises_list(t, finalizer, .body) {
		disposal := unpdi_disposal(t, statement) or { return [] }
		if resources.any(it.name == disposal.name) {
			return []
		}
		resources << c.unpdi_resolve(ctx, disposal, scope, body) or { return [] }
	}
	// `using` disposes in the reverse order of the declarations, which must be right before the `try`.
	resources.reverse_in_place()
	start := body.index(node) - resources.len
	for i, resource in resources {
		if resource.index != start + i {
			return []
		}
	}
	// The scope of `using` is the new block.
	tree := c.scope_tree(ctx.root)
	for resource in resources {
		for r in tree.variables[resource.variable].references {
			reference := tree.references[r]
			if (reference.write && !reference.init)
				|| node_start(reference.identifier) > t.nodes[node].end {
				return []
			}
		}
	}
	if resources.any(it.awaited) && !c.unpdi_is_in_async_context(t, node) {
		return []
	}
	if c.scope_setup.type_information
		&& !(c.unpdi_are_disposable(mut ctx, resources) or { false }) {
		return []
	}
	return resources
}

// unpdi_has_shadowing ports hasShadowingConflict: the block of the `try`, which goes into the new one,
// declares the name of a resource.
fn (mut c Checker) unpdi_has_shadowing(ctx &UnCtx, block int, handler int, resources []UnpdiResource) bool {
	if handler >= 0 {
		return false
	}
	tree := c.scope_tree(ctx.root)
	scope := tree.scopes[c.unb_scope_of(ctx.root, ctx.t, block)]
	return resources.any(it.name in scope.own)
}

fn unpdi_reindent(text string, source_indent string, target_indent string, keep bool) string {
	return if keep { text } else { un_reindent_text(text, source_indent, target_indent) }
}

// unpdi_block_body is the text of the block of the `try` for the new block: without its first line
// breaks, and with the indentation when it starts on the line of the `{`.
fn unpdi_block_body(raw string, indent string) string {
	mut at := 0
	if raw != '' && un_line_break_len(raw, 0) > 0 {
		for at < raw.len && un_line_break_len(raw, at) > 0 {
			at += un_line_break_len(raw, at)
		}
		return unpromises_trim_end(raw[at..])
	}
	for r in raw.runes() {
		text := r.str()
		if !is_js_space(r) || un_line_break_len(text, 0) > 0 {
			break
		}
		at += text.len
	}
	return indent + unpromises_trim_end(raw[at..])
}

// unpdi_fix ports fixTryStatement.
fn (c &Checker) unpdi_fix(ctx &UnCtx, node int, resources []UnpdiResource) ?Fix {
	t := ctx.t
	linebreak := c.unb_linebreak()
	start, end := t.nodes[node].start, t.nodes[node].end
	// The new block has the indentation of the `try`.
	block_indent := c.un_line_indent(start)
	unit := c.un_indent_unit(t, ctx.tokens)
	mut fixes := []Fix{}
	for i, resource in resources {
		at := t.nodes[resource.declaration].start
		token := ctx.tokens.after(at, false)?
		keyword := unit + if resource.awaited { 'await using' } else { 'using' }
		text := if i == 0 { '{${linebreak}${c.un_line_indent(at)}${keyword}' } else { keyword }
		fixes << fix_replace_range(token.start, token.end, text)
	}
	body_indent := block_indent + unit
	line_start := un_line_start(c.src, start)
	replace_start := if js_trim(c.src[line_start..start]) == '' { line_start } else { start }
	// Another indentation can change a string, a template or JSX text of several lines.
	keep := un_has_multiline_token(t, ctx.tokens, node)
	if handler := t.node(node, .handler) {
		// Only the `finally` goes. A line break makes the first line one of those that move.
		text := linebreak + c.src[replace_start..t.nodes[handler].end]
		kept := unpromises_trim_end(unpdi_reindent(text, block_indent, body_indent, keep)[linebreak.len..])
		fixes << fix_replace_range(replace_start, end, '${kept}${linebreak}${block_indent}}')
	} else {
		block := t.node(node, .block)?
		raw := unpdi_reindent(c.src[t.nodes[block].start + 1..t.nodes[block].end - 1], body_indent,
			body_indent, keep)
		body := unpdi_block_body(raw, body_indent)
		text := if js_trim(body) == '' { '' } else { linebreak + body }
		fixes << fix_replace_range(replace_start, end, '${text}${linebreak}${block_indent}}')
	}
	_, fix := c.merge_fixes(fixes) or { return none }
	return fix
}
