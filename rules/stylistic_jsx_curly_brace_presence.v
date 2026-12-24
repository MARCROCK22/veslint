module rules

import estree
import json2
import time

// Port of the `@stylistic/jsx-curly-brace-presence` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`props`, `children` and `propElementValues`, or one value for the first two) and its
// fixes: the curly braces around the texts of props and children. What it does with the text of a
// literal is what eslint-plugin-react's rule does (rjcp_*).

const sjcbp_messages = {
	'unnecessaryCurly': 'Curly braces are unnecessary here.'
	'missingCurly':     'Need to wrap this literal in a JSX expression.'
}

struct SjcbpOptions {
	props    string
	children string
	elements string // propElementValues
}

fn sjcbp_options(options []json2.Any) !SjcbpOptions {
	both := sty_option_string(options, 0, '')
	if both != '' {
		return SjcbpOptions{
			props:    both
			children: both
			elements: 'ignore'
		}
	}
	given := sty_option_object(options, 0)
	return SjcbpOptions{
		props:    rea_text_option(given, 'props', 'never')
		children: rea_text_option(given, 'children', 'never')
		elements: rea_text_option(given, 'propElementValues', 'ignore')
	}
}

struct SjcbpRule {
	f       &SjxFile
	options SjcbpOptions
}

// sjcbp_is_line_break ports isLineBreak: white space with a line break.
fn sjcbp_is_line_break(text string) bool {
	return rjcp_has_line_break(text) && rea_is_blank(text)
}

// should_check_unnecessary ports shouldCheckForUnnecessaryCurly.
fn (r &SjcbpRule) should_check_unnecessary(node int) bool {
	t := r.f.t
	parent := t.nodes[node].parent
	if rh_is(t, parent, .jsx_attribute) {
		return r.options.props == 'never'
			&& rea_typ(t, rh_child(t, node, .expression)) in [.literal, .template_literal]
	}
	if r.options.children != 'never' || !rea_is_jsx(t, parent) {
		return false
	}
	children := rea_children(t, parent)
	// hasAdjacentJsxExpressionContainers: the line breaks between them do not count.
	texts_and_nodes := children.filter(t.typ(it) != .jsx_text
		|| !sjcbp_is_line_break(rea_child_value(t, it)))
	if rjcp_siblings(node, texts_and_nodes).any(t.typ(it) == .jsx_expression_container) {
		return false
	}
	// hasAdjacentJsx: there they do.
	return !rjcp_is_blank_expression(t, node) || (children.len != 1
		&& !rjcp_siblings(node, children).any(t.typ(it) in [.jsx_expression_container, .jsx_element]))
}

// is_unnecessary ports lintUnnecessaryCurly. What would need to be escaped in JSX stays.
fn (r &SjcbpRule) is_unnecessary(node int) bool {
	t := r.f.t
	if r.f.tokens.comments_inside(r.f.start(node), r.f.end(node)).len > 0 {
		return false
	}
	in_attribute := rh_is(t, t.nodes[node].parent, .jsx_attribute)
	expression := rh_child(t, node, .expression)
	match rea_typ(t, expression) {
		.literal {
			value := rea_string_value(t, expression) or { return false }
			return ((in_attribute && (value == '' || !rea_is_blank(value)))
				|| !rjcp_has_outer_space(value)) && !value.contains('/*')
				&& !rjcp_must_escape(r.f.text(expression), in_attribute)
				&& (!in_attribute || !value.contains_any('\'"'))
		}
		.template_literal {
			quasis := t.list(expression, .quasis) or { []int{} }
			if quasis.len != 1 {
				return false
			}
			value := t.get(quasis[0], .value)
			return value is estree.TemplateValue && !value.raw.contains('\n')
				&& !rjcp_has_outer_space(value.raw) && !rjcp_must_escape(value.raw, in_attribute)
				&& !value.cooked.contains_any('\'"')
		}
		.jsx_element, .jsx_fragment {
			return true
		}
		else {
			return false
		}
	}
}

// unwrapped is what the fix of unnecessaryCurly writes.
fn (r &SjcbpRule) unwrapped(node int) string {
	t := r.f.t
	expression := rh_child(t, node, .expression)
	if rea_is_jsx(t, expression) {
		return r.f.text(expression)
	}
	in_attribute := rh_is(t, t.nodes[node].parent, .jsx_attribute)
	if t.typ(expression) == .template_literal {
		quasis := t.list(expression, .quasis) or { return '' }
		value := t.get(quasis[0], .value)
		if value is estree.TemplateValue {
			return if in_attribute { '"${value.raw}"' } else { value.cooked }
		}
		return ''
	}
	if in_attribute {
		raw := r.f.text(expression)
		return '"${raw[1..raw.len - 1]}"'
	}
	return rea_string_value(t, expression) or { '' }
}

// wrapped is what the fix of missingCurly writes, none without a fix.
fn (r &SjcbpRule) wrapped(node int) ?string {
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

fn (c &Checker) sjcbp_unnecessary(r &SjcbpRule, node int) Finding {
	return Finding{
		stmt:       c.es_tree_position(r.f.t, node)
		message_id: 'unnecessaryCurly'
		has_fix:    true
		fix:        fix_replace_range(r.f.start(node), r.f.end(node), r.unwrapped(node))
	}
}

fn (c &Checker) sjcbp_missing(r &SjcbpRule, node int) Finding {
	mut has_fix := true
	text := r.wrapped(node) or {
		has_fix = false
		''
	}
	return Finding{
		stmt:       c.es_tree_position(r.f.t, node)
		message_id: 'missingCurly'
		has_fix:    has_fix
		fix:        fix_replace_range(r.f.start(node), r.f.end(node), text)
	}
}

fn (mut c Checker) lint_stylistic_jsx_curly_brace_presence(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjcbp_options(c.rule_options(stylistic_jsx_curly_brace_presence))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	r := &SjcbpRule{
		f:       f
		options: options
	}
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		match t.typ(node) {
			.jsx_attribute {
				stats.checked++
				value := rh_child(t, node, .value)
				if rh_is(t, value, .jsx_expression_container) {
					if options.elements == 'never'
						&& rh_is(t, rh_child(t, value, .expression), .jsx_element) {
						findings << c.sjcbp_unnecessary(r, value)
					}
				} else if (rh_is(t, value, .jsx_element) && options.elements != 'ignore')
					|| (rh_is(t, value, .literal) && options.props == 'always') {
					findings << c.sjcbp_missing(r, value)
				}
			}
			.jsx_expression_container {
				stats.checked++
				if r.should_check_unnecessary(node) && r.is_unnecessary(node) {
					findings << c.sjcbp_unnecessary(r, node)
				}
			}
			.jsx_element, .jsx_fragment {
				if options.children != 'always' {
					continue
				}
				for child in rea_children(t, node) {
					if rea_is_text(t, child) && !rjcp_is_only_entities(f.text(child)) {
						findings << c.sjcbp_missing(r, child)
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
