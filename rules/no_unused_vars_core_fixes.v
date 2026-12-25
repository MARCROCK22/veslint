module rules

// The suggestion of ESLint 10.17.0's `no-unused-vars` (no_unused_vars_core.v), a port of its handleFixes:
// the functions have the names of the ones in it. No fixes is its `null`: no suggestion. What it does not
// know, as the declarations of TypeScript, loses its name alone, as there.

// cenuv_remove is fixer.removeRange.
fn cenuv_remove(start int, end int) []Fix {
	return [fix_remove_range(start, end)]
}

fn (x &CenuvCtx) start(node int) int {
	return x.t.nodes[node].start
}

fn (x &CenuvCtx) end(node int) int {
	return x.t.nodes[node].end
}

// parent2 is the parent of the parent.
fn (x &CenuvCtx) parent2(node int) int {
	return ceu_parent(x.t, ceu_parent(x.t, node))
}

fn (x &CenuvCtx) text(token ?SourceToken) string {
	found := token or { return '' }
	return x.t.src[found.start..found.end]
}

// before and after are the text of the token before and after a node.
fn (x &CenuvCtx) before(node int) string {
	return x.text(x.tokens.before(x.start(node), false))
}

fn (x &CenuvCtx) after(node int) string {
	return x.text(x.tokens.after(x.end(node), false))
}

// previous_start is getPreviousTokenStart, and next_end getNextTokenEnd.
fn (x &CenuvCtx) previous_start(node int) int {
	token := x.tokens.before(x.start(node), false) or { return x.start(node) }
	return token.start
}

fn (x &CenuvCtx) next_end(node int) int {
	token := x.tokens.after(x.end(node), false) or { return x.end(node) }
	return token.end
}

// remove_with_previous removes a node with the token before it (a comma), and remove_with_next with the
// one after it.
fn (x &CenuvCtx) remove_with_previous(node int) []Fix {
	return cenuv_remove(x.previous_start(node), x.end(node))
}

fn (x &CenuvCtx) remove_with_next(node int) []Fix {
	return cenuv_remove(x.start(node), x.next_end(node))
}

fn (x &CenuvCtx) remove(node int) []Fix {
	return cenuv_remove(x.start(node), x.end(node))
}

// has_single_element ports hasSingleElement: the array pattern has one element that is not a hole.
fn (x &CenuvCtx) has_single_element(node int) bool {
	return (x.t.list(node, .elements) or { []int{} }).filter(it >= 0).len == 1
}

fn (x &CenuvCtx) count(node int, key CenuvList) int {
	return match key {
		.properties { x.t.list(node, .properties) or { []int{} } }
		.params { x.t.list(node, .params) or { []int{} } }
		.declarations { x.t.list(node, .declarations) or { []int{} } }
	}.len
}

enum CenuvList {
	properties
	params
	declarations
}

// is_closing_brace_of_block ports isClosingBraceOfBlock.
fn (x &CenuvCtx) is_closing_brace_of_block(token SourceToken) bool {
	node := un_node_by_range_index(x.t, token.start) or { return false }
	parent := ceu_parent(x.t, node)
	return match x.t.typ(node) {
		.block_statement {
			!ceu_is_type(x.t, parent, .function_expression)
				&& !ceu_is_type(x.t, parent, .arrow_function_expression)
		}
		.class_body {
			ceu_is_type(x.t, parent, .class_declaration)
		}
		.switch_statement {
			true
		}
		else {
			false
		}
	}
}

// is_not_safe_to_remove ports isDeclarationNotSafeToRemove for what goes from the token `previous` to the
// end `end`: a string after it could become a directive, and without a `;`, a `{` or the `}` of a block
// before it the lines around it could join. Nothing after it is safe.
fn (x &CenuvCtx) is_not_safe_to_remove(end int, previous ?SourceToken) bool {
	next := x.tokens.after(end, false) or { return false }
	if next.kind == .string_ {
		return true
	}
	token := previous or { return false }
	text := x.text(token)
	if token.kind != .punctuator {
		return true
	}
	return text !in [';', '{'] && !(text == '}' && x.is_closing_brace_of_block(token))
}

