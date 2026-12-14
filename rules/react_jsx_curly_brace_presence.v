module rules

import estree
import time

// Port of the `react/jsx-curly-brace-presence` rule of eslint-plugin-react 7.37.5: the curly braces
// around the texts of props and children.

const rjcp_messages = {
	'unnecessaryCurly': 'Curly braces are unnecessary here.'
	'missingCurly':     'Need to wrap this literal in a JSX expression.'
}

fn rjcp_has_line_break(text string) bool {
	return text.contains_any('\n\r') || text.contains(' ') || text.contains(' ')
}

// rjcp_entity is the end of the HTML entity that starts at an offset: `/&[A-Za-z\d#]+;/`.
fn rjcp_entity(text string, start int) ?int {
	if text[start] != `&` {
		return none
	}
	mut end := start + 1
	for end < text.len && (text[end].is_alnum() || text[end] == `#`) {
		end++
	}
	return if end > start + 1 && end < text.len && text[end] == `;` { end + 1 } else { none }
}

// rjcp_split cuts a text at its HTML entities: the words, one more than the entities.
fn rjcp_split(text string) ([]string, []string) {
	mut words := []string{}
	mut entities := []string{}
	mut from := 0
	mut i := 0
	for i < text.len {
		if end := rjcp_entity(text, i) {
			words << text[from..i]
			entities << text[i..end]
			from = end
			i = end
		} else {
			i++
		}
	}
	words << text[from..]
	return words, entities
}

// rjcp_is_only_entities is containsOnlyHtmlEntities.
fn rjcp_is_only_entities(raw string) bool {
	words, _ := rjcp_split(raw)
	return rea_is_blank(words.join(''))
}

// rjcp_must_escape is needToEscapeCharacterForJSX.
fn rjcp_must_escape(raw string, in_attribute bool) bool {
	_, entities := rjcp_split(raw)
	return raw.contains('\\') || entities.len > 0 || (!in_attribute && raw.contains_any('{<>}'))
}

fn rjcp_has_outer_space(text string) bool {
	return rea_leading_space(text) != '' || rea_trailing_space(text) != ''
}

// rjcp_is_blank_expression is containsWhitespaceExpression.
fn rjcp_is_blank_expression(t &estree.EsTree, child int) bool {
	if !rh_is(t, child, .jsx_expression_container) {
		return false
	}
	value := rea_string_value(t, rh_child(t, child, .expression)) or { return false }
	return value != '' && rea_is_blank(value)
}

// rjcp_siblings is getAdjacentSiblings.
fn rjcp_siblings(node int, children []int) []int {
	at := children.index(node)
	mut out := []int{}
	if at > 0 {
		out << children[at - 1]
	}
	if at >= 0 && at < children.len - 1 {
		out << children[at + 1]
	}
	return out
}

// rjcp_wrap is wrapWithCurlyBraces: each line of a text in its braces, its entities out of them.
fn rjcp_wrap(raw string) string {
	if !rjcp_has_line_break(raw) {
		return '{${js_json_quote(raw)}}'
	}
	mut lines := []string{}
	for line in raw.split('\n') {
		if rea_is_blank(line) {
			lines << line
			continue
		}
		space := rea_leading_space(line)
		words, entities := rjcp_split(line[space.len..])
		mut out := space
		for i, word in words {
			if word != '' {
				out += '{${js_json_quote(word)}}'
			}
			if i < entities.len {
				out += entities[i]
			}
		}
		lines << out
	}
	return lines.join('\n')
}

struct RjcpRule {
	f        &ReaFile
	props    string
	children string
	elements string // propElementValues
}

