module rules

import estree
import json2
import treesitter { Ident }

// What the ports of the `react/*` rules on elements and their layout share (eslint-plugin-react
// 7.37.5: props.js, ast.js, jsx.js, getTokenBeforeClosingBracket.js).

// rea_options are the options of a rule when the first one is an object, none of them otherwise.
fn rea_options(options []json2.Any) map[string]json2.Any {
	if options.len > 0 {
		first := options[0]
		if first is map[string]json2.Any {
			return first
		}
	}
	return map[string]json2.Any{}
}

// rea_flag is a boolean option, with its default.
fn rea_flag(options map[string]json2.Any, key string, default_value bool) bool {
	value := options[key] or { return default_value }
	return if value is bool { value } else { default_value }
}

// rea_text_option is a text option, with its default (that of '' too).
fn rea_text_option(options map[string]json2.Any, key string, default_value string) string {
	value := rea_json_string(options[key] or { json2.Any('') })
	return if value == '' { default_value } else { value }
}

// rea_first_text is the first option when it is a text, with its default.
fn rea_first_text(options []json2.Any, default_value string) string {
	if options.len > 0 {
		first := options[0]
		if first is string {
			return if first == '' { default_value } else { first }
		}
	}
	return default_value
}

// rea_point is a `loc` without an end.
fn rea_point(offset int) Ident {
	return Ident{
		start_byte: offset
	}
}

fn rea_line_of(t &estree.EsTree, offset int) int {
	line, _ := t.line_column(offset)
	return line
}

fn rea_column_of(t &estree.EsTree, offset int) int {
	_, column := t.line_column(offset)
	return column
}

fn rea_start_line(t &estree.EsTree, node int) int {
	return rea_line_of(t, t.nodes[node].start)
}

fn rea_end_line(t &estree.EsTree, node int) int {
	return rea_line_of(t, t.nodes[node].end)
}

fn rea_is_multiline(t &estree.EsTree, node int) bool {
	return rea_start_line(t, node) != rea_end_line(t, node)
}

// rea_line_start is the offset of the first character of the line of an offset.
fn rea_line_start(t &estree.EsTree, offset int) int {
	return t.line_starts[rea_line_of(t, offset) - 1]
}

// rea_line_text is sourceCode.lines[line - 1], without its line break.
fn rea_line_text(t &estree.EsTree, line int) string {
	starts := if t.text_lines.len > 0 { t.text_lines } else { t.line_starts }
	start := starts[line - 1]
	mut end := if line < starts.len { starts[line] } else { t.src.len }
	text := t.src[start..end]
	for line_break in ['\r\n', '\n', '\r', ' ', ' '] {
		if line < starts.len && text.ends_with(line_break) {
			end -= line_break.len
			break
		}
	}
	return t.src[start..end]
}

// rea_line_before is `sourceCode.lines[line - 1].slice(0, column)` for the place of a node.
fn rea_line_before(t &estree.EsTree, offset int) string {
	line, column := t.line_column(offset)
	units := utf16_units(rea_line_text(t, line))
	return utf16_to_string(units[..if column < units.len { column } else { units.len }])
}

// rea_is_blank is `/^\s*$/.test(text)`.
fn rea_is_blank(text string) bool {
	return js_trim(text) == ''
}

// rea_leading_space is the white space a text starts with, and rea_trailing_space the one it ends
// with (the whole of a blank one).
fn rea_leading_space(text string) string {
	mut end := 0
	for r in text.runes_iterator() {
		if !is_js_space(r) {
			break
		}
		end += r.length_in_bytes()
	}
	return text[..end]
}

fn rea_trailing_space(text string) string {
	runes := text.runes()
	mut start := runes.len
	for start > 0 && is_js_space(runes[start - 1]) {
		start--
	}
	return runes[start..].string()
}

// rea_attribute_name is `attribute.name.name` in the text of a message: that of `a:b` is a node.
fn rea_attribute_name(t &estree.EsTree, attribute int) string {
	name := rh_child(t, attribute, .name)
	return if rh_is(t, name, .jsx_namespaced_name) {
		'[object Object]'
	} else {
		rea_name_or_undefined(t, name)
	}
}

// rea_element_name is `element.openingElement.name.name` when it is a text, '' otherwise.
fn rea_element_name(t &estree.EsTree, element int) string {
	return rh_name(t, rh_child(t, rh_child(t, element, .opening_element), .name))
}

// rea_children are the children of a JSXElement or a JSXFragment.
fn rea_children(t &estree.EsTree, node int) []int {
	return t.list(node, .children) or { []int{} }
}

// rea_is_text: a child that is a text.
fn rea_is_text(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .jsx_text) || rh_is(t, node, .literal)
}