// remove_preserving_comments ports removePreservingComments: the pieces are removed with what is between
// them, but for the comments.
fn (x &CenuvCtx) remove_preserving_comments(pieces [][]int) []Fix {
	mut fixes := []Fix{}
	mut start := pieces[0][0]
	mut end := pieces[0][1]
	for piece in pieces[1..] {
		if x.tokens.comments_exist_between(end, piece[0]) {
			fixes << fix_remove_range(start, end)
			start = piece[0]
		}
		end = piece[1]
	}
	fixes << fix_remove_range(start, end)
	return fixes
}

// remove_with_comma removes a node and the comma after it, but for the comments between them.
fn (x &CenuvCtx) remove_with_comma(node int) []Fix {
	next := x.tokens.after(x.end(node), false) or { return x.remove(node) }
	return x.remove_preserving_comments([[x.start(node), x.end(node)], [next.start, next.end]])
}

// fix_declarator removes a VariableDeclarator, or its declaration when it is the only one.
fn (x &CenuvCtx) fix_declarator(declarator int) []Fix {
	t := x.t
	declaration := ceu_parent(t, declarator)
	if tag := x.const_tags[t.nodes[declarator].start] {
		return tag
	}
	if x.count(declaration, .declarations) == 1 {
		if x.is_not_safe_to_remove(x.end(declaration), x.tokens.before(x.start(declaration), false)) {
			return []Fix{}
		}
		return x.remove(declaration)
	}
	if x.before(declarator) == ',' {
		// Without a `;`, the last declarator ends the statement.
		declarations := t.list(declaration, .declarations) or { []int{} }
		if declarations.len > 0 && declarations.last() == declarator
			&& x.text(x.tokens.before(x.end(declaration), false)) != ';' {
			comma := x.previous_start(declarator)
			if x.is_not_safe_to_remove(x.end(declaration), x.tokens.before(comma, false)) {
				return []Fix{}
			}
		}
		return x.remove_with_previous(declarator)
	}
	return x.remove_with_next(declarator)
}

// fix_function_parameters ports fixFunctionParameters.
fn (x &CenuvCtx) fix_function_parameters(node int) []Fix {
	parent := ceu_parent(x.t, node)
	if !cenuv_is_function(x.t, parent) {
		return []Fix{}
	}
	if x.count(parent, .params) == 1 {
		return if x.after(node) == ',' { x.remove_with_comma(node) } else { x.remove(node) }
	}
	if x.before(node) == '(' && x.after(node) == ',' {
		return x.remove_with_comma(node)
	}
	return x.remove_with_previous(node)
}

// fix_variables ports fixVariables, for a pattern all of whose variables are the unused one.
fn (x &CenuvCtx) fix_variables(node int) []Fix {
	parent := ceu_parent(x.t, node)
	if ceu_is_type(x.t, parent, .variable_declarator) {
		// Not in the head of a loop.
		if cenuv_is_loop(x.t, x.parent2(parent)) {
			return []Fix{}
		}
		return x.fix_declarator(parent)
	}
	if x.before(node) == ':' && ceu_is_type(x.t, ceu_parent(x.t, parent), .object_pattern) {
		return x.fix_object_with_value_separator(node)
	}
	return x.fix_function_parameters(node)
}

// fix_nested_object_variable ports fixNestedObjectVariable: `{ a: { b } }`.
fn (x &CenuvCtx) fix_nested_object_variable(node int) []Fix {
	property := ceu_parent(x.t, node)
	pattern := ceu_parent(x.t, property)
	if ceu_is_type(x.t, x.parent2(pattern), .object_pattern) && x.count(pattern, .properties) == 1 {
		return x.fix_nested_object_variable(pattern)
	}
	if !ceu_is_type(x.t, pattern, .object_pattern) {
		return []Fix{}
	}
	if x.count(pattern, .properties) == 1 {
		return x.fix_variables(pattern)
	}
	return if x.before(property) == '{' {
		x.remove_with_next(property)
	} else {
		x.remove_with_previous(property)
	}
}

