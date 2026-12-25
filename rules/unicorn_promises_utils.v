module rules

import estree

// What several rules of eslint-plugin-unicorn 81.0.2 about promises, resources and modules share.

const unpromises_methods = ['then', 'catch', 'finally']

fn unpromises_name(t &estree.EsTree, node int) string {
	return if un_is_type(t, node, .identifier) { t.string_of(node, .name) or { '' } } else { '' }
}

fn unpromises_flag(t &estree.EsTree, node int, key estree.Key) bool {
	return node >= 0 && (t.flag(node, key) or { false })
}

fn unpromises_child(t &estree.EsTree, node int, key estree.Key) int {
	return if node < 0 { -1 } else { t.node(node, key) or { -1 } }
}

fn unpromises_list(t &estree.EsTree, node int, key estree.Key) []int {
	return if node < 0 { []int{} } else { t.list(node, key) or { []int{} } }
}

// unpromises_line_prefix is `sourceCode.lines[line - 1].slice(0, column)` for the place of an offset of
// the tree: the text of the file before it in its line.
fn (c &Checker) unpromises_line_prefix(offset int) string {
	text := c.file_text()
	mut at := c.file_offset(offset, false)
	if at > text.len {
		at = text.len
	}
	return text[un_line_start(text, at)..at]
}

// unpromises_trailing_space is the white space a text ends with (`/\s*$/`): with the prefix of a line,
// getIndentString.
fn unpromises_trailing_space(prefix string) string {
	runes := prefix.runes()
	mut i := runes.len
	for i > 0 && is_js_space(runes[i - 1]) {
		i--
	}
	return runes[i..].string()
}

// unpromises_line_indent_at ports getLineIndentAtIndex: what is before the offset in its line, if it is
// only white space.
fn (c &Checker) unpromises_line_indent_at(offset int) ?string {
	prefix := c.unpromises_line_prefix(offset)
	return if js_trim(prefix) == '' { prefix } else { none }
}

// unpromises_ancestor_starts are the offsets where the ancestors of a node start, from the inside out.
// In a .svelte file they go on with the nodes of the document, up to its Program.
fn (c &Checker) unpromises_ancestor_starts(t &estree.EsTree, node int) []int {
	mut starts := []int{}
	mut ancestor := t.nodes[node].parent
	for ancestor >= 0 && ancestor !in t.foreign {
		start := t.nodes[ancestor].start
		if !c.is_svelte() {
			starts << start
		} else if ancestor != t.root && c.svelte.doc.lint_to_file(start, false) >= 0 {
			starts << start
		}
		ancestor = t.nodes[ancestor].parent
	}
	if c.is_svelte() {
		at := c.file_offset(t.nodes[node].start, false)
		mut outer := c.svelte.doc.nodes.filter(it.start <= at && at < it.end).map(it.start)
		outer.sort(b < a)
		starts << outer
		starts << 0
	}
	return starts
}

// unpromises_trim_end ports String#trimEnd.
fn unpromises_trim_end(text string) string {
	return text[..text.len - unpromises_trailing_space(text).len]
}

// unpromises_svelte_parentheses is where the parentheses around the expression of a tag of a Svelte
// template are in the file, for an expression in some: the lint code has it in parentheses of its own.
fn (c &Checker) unpromises_svelte_parentheses(t &estree.EsTree, tokens &SourceTokens, node int) ?(int, int) {
	if !c.is_svelte() {
		return none
	}
	doc := c.svelte.doc
	start, _ := c.un_parenthesized_range(t, tokens, node)
	if start == t.nodes[node].start || doc.lint_to_file(start, false) >= 0 {
		return none
	}
	mut from := doc.lint_to_file(t.nodes[node].start, false)
	mut to := doc.lint_to_file(t.nodes[node].end, true)
	for from >= 0 && to >= 0 {
		before := c.sv_token_before(from, false) or { break }
		after := c.sv_token_after(to, false) or { break }
		if !sv_is_punctuator(before, '(') || !sv_is_punctuator(after, ')') {
			break
		}
		from = before.start
		to = after.end
	}
	return from, to
}
