module rules

import estree
import time
import x.json2

// Port of the `@stylistic/indent-binary-ops` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (a number of spaces, 2 by default, or `"tab"`) and its fixes.

const sibo_messages = {
	'wrongIndentation': 'Expected indentation of {{expected}}'
}

const sibo_excluded_keywords = ['typeof', 'instanceof', 'this']

const sibo_assignment_operators = ['=', '+=', '-=', '*=', '/=', '%=', '<<=', '>>=', '>>>=', '|=',
	'^=', '&=', '**=', '||=', '&&=', '??=']

struct SiboOptions {
	tab  bool
	size int
}

fn sibo_options(given []json2.Any) !SiboOptions {
	options := sty_options(given, decoded_default_options(stylistic_indent_binary_ops))
	if sty_option_string(options, 0, '') == 'tab' {
		return SiboOptions{
			tab:  true
			size: 1
		}
	}
	return SiboOptions{
		size: if options.len > 0 { slay_number(options[0]) or { 2 } } else { 2 }
	}
}

struct SiboCtx {
	c       &Checker
	t       &estree.EsTree
	tokens  &SourceTokens
	options SiboOptions
	src     string
	lines   []SlayLine
	// The first token or comment that starts on each line, and the last one that ends on it, as
	// indexes of tokens.all.
	first map[int]int
	last  map[int]int
mut:
	// The indentation the reports give to the lines.
	fixed    map[int]string
	findings []Finding
}

fn (mut c Checker) lint_stylistic_indent_binary_ops(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := sibo_options(c.rule_options(stylistic_indent_binary_ops))!
	t, tokens := c.file_view(c.es_tree(root, abs_path) or { return []Finding{} })
	mut first := map[int]int{}
	mut last := map[int]int{}
	for i, token in tokens.all {
		start_line := slay_line(t, token.start)
		if start_line !in first {
			first[start_line] = i
		}
		last[slay_line(t, token.end)] = i
	}
	src := c.file_text()
	mut x := SiboCtx{
		c:       c
		t:       t
		tokens:  tokens
		options: options
		src:     src
		lines:   slay_lines(src)
		first:   first
		last:    last
	}
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		match t.typ(node) {
			.binary_expression, .logical_expression {
				stats.checked++
				x.check(node, t.node(node, .right) or { continue })
			}
			.ts_intersection_type, .ts_union_type {
				types := t.list(node, .types) or { []int{} }
				if types.len <= 1 {
					continue
				}
				stats.checked++
				for typ in types {
					x.check(node, typ)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return x.findings
}

// indent_of_line ports getIndentOfLine.
fn (x &SiboCtx) indent_of_line(line int) string {
	if fixed := x.fixed[line] {
		return fixed
	}
	if line < 1 || line > x.lines.len {
		return ''
	}
	text := x.src[x.lines[line - 1].start..x.lines[line - 1].end]
	return text[..slay_space_prefix(text)]
}

// target_indent ports getTargetIndent.
fn (x &SiboCtx) target_indent(indent string, add bool, subtract bool) string {
	if add && !subtract {
		return indent + if x.options.tab { '\t' } else { ' '.repeat(x.options.size) }
	}
	if !add && subtract {
		runes := indent.runes()
		return if runes.len > x.options.size { runes[x.options.size..].string() } else { '' }
	}
	return indent
}

// closes_more_parens ports isGreaterThanCloseBracketOfLine: more `)` than `(` start on the line.
fn (x &SiboCtx) closes_more_parens(line int) bool {
	mut opened := 0
	mut closed := 0
	from := x.first[line] or { return false }
	for token in x.tokens.all[from..] {
		if slay_line(x.t, token.start) != line {
			break
		}
		match x.c.slay_token_value(token) {
			'(' { opened++ }
			')' { closed++ }
			else {}
		}
	}
	return opened < closed
}

// is_type_keyword_of_node ports isTypeKeywordOfNode: the token is the `type` of a type alias the
// node is in.
fn (x &SiboCtx) is_type_keyword_of_node(token SourceToken, node int) bool {
	mut parent := x.t.nodes[node].parent
	for parent >= 0 {
		if x.t.typ(parent) == .ts_type_alias_declaration {
			id := x.t.node(parent, .id) or { -1 }
			if id >= 0 {
				if before := x.tokens.before(x.t.nodes[id].start, false) {
					if before.start == token.start {
						return true
					}
				}
			}
		}
		parent = x.t.nodes[parent].parent
	}
	return false
}

// check ports handler.
fn (mut x SiboCtx) check(node int, right int) {
	t := x.t
	if t.nodes[node].start < 0 || t.nodes[right].start < 0 || slay_is_single_line(t, node) {
		return
	}
	all := x.tokens.tokens
	right_index := source_tokens_index(all, t.nodes[right].start)
	mut index := right_index - 1
	if right_index >= all.len || index < 0 {
		return
	}
	mut token_right := all[right_index]
	mut operator := all[index]
	parent_start := t.nodes[t.nodes[right].parent].start
	for x.c.slay_token_value(operator) == '(' {
		token_right = operator
		index--
		if index < 0 {
			return
		}
		operator = all[index]
		if operator.start <= parent_start {
			return
		}
	}
	// The rule fails without a token there: a type assertion at the very start of the file.
	if index < 1 {
		return
	}
	token_left := all[index - 1]
	right_line := slay_line(t, token_right.start)
	if right_line == slay_line(t, token_left.end) {
		return
	}
	left_line := slay_line(t, token_left.start)
	first_index := x.first[left_line] or { return }
	first := x.tokens.all[first_index]
	first_value := x.c.slay_token_value(first)
	mut last_value := ''
	if last := x.last[left_line] {
		last_value = x.c.slay_token_value(x.tokens.all[last])
	}
	closes_more := last_value == ')' && x.closes_more_parens(left_line)
	is_member_chain_close := closes_more && first_value in ['.', '?.']
	mut add := (first.kind == .keyword && first_value !in sibo_excluded_keywords)
		|| (first.kind == .identifier && first_value == 'type'
			&& x.is_type_keyword_of_node(first, node))
		|| last_value in [':', '[', '(', '<'] || last_value in sibo_assignment_operators
	if !add {
		if before := x.tokens.before(t.nodes[node].start, false) {
			value := x.c.slay_token_value(before)
			add = (value in ['[', '(', '{', '=>', ':'] || value in sibo_assignment_operators)
				&& left_line == slay_line(t, before.start)
		}
	}
	subtract := closes_more && first_value !in [']', ')', '}'] && !is_member_chain_close
	indent_left := x.indent_of_line(if is_member_chain_close {
		slay_line(t, t.nodes[node].start)
	} else {
		left_line
	})
	indent_right := x.indent_of_line(right_line)
	target := x.target_indent(indent_left, add, subtract)
	if target == indent_right || right_line > x.lines.len {
		return
	}
	length := target.runes().len
	unit := if x.options.tab { 'tab' } else { 'space' }
	plural := if length == 1 { '' } else { 's' }
	line := x.lines[right_line - 1]
	end := slay_offset_at(x.src, line, indent_right.runes().len)
	x.findings << Finding{
		stmt:       x.c.position_range(line.start, end)
		message_id: 'wrongIndentation'
		data:       {
			'expected': '${length} ${unit}${plural}'
		}
		text_loc:   true
		has_fix:    true
		fix:        fix_replace_range(line.start, end, target)
	}
	x.fixed[right_line] = target
}