// fix_nested_array_variable ports fixNestedArrayVariable: `[[a]]`.
fn (x &CenuvCtx) fix_nested_array_variable(node int) []Fix {
	array := ceu_parent(x.t, node)
	if x.has_single_element(array) {
		outer := ceu_parent(x.t, array)
		if ceu_is_type(x.t, outer, .array_pattern) {
			return x.fix_nested_array_variable(array)
		}
		if x.before(array) != ':' && ceu_is_type(x.t, outer, .rest_element) {
			return x.fix_rest_in_pattern(outer)
		}
		return x.fix_variables(array)
	}
	if x.before(node) == ',' && x.after(node) == ']' {
		return x.remove_with_previous(node)
	}
	return x.remove(node)
}

// fix_object_with_value_separator ports fixObjectWithValueSeparator: `{ a: { b } }` or `{ a: [b] }`.
fn (x &CenuvCtx) fix_object_with_value_separator(node int) []Fix {
	pattern := x.parent2(node)
	if ceu_is_type(x.t, ceu_parent(x.t, pattern), .array_pattern)
		&& x.count(pattern, .properties) == 1 {
		return x.fix_nested_array_variable(pattern)
	}
	return x.fix_nested_object_variable(node)
}

// fix_rest_in_pattern ports fixRestInPattern: `...[a]` or `...{ a }`.
fn (x &CenuvCtx) fix_rest_in_pattern(node int) []Fix {
	parent := ceu_parent(x.t, node)
	if cenuv_is_function(x.t, parent) {
		return if x.count(parent, .params) == 1 {
			x.remove(node)
		} else {
			x.remove_with_previous(node)
		}
	}
	if ceu_is_type(x.t, parent, .array_pattern) {
		if x.has_single_element(parent) {
			return if ceu_is_type(x.t, ceu_parent(x.t, parent), .array_pattern) {
				x.fix_nested_array_variable(parent)
			} else {
				x.fix_variables(parent)
			}
		}
		return x.remove_with_previous(node)
	}
	return []Fix{}
}

