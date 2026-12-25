module rules

import estree
import time

// Port of the `unicorn/no-blob-to-file` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its suggestion.

const unevbtf_messages = {
	'no-blob-to-file': 'Use the original `Blob` instead of converting it to a `File`.'
	'suggestion':      'Replace the `File` with the original `Blob`.'
}

fn (mut c Checker) lint_unicorn_no_blob_to_file(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declarator {
			continue
		}
		stats.checked++
		if finding := c.unevbtf_problem(root, t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevbtf_is_standalone ports isStandaloneConstDeclaration. (A statement of a script of a .svelte
// file is in a SvelteScriptElement, not in the Program.)
fn (c &Checker) unevbtf_is_standalone(t &estree.EsTree, declarator int) bool {
	declaration := t.nodes[declarator].parent
	if !c.unevents_is_const_declaration(t, declaration)
		|| (t.list(declaration, .declarations) or { []int{} }).len != 1 {
		return false
	}
	parent := t.nodes[declaration].parent
	return un_is_type(t, parent, .block_statement)
		|| (un_is_type(t, parent, .program) && !c.is_svelte())
}

// unevbtf_problem ports getProblem.
fn (mut c Checker) unevbtf_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, declarator int) ?Finding {
	id := t.node(declarator, .id)?
	init := t.node(declarator, .init)?
	if t.typ(id) != .identifier || !c.unevbtf_is_standalone(t, declarator) {
		return none
	}
	blob := c.unevbtf_blob_identifier(root, t, init)?
	variable := c.unb_find_variable(root, t, id)
	if variable < 0 {
		return none
	}
	references := c.unc_variable_identifiers(root, t, variable).filter(it != id)
	if references.len != 1 {
		return none
	}
	reference := references[0]
	call, is_form_data := c.unevbtf_supported_call(root, t, reference)?
	// isSameBindingAtUse (findVariable takes the position of the name of the blob)
	name := t.string_of(blob, .name)?
	scope := c.unb_scope_of(root, t, reference)
	if c.unb_find_variable(root, t, blob) != c.scope_tree(root).find_variable(scope, name,
		t.nodes[blob].start) {
		return none
	}
	problem := Finding{
		stmt:       c.es_tree_position(t, init)
		message_id: 'no-blob-to-file'
	}
	declaration := t.nodes[declarator].parent
	if c.unb_would_remove_comments(tokens, c.unevbtf_comment_range(t, tokens, declaration), [],
		false) {
		return problem
	}
	mut fixes := [
		c.unc_remove_statement(t, tokens, declaration, declaration, false),
		fix_replace_range(t.nodes[reference].start, t.nodes[reference].end, c.un_text(t, blob)),
	]
	if is_form_data && (t.list(call, .arguments)?).len == 2 {
		file_name := (t.list(init, .arguments)?)[1]
		fixes << c.un_append_argument(t, tokens, call, c.un_text(t, file_name))?
	}
	has_fix, fix := c.unevents_merge_fixes(fixes) or { return problem }
	if !has_fix {
		return problem
	}
	return Finding{
		...problem
		fix_in_file: c.is_svelte()
		suggestions: [Suggestion{
			message_id: 'suggestion'
			fix:        fix
		}]
	}
}

// unevbtf_comment_range ports getCommentCheckRange: the declaration with the comment before it (on
// its line or the previous one) and the one after it on its line.
fn (c &Checker) unevbtf_comment_range(t &estree.EsTree, tokens &SourceTokens, node int) UnbRange {
	mut start, mut end := t.nodes[node].start, t.nodes[node].end
	line, _ := t.line_column(start)
	for comment in tokens.comments_before(start) {
		comment_line, _ := t.line_column(comment.end)
		if comment_line in [line, line - 1] {
			start = comment.start
			break
		}
	}
	if comment := c.unb_last_trailing_comment_on_same_line(t, tokens, node, false) {
		end = comment.end
	}
	return UnbRange{start, end}
}

// unevbtf_blob_identifier ports getBlobIdentifier: the `blob` of `new File([blob], 'name')`.
fn (mut c Checker) unevbtf_blob_identifier(root C.vt_node, t &estree.EsTree, node int) ?int {
	if !un_is_new(t, node, names: ['File'], minimum_arguments: 2, maximum_arguments: 2)
		|| !c.unb_is_global_identifier(root, t, t.node(node, .callee)?) {
		return none
	}
	file_arguments := t.list(node, .arguments)?
	if t.typ(file_arguments[0]) != .array_expression
		|| un_static_string_value(t, file_arguments[1]) == none {
		return none
	}
	elements := t.list(file_arguments[0], .elements)?
	if elements.len != 1 || elements[0] < 0 {
		return none
	}
	// isBlobIdentifier
	initializer := c.un_const_initializer(root, t, elements[0])?
	if t.typ(initializer) != .new_expression
		|| t.nodes[initializer].start > t.nodes[node].start {
		return none
	}
	if (un_is_new(t, initializer, names: ['Blob'], maximum_arguments: 1)
		|| un_is_new(t, initializer, names: ['File'], minimum_arguments: 2, maximum_arguments: 2))
		&& c.unb_is_global_identifier(root, t, t.node(initializer, .callee)?) {
		return elements[0]
	}
	return none
}

// unevbtf_supported_call ports getSupportedCall: the call the file is an argument of, and whether it
// is of a FormData (the other ones are of `URL.createObjectURL`).
fn (mut c Checker) unevbtf_supported_call(root C.vt_node, t &estree.EsTree, identifier int) ?(int, bool) {
	call := t.nodes[identifier].parent
	if un_is_method_call(t, call,
		objects:          ['URL']
		methods:          ['createObjectURL']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		if (t.list(call, .arguments)?)[0] == identifier
			&& c.unb_is_global_identifier(root, t, t.node(t.node(call, .callee)?, .object)?) {
			return call, false
		}
		return none
	}
	if !un_is_method_call(t, call,
		methods:           ['append', 'set']
		minimum_arguments: 2
		maximum_arguments: 3
		optional_call:     false
		optional_member:   false
	) || (t.list(call, .arguments)?)[1] != identifier {
		return none
	}
	// isGlobalFormDataConstructor
	form := c.un_const_initializer(root, t, t.node(t.node(call, .callee)?, .object)?)?
	if un_is_new(t, form, names: ['FormData'], arguments_length: 0)
		&& c.unb_is_global_identifier(root, t, t.node(form, .callee)?) {
		return call, true
	}
	return none
}
