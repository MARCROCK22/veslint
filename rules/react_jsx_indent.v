module rules

import estree
import json2
import time
import treesitter { Ident }

// Port of the `react/jsx-indent` rule of eslint-plugin-react 7.37.5: the indentation of the tags and
// what is between them.

const rjin_messages = {
	'wrongIndent': 'Expected indentation of {{needed}} {{type}} {{characters}} but found {{gotten}}.'
}

struct RjinRule {
	f               &ReaFile
	tab             bool
	size            int
	attributes      bool // checkAttributes
	indent_logicals bool // indentLogicalExpressions
mut:
	findings []Finding
}

// rjin_indent is getNodeIndent: of the line a node starts in, or of its last one.
fn (r &RjinRule) rjin_indent(start int, end int, last_line bool) int {
	t := r.f.t
	text := t.src[rea_line_start(t, start)..end]
	line := if last_line { text.all_after_last('\n') } else { text.all_before('\n') }
	return line.len - line.trim_left(if r.tab { '\t' } else { ' ' }).len
}

fn (r &RjinRule) rjin_node_indent(node int) int {
	return r.rjin_indent(r.f.t.nodes[node].start, r.f.t.nodes[node].end, false)
}

// rjin_report is report; an error is an exception of ESLint's, for an indentation below zero.
fn (mut r RjinRule) rjin_report(stmt Ident, needed int, gotten int, fix Fix) ! {
	if needed < 0 {
		return error('repeat count must be non-negative')
	}
	r.findings << Finding{
		stmt:       stmt
		message_id: 'wrongIndent'
		data:       {
			'needed':     needed.str()
			'type':       if r.tab { 'tab' } else { 'space' }
			'characters': if needed == 1 { 'character' } else { 'characters' }
			'gotten':     gotten.str()
		}
		has_fix:    true
		fix:        fix
	}
}

fn (r &RjinRule) rjin_blank(count int) string {
	return if count > 0 { (if r.tab { '\t' } else { ' ' }).repeat(count) } else { '' }
}

// rjin_is_right is isRightInLogicalExp.
fn (r &RjinRule) rjin_is_right(node int) bool {
	t := r.f.t
	parent := t.nodes[node].parent
	above := if parent >= 0 { t.nodes[parent].parent } else { -1 }
	return !r.indent_logicals && rh_is(t, above, .logical_expression)
		&& rh_child(t, above, .right) == parent
}

// rjin_is_alternate is isAlternateInConditionalExp.
fn (r &RjinRule) rjin_is_alternate(node int) bool {
	t := r.f.t
	parent := t.nodes[node].parent
	above := if parent >= 0 { t.nodes[parent].parent } else { -1 }
	if !rh_is(t, above, .conditional_expression) || rh_child(t, above, .alternate) != parent {
		return false
	}
	previous := r.f.tokens.before(t.nodes[node].start, false) or { return false }
	return t.src[previous.start..previous.end] != '('
}

// rjin_check is checkNodesIndent.
fn (mut r RjinRule) rjin_check(c &Checker, node int, indent int) ! {
	found := r.rjin_node_indent(node)
	if found == indent || !r.f.is_first_in_line(node)
		|| (found - indent == r.size && r.rjin_is_right(node)) {
		return
	}
	start := r.f.t.nodes[node].start
	r.rjin_report(c.es_tree_position(r.f.t, node), indent, found, Fix{
		start: rea_line_start(r.f.t, start)
		end:   start
		text:  r.rjin_blank(indent)
	})!
}

// rjin_anchor is the node or the token whose indentation an opening tag is compared with.
fn (r &RjinRule) rjin_anchor(opening int) ?(int, int) {
	f := r.f
	t := f.t
	mut token := f.tokens.before(t.nodes[opening].start, false)?
	mut node := -1
	text := t.src[token.start..token.end]
	if token.kind == .jsx_text || (token.kind == .punctuator && text == ',') {
		node = sty_node_by_range_index(t, token.start)
		if rea_is_text(t, node) {
			node = t.nodes[node].parent
		}
	} else if token.kind == .punctuator && text == ':' {
		for {
			token = f.tokens.before(token.start, false)?
			if token.kind != .punctuator || t.src[token.start..token.end] == '/' {
				break
			}
		}
		node = sty_node_by_range_index(t, token.start)
		for t.nodes[node].parent >= 0
			&& !rh_is(t, t.nodes[node].parent, .conditional_expression) {
			node = t.nodes[node].parent
		}
	}
	if rh_is(t, node, .jsx_expression_container) {
		node = rh_child(t, node, .expression)
	}
	if node >= 0 {
		return t.nodes[node].start, t.nodes[node].end
	}
	return token.start, token.end
}

// rjin_check_opening is handleOpeningElement.
fn (mut r RjinRule) rjin_check_opening(c &Checker, node int) ! {
	t := r.f.t
	start, end := r.rjin_anchor(node) or { return }
	same := rea_line_of(t, start) == rea_start_line(t, node) || r.rjin_is_right(node)
		|| r.rjin_is_alternate(node)
	r.rjin_check(c, node, r.rjin_indent(start, end, false) + if same { 0 } else { r.size })!
}