// fixes ports handleFixes for the Identifier `id` of a variable nothing else writes.
fn (x &CenuvCtx) fixes(id int) []Fix {
	t := x.t
	parent := ceu_parent(t, id)
	outer := ceu_parent(t, parent)
	before := x.before(id)
	after := x.after(id)
	if ceu_is_type(t, parent, .variable_declarator) {
		holder := ceu_parent(t, outer)
		if x.count(outer, .declarations) == 1 {
			in_loop := cenuv_is_loop(t, holder)
			is_body := ceu_child(t, holder, .body) == outer
			if in_loop && !is_body {
				return []Fix{}
			}
			// The statement has to stay: `if (a) var b;`.
			if in_loop || ceu_is_type(t, holder, .if_statement)
				|| (ceu_is_type(t, holder, .with_statement) && is_body) {
				return [fix_replace_range(x.start(outer), x.end(outer), ';')]
			}
		}
		return x.fix_declarator(parent)
	}
	if ceu_is_type(t, outer, .object_pattern) {
		if x.count(outer, .properties) == 1 {
			around := ceu_parent(t, outer)
			if ceu_is_type(t, around, .rest_element) {
				return x.fix_rest_in_pattern(around)
			}
			if ceu_is_type(t, around, .array_pattern) {
				return x.fix_nested_array_variable(outer)
			}
			return x.fix_variables(outer)
		}
		// `{ a: b }`
		if before == ':' {
			if x.before(parent) == '{' && x.after(parent) == ',' {
				return x.remove_with_next(parent)
			}
			return cenuv_remove(x.previous_start(parent), x.end(id))
		}
	}
	if ceu_is_type(t, parent, .array_pattern) {
		if x.has_single_element(parent) {
			if ceu_is_type(t, outer, .rest_element) {
				return x.fix_rest_in_pattern(outer)
			}
			if ceu_is_type(t, outer, .array_pattern) {
				return x.fix_nested_array_variable(parent)
			}
			return x.fix_variables(parent)
		}
		// The holes keep the places of the others.
		if before == ',' && after == ',' {
			return x.remove(id)
		}
	}
	if ceu_is_type(t, parent, .rest_element) {
		// getPreviousTokenStart(id, 1): the comma before the `...`.
		comma_start := x.previous_start(parent)
		if ceu_is_type(t, outer, .array_pattern) {
			if x.has_single_element(outer) {
				return if ceu_is_type(t, ceu_parent(t, outer), .array_pattern) {
					x.fix_nested_array_variable(outer)
				} else {
					x.fix_variables(outer)
				}
			}
			return cenuv_remove(comma_start, x.end(id))
		}
		if ceu_is_type(t, outer, .object_pattern) {
			return cenuv_remove(comma_start, x.end(id))
		}
		if cenuv_is_function(t, outer) {
			return if x.count(outer, .params) == 1 {
				x.remove(parent)
			} else {
				x.remove_with_previous(parent)
			}
		}
	}
	if ceu_is_type(t, parent, .assignment_pattern) {
		if ceu_is_type(t, outer, .array_pattern) {
			return x.fix_nested_array_variable(parent)
		}
		pattern := ceu_parent(t, outer)
		if ceu_is_type(t, pattern, .object_pattern) {
			if x.count(pattern, .properties) == 1 {
				return if ceu_is_type(t, ceu_parent(t, pattern), .array_pattern) {
					x.fix_nested_array_variable(pattern)
				} else {
					x.fix_variables(pattern)
				}
			}
			if x.before(outer) == '{' && x.after(outer) == ',' {
				return x.remove_with_next(outer)
			}
			return x.remove_with_previous(outer)
		}
		if cenuv_is_function(t, outer) {
			return x.fix_function_parameters(parent)
		}
	}
	if (ceu_is_type(t, parent, .function_declaration) && ceu_child(t, parent, .id) == id)
		|| ceu_is_type(t, parent, .class_declaration) {
		if x.is_not_safe_to_remove(x.end(parent), x.tokens.before(x.start(parent), false)) {
			return []Fix{}
		}
		return x.remove(parent)
	}
	if ceu_is_type(t, outer, .import_declaration) {
		if fixes := x.fix_import(id, parent, outer) {
			return fixes
		}
	}
	if ceu_is_type(t, parent, .catch_clause) {
		return []Fix{}
	}
	// `[a, b]`, but the comma before a parameter without parentheses, `foo(a, b => {})`, is of the list
	// around the function.
	if before == ',' && after != '=>' {
		return x.remove_with_previous(id)
	}
	if after == ',' {
		if before == '(' {
			return x.remove_with_comma(id)
		}
		if before == '{' {
			return x.remove_with_next(id)
		}
	}
	if ceu_is_type(t, parent, .arrow_function_expression) && x.count(parent, .params) == 1
		&& after != ')' {
		return [fix_replace_range(x.start(id), x.end(id), '()')]
	}
	return x.remove(id)
}