// rjcp_is_unnecessary is shouldCheckForUnnecessaryCurly and lintUnnecessaryCurly.
fn (r &RjcpRule) rjcp_is_unnecessary(node int) bool {
	t := r.f.t
	parent := t.nodes[node].parent
	expression := rh_child(t, node, .expression)
	kind := rea_typ(t, expression)
	in_attribute := rh_is(t, parent, .jsx_attribute)
	if in_attribute {
		if r.props != 'never' || kind !in [.literal, .template_literal] {
			return false
		}
	} else {
		if r.children != 'never' || !rea_is_jsx(t, parent) {
			return false
		}
		children := rea_children(t, parent)
		siblings := rjcp_siblings(node, children)
		if siblings.any(t.typ(it) == .jsx_expression_container) {
			return false
		}
		if rjcp_is_blank_expression(t, node)
			&& (children.len == 1 || siblings.any(t.typ(it) == .jsx_element)) {
			return false
		}
	}
	if r.f.tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
		return false
	}
	if kind == .template_literal {
		quasis := t.list(expression, .quasis) or { []int{} }
		if quasis.len != 1 {
			return false
		}
		value := t.get(quasis[0], .value)
		return value is estree.TemplateValue && !value.raw.contains('\n')
			&& !rjcp_has_outer_space(value.raw) && !rjcp_must_escape(value.raw, in_attribute)
			&& !value.raw.contains_any('\'"')
	}
	if kind == .literal {
		value := rea_string_value(t, expression) or { return false }
		return ((in_attribute && (value == '' || !rea_is_blank(value)))
			|| !rjcp_has_outer_space(value)) && !value.contains('/*')
			&& !rjcp_must_escape(rh_text(t, expression), in_attribute)
	}
	return rea_is_jsx(t, expression)
}

// rjcp_unwrapped is what the fix of unnecessaryCurly writes.
fn (r &RjcpRule) rjcp_unwrapped(node int) string {
	t := r.f.t
	expression := rh_child(t, node, .expression)
	if rea_is_jsx(t, expression) {
		return r.f.text(expression)
	}
	in_attribute := rh_is(t, t.nodes[node].parent, .jsx_attribute)
	raw := r.f.text(expression)
	inner := raw[1..raw.len - 1]
	if t.typ(expression) == .template_literal {
		return if in_attribute {
			'"${inner}"'
		} else {
			inner.replace('\r', '\n')
		}
	}
	if in_attribute {
		return if inner.contains('"') { raw } else { '"${inner}"' }
	}
	return rea_string_value(t, expression) or { '' }
}

// rjcp_wrapped is what the fix of missingCurly writes, none without a fix.
fn (r &RjcpRule) rjcp_wrapped(node int) ?string {
	t := r.f.t
	raw := r.f.text(node)
	if rea_is_jsx(t, node) {
		return '{${raw}}'
	}
	if !rh_is(t, t.nodes[node].parent, .jsx_attribute) {
		return rjcp_wrap(raw)
	}
	if rjcp_has_line_break(raw) {
		return none
	}
	inner := raw[1..raw.len - 1].replace('\\', '\\\\').replace('\\"', '"').replace('"', '\\"')
	return '{"${inner}"}'
}

fn (mut c Checker) lint_react_jsx_curly_brace_presence(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_curly_brace_presence)
	given := rea_options(options)
	both := rea_first_text(options, 'never')
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	r := RjcpRule{
		f:        f
		props:    rea_text_option(given, 'props', both)
		children: rea_text_option(given, 'children', both)
		elements: rea_text_option(given, 'propElementValues', 'ignore')
	}
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut unnecessary := -1
		mut missing := false
		parent := t.nodes[node].parent
		match t.typ(node) {
			.jsx_element {
				missing = r.elements != 'ignore' && rh_is(t, parent, .jsx_attribute)
				if r.elements == 'never' && rh_is(t, parent, .jsx_expression_container)
					&& rh_is(t, t.nodes[parent].parent, .jsx_attribute) {
					unnecessary = parent
				}
			}
			.jsx_expression_container {
				if r.rjcp_is_unnecessary(node) {
					unnecessary = node
				}
			}
			.literal {
				missing = r.props == 'always' && rh_is(t, parent, .jsx_attribute)
			}
			.jsx_text {
				children := rea_children(t, parent)
				missing = r.children == 'always' && !rjcp_is_only_entities(f.text(node))
					&& !(children.len == 1 && rjcp_is_blank_expression(t, children[0]))
			}
			else {
				continue
			}
		}

		stats.checked++
		if unnecessary >= 0 {
			findings << Finding{
				stmt:       c.es_tree_position(t, unnecessary)
				message_id: 'unnecessaryCurly'
				has_fix:    true
				fix:        Fix{
					start: t.nodes[unnecessary].start
					end:   t.nodes[unnecessary].end
					text:  r.rjcp_unwrapped(unnecessary)
				}
			}
		}
		if missing {
			text := r.rjcp_wrapped(node) or { '' }
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'missingCurly'
				has_fix:    text != ''
				fix:        Fix{
					start: t.nodes[node].start
					end:   t.nodes[node].end
					text:  text
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