// rea_child_value is the `value` of a text child, its entities decoded.
fn rea_child_value(t &estree.EsTree, node int) string {
	return t.string_of(node, .value) or { '' }
}

// rea_first_in_line is getFirstNodeInLine: the token before an offset that is no white space after a
// line break; none at the start of the file, where ESLint throws.
fn (f &ReaFile) first_in_line(offset int) ?SourceToken {
	mut at := offset
	for {
		token := f.tokens.before(at, false)?
		if token.kind != .jsx_text
			|| !rea_is_blank(f.t.src[token.start..token.end].all_after_last('\n')) {
			return token
		}
		at = token.start
	}
	return none
}

// is_first_in_line is isNodeFirstInLine.
fn (f &ReaFile) is_first_in_line(node int) bool {
	token := f.first_in_line(f.t.nodes[node].start) or { return true }
	return rea_start_line(f.t, node) != rea_line_of(f.t, token.end)
}

// first_definition is the node of the first definition of the variable of that name
// (getVariableFromContext and `defs[0].node`), -1 for none.
fn (f &ReaFile) first_definition(node int, name string) int {
	if name == '' {
		return -1
	}
	v := f.variable_named(node, name)
	if v < 0 || f.tree.variables[v].defs.len == 0 {
		return -1
	}
	return f.def_node(f.tree.variables[v].defs[0])
}

// rea_arguments are the arguments of a call.
fn rea_arguments(t &estree.EsTree, call int) []int {
	return t.list(call, .arguments) or { []int{} }
}

// rea_find_property is the first property of an object literal whose key is an identifier of that
// name, computed or not; -1 for none.
fn rea_find_property(t &estree.EsTree, object int, name string) int {
	for property in t.list(object, .properties) or { []int{} } {
		if rh_name(t, rh_child(t, property, .key)) == name {
			return property
		}
	}
	return -1
}

// rea_value_or_null is String(node.value) of a Literal.
fn rea_value_or_null(t &estree.EsTree, node int) string {
	return rea_value_text(t, node) or { 'null' }
}

fn rea_spaces(count int) string {
	return if count > 0 { ' '.repeat(count) } else { '' }
}

// option_object_of is an OptionObject of options a schema has checked, with any key.
fn option_object_of(rule string, options []json2.Any) OptionObject {
	return OptionObject{
		rule:   rule
		values: rea_options(options)
	}
}

// rea_before_closing_bracket is getTokenBeforeClosingBracket: the last attribute of a
// JSXOpeningElement, or its name.
fn rea_before_closing_bracket(t &estree.EsTree, opening int) int {
	attributes := jau_attributes(t, opening)
	return if attributes.len == 0 { rh_child(t, opening, .name) } else { attributes.last() }
}

// is_parenthesized is isParenthesized: a node between a `(` and a `)`.
fn (f &ReaFile) is_parenthesized(node int) bool {
	previous := f.tokens.before(f.t.nodes[node].start, false) or { return false }
	next := f.tokens.after(f.t.nodes[node].end, false) or { return false }
	return f.t.src[previous.start..previous.end] == '(' && f.t.src[next.start..next.end] == ')'
}

// space_between is isSpaceBetweenTokens for what ends at `left` and what starts at `right`: white
// space between two tokens, or a text of an element that has some.
fn (f &ReaFile) space_between(left int, right int) bool {
	if right < left {
		return false
	}
	return f.tokens.is_space_between(left, right) || f.tokens.inside(left, right, true).any(it.kind == .jsx_text && f.t.src[it.start..it.end].runes().any(is_js_space(it)))
}

// token_value is the `value` of a token or a comment.
fn (f &ReaFile) token_value(token SourceToken) string {
	text := f.t.src[token.start..token.end]
	return match token.kind {
		.line_comment { text[2..] }
		.block_comment { text[2..text.len - 2] }
		else { text }
	}
}

// rea_is_fragment is isFragment: `<Fragment>` or `<React.Fragment>`.
fn rea_is_fragment(t &estree.EsTree, element int, pragma string, fragment string) bool {
	name := rh_child(t, rh_child(t, element, .opening_element), .name)
	if rh_is(t, name, .jsx_member_expression) {
		object := rh_child(t, name, .object)
		return rh_is(t, object, .jsx_identifier) && rh_name(t, object) == pragma
			&& rh_name(t, rh_child(t, name, .property)) == fragment
	}
	return rh_is(t, name, .jsx_identifier) && rh_name(t, name) == fragment
}

// rea_integer is an option that is a number, none for any other value.
fn rea_integer(value json2.Any) ?int {
	if value is string || value is bool || value is []json2.Any || value is map[string]json2.Any
		|| value is json2.Null {
		return none
	}
	return value.int()
}