// fix_import is what handleFixes does with the specifier of an import, none for another node.
fn (x &CenuvCtx) fix_import(id int, specifier int, declaration int) ?[]Fix {
	t := x.t
	specifiers := t.list(declaration, .specifiers) or { []int{} }
	named := specifiers.filter(t.typ(it) == .import_specifier).len
	source := x.start(ceu_child(t, declaration, .source))
	match t.typ(specifier) {
		.import_default_specifier {
			if specifiers.len == 1 {
				return cenuv_remove(x.start(specifier), source)
			}
			return x.remove_with_next(id)
		}
		.import_namespace_specifier {
			if specifiers.any(t.typ(it) == .import_default_specifier) {
				return x.remove_with_previous(specifier)
			}
			return cenuv_remove(x.start(specifier), source)
		}
		.import_specifier {
			if named > 1 {
				return if x.before(specifier) == '{' {
					x.remove_with_next(specifier)
				} else {
					x.remove_with_previous(specifier)
				}
			}
			if !specifiers.any(t.typ(it) == .import_default_specifier) {
				return x.remove(declaration)
			}
			// `import foo, { a } from 'module'` becomes `import foo from 'module'`.
			brace := x.tokens.before(x.start(specifier), false)?
			comma := x.tokens.before(brace.start, false)?
			mut pieces := [[comma.start, comma.end], [brace.start, brace.end],
				[x.start(specifier), x.end(specifier)]]
			mut closing := x.tokens.after(x.end(specifier), false)?
			for x.text(closing) != '}' {
				if x.text(closing) == ',' && pieces.len == 3 {
					pieces << [closing.start, closing.end]
				}
				closing = x.tokens.after(closing.end, false)?
			}
			pieces << [closing.start, closing.end]
			return x.remove_preserving_comments(pieces)
		}
		else {
			return none
		}
	}
}

// cenuv_const_tag_fixes is what fixVariables does with the declarator of each `{@const}` tag of a .svelte
// file, by its offset in the lint code: its parent is the tag, which goes whole when nothing comes after
// it, or nothing before. Next to anything else it is not safe to remove. At the offsets of the file.
fn (mut c Checker) cenuv_const_tag_fixes() map[int][]Fix {
	mut fixes := map[int][]Fix{}
	if !c.is_svelte() || c.svelte.doc.lint_const_tags.len == 0 {
		return fixes
	}
	doc := c.svelte.doc
	tags := c.sv_snodes_of(.const_tag)
	for declarator in doc.lint_const_tags {
		fixes[declarator] = []Fix{}
		at := doc.lint_to_file(declarator, false)
		for tag in tags {
			start, end := doc.nodes[tag].start, doc.nodes[tag].end
			if at < start || at >= end {
				continue
			}
			safe := if next := c.sv_token_after(end, false) {
				if next.typ == 'String' {
					false
				} else if before := c.sv_token_before(start, false) {
					sv_is_punctuator(before, ';') || sv_is_punctuator(before, '{')
				} else {
					true
				}
			} else {
				true
			}
			if safe {
				fixes[declarator] = cenuv_remove(start, end)
			}
		}
	}
	return fixes
}

// cenuv_svelte_fixes is what handleFixes does with a name whose parent is a block or a directive of a
// Svelte template (`{#each list as item, index}`, `{#snippet name()}`, `let:item`): only the tokens of
// the file around it count. The parameters of the lint code's wrapper have others.
fn (c &Checker) cenuv_svelte_fixes(x &CenuvCtx, id int) []Fix {
	start := c.svelte.doc.lint_to_file(x.start(id), false)
	end := c.svelte.doc.lint_to_file(x.end(id), true)
	if start < 0 || end < 0 {
		return []Fix{}
	}
	before := c.sv_token_before(start, false) or { return cenuv_remove(start, end) }
	after := c.sv_token_after(end, false) or { return cenuv_remove(start, end) }
	if sv_is_punctuator(before, ',') {
		return cenuv_remove(before.start, end)
	}
	if sv_is_punctuator(after, ',') && sv_is_punctuator(before, '(') {
		// removeCommaAfter keeps the comments between them.
		if c.sv_tokens_between(end, after.start, true).len > 0 {
			return [fix_remove_range(start, end), fix_remove_range(after.start, after.end)]
		}
		return cenuv_remove(start, after.end)
	}
	return cenuv_remove(start, end)
}