// rjin_check_attribute is handleAttribute: the end of its expression.
fn (mut r RjinRule) rjin_check_attribute(c &Checker, node int) ! {
	f := r.f
	t := f.t
	value := rh_child(t, node, .value)
	if !r.attributes || !rh_is(t, value, .jsx_expression_container) {
		return
	}
	name := rh_child(t, node, .name)
	token := f.first_in_line(t.nodes[value].end - 1) or { return }
	before := f.first_in_line(token.start) or { return }
	line := rea_line_of(t, token.start)
	indent := if rea_start_line(t, name) == line { 0 } else { r.rjin_node_indent(name) }
	found := r.rjin_indent(token.start, token.end, false)
	if found != indent && line != rea_line_of(t, before.end) {
		r.rjin_report(c.position_range(token.start, token.end), indent, found, Fix{
			start: rea_line_start(t, token.start)
			end:   token.start
			text:  r.rjin_blank(indent)
		})!
	}
}

// rjin_line_indents are the indentations of the lines of a text that have something, and the text
// with that of `indent`. Those of a line: the tabs or the spaces it starts with.
fn (r &RjinRule) rjin_line_indents(text string, indent string) ([]int, string) {
	mut found := []int{}
	mut out := ''
	mut from := 0
	for i := 0; i < text.len; i++ {
		if text[i] != `\n` {
			continue
		}
		blank := text[i + 1..].len - text[i + 1..].trim_left(' \t').len
		rest := text[i + 1 + blank..]
		if rest == '' || rea_leading_space(rest) != '' {
			continue
		}
		own := text[i + 1..]
		found << own.len - own.trim_left(if r.tab { '\t' } else { ' ' }).len
		out += text[from..i + 1] + indent
		from = i + 1 + blank
	}
	return found, out + text[from..]
}

// rjin_check_text is handleLiteral: the lines of a text.
fn (mut r RjinRule) rjin_check_text(c &Checker, node int) ! {
	t := r.f.t
	indent := r.rjin_node_indent(t.nodes[node].parent) + r.size
	found, _ := r.rjin_line_indents(rea_child_value(t, node), '')
	if found.all(it == indent) {
		return
	}
	_, fixed := r.rjin_line_indents(r.f.text(node), r.rjin_blank(indent))
	for gotten in found {
		r.rjin_report(c.es_tree_position(t, node), indent, gotten, Fix{
			start: t.nodes[node].start
			end:   t.nodes[node].end
			text:  fixed
		})!
	}
}

// rjin_check_return is the one of a ReturnStatement: its last line is as its first one.
fn (mut r RjinRule) rjin_check_return(c &Checker, node int) ! {
	t := r.f.t
	if !rea_is_jsx(t, rh_child(t, node, .argument)) {
		return
	}
	mut function := t.nodes[node].parent
	for function >= 0 && t.typ(function) !in [.function_declaration, .function_expression] {
		function = t.nodes[function].parent
	}
	if function < 0 {
		return
	}
	start := t.nodes[node].start
	end := t.nodes[node].end
	opening := r.rjin_node_indent(node)
	closing := r.rjin_indent(start, end, true)
	if opening == closing {
		return
	}
	text := t.src[start..end]
	last := start + text.len - text.all_after_last('\n').len
	_, fixed := r.rjin_line_indents(t.src[last - 1..end], r.rjin_blank(opening))
	r.rjin_report(c.es_tree_position(t, node), opening, closing, Fix{
		start: last - 1
		end:   end
		text:  fixed
	})!
}

fn (mut c Checker) lint_react_jsx_indent(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_indent)
	first := if options.len > 0 { options[0] } else { json2.Any(json2.null) }
	given := if options.len > 1 { rea_options(options[1..]) } else { map[string]json2.Any{} }
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	tab := rea_json_string(first) == 'tab'
	mut r := RjinRule{
		f:               f
		tab:             tab
		size:            if tab { 1 } else { rea_integer(first) or { 4 } }
		attributes:      rea_flag(given, 'checkAttributes', false)
		indent_logicals: rea_flag(given, 'indentLogicalExpressions', false)
	}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		match t.typ(node) {
			.jsx_opening_element, .jsx_opening_fragment {
				r.rjin_check_opening(c, node) or { return [] }
			}
			.jsx_closing_element, .jsx_closing_fragment {
				opening := rjin_opening(t, t.nodes[node].parent)
				r.rjin_check(c, node, r.rjin_node_indent(opening)) or { return [] }
			}
			.jsx_attribute {
				r.rjin_check_attribute(c, node) or { return [] }
			}
			.jsx_expression_container {
				indent := r.rjin_node_indent(t.nodes[node].parent) + r.size
				r.rjin_check(c, node, indent) or { return [] }
			}
			.jsx_text {
				r.rjin_check_text(c, node) or { return [] }
			}
			.return_statement {
				r.rjin_check_return(c, node) or { return [] }
			}
			else {
				continue
			}
		}

		stats.checked++
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}

fn rjin_opening(t &estree.EsTree, element int) int {
	opening := rh_child(t, element, .opening_element)
	return if opening >= 0 { opening } else { rh_child(t, element, .opening_fragment) }
}
