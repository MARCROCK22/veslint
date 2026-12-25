module rules

import estree
import time

// Port of the `unicorn/no-incorrect-template-string-interpolation` rule of eslint-plugin-unicorn
// 81.0.2, with its suggestion.

const untxti_messages = {
	'no-incorrect-template-string-interpolation':            'Use `{{correct}}` for template literal interpolation.'
	'no-incorrect-template-string-interpolation/suggestion': 'Replace `{{incorrect}}` with `{{correct}}`.'
}

// untxti_global_properties are those of unb_reserved_identifiers that `reservedIdentifiers()` does not
// have without `includeGlobalProperties`.
const untxti_global_properties = ['globalThis', 'Infinity', 'NaN', 'undefined']

// UntxtiContext is what the expression may be: `import.meta` in a module, and `lexical`, the closest
// `function`, `method` or `class-initializer` ('' for none).
struct UntxtiContext {
	allows_import_meta bool
	lexical            string
}

// UntxtiMatch is a match of `missingDollar` or `missingOpeningBrace`, with its expression.
struct UntxtiMatch {
	start      int
	end        int
	expression string
}

// untxti_lexical_context ports getLexicalContext.
fn untxti_lexical_context(t &estree.EsTree, node int) string {
	mut current := node
	for {
		parent := t.nodes[current].parent
		if parent < 0 {
			break
		}
		is_value := t.node(parent, .value) or { -1 } == current
		if unc_is_non_arrow_function(t, current) {
			is_method := unc_is_class_method_function(t, current)
				|| (t.typ(parent) == .property && is_value && ((t.flag(parent, .method) or { false })
					|| (t.string_of(parent, .kind) or { '' }) != 'init'))
			return if is_method { 'method' } else { 'function' }
		}
		if t.typ(parent) == .static_block
			|| (t.typ(parent) in [.property_definition, .accessor_property] && is_value) {
			return 'class-initializer'
		}
		current = parent
	}
	return ''
}

// untxti_has_valid_root ports hasValidExpressionRoot: the expression can be an interpolation.
fn untxti_has_valid_root(expression string, context UntxtiContext) bool {
	parts := expression.split('.')
	property := if parts.len > 1 { parts[1] } else { '' }
	return match parts[0] {
		'arguments' {
			context.lexical != 'class-initializer'
		}
		'import' {
			context.allows_import_meta && property == 'meta'
		}
		'new' {
			context.lexical != '' && property == 'target'
		}
		'super' {
			property != '' && context.lexical in ['method', 'class-initializer']
		}
		else {
			parts[0] !in unb_reserved_identifiers || parts[0] in untxti_global_properties
				|| parts[0] in ['eval', 'false', 'null', 'this', 'true']
		}
	}
}

// untxti_member_expression is where the names joined by dots that start at `from` end, `from` for none:
// `[$A-Z_a-z][\w$]*(?:\.[$A-Z_a-z][\w$]*)*`.
fn untxti_member_expression(raw string, from int) int {
	is_start := fn (b u8) bool {
		return b.is_letter() || b == `_` || b == `$`
	}
	mut end := from
	for {
		at := if end == from { from } else { end + 1 }
		if (end != from && untext_at(raw, end) != `.`) || !is_start(untext_at(raw, at)) {
			return end
		}
		end = at + 1
		for end < raw.len && (is_start(raw[end]) || raw[end].is_digit()) {
			end++
		}
	}
	return end
}

// untxti_matches are the matches of `missingDollar` (`{foo}` without its `$`) and of
// `missingOpeningBrace` (`$foo}`), each with matchAll, in the order of the text. The matches of one do
// not overlap, but one of each can: `{a$b}` and `$b}`.
fn untxti_matches(raw string) []UntxtiMatch {
	mut out := []UntxtiMatch{}
	mut brace_end := 0
	mut dollar_end := 0
	for i, b in raw {
		previous := untext_at(raw, i - 1)
		if b == `{` {
			if i < brace_end || previous in [`$`, `\\`, `{`]
				|| (previous == `u` && untext_at(raw, i - 2) == `\\`) {
				continue
			}
		} else if b != `$` || i < dollar_end || previous in [`\\`, `{`] {
			continue
		}
		end := untxti_member_expression(raw, i + 1)
		if end == i + 1 || untext_at(raw, end) != `}` || untext_at(raw, end + 1) == `}` {
			continue
		}
		out << UntxtiMatch{
			start:      i
			end:        end + 1
			expression: raw[i + 1..end]
		}
		if b == `{` {
			brace_end = end + 1
		} else {
			dollar_end = end + 1
		}
	}
	return out
}

// untxti_is_binding_declaration ports isBindingDeclaration: `{foo}` at the start of the line of a
// declaration, `/^\s*(?:import|export|const|let|var)\b[^;={}]*$/` before it.
fn untxti_is_binding_declaration(raw string, index int) bool {
	before := raw[..index].all_after_last('\n')
	runes := before.runes()
	mut from := 0
	for from < runes.len && is_js_space(runes[from]) {
		from++
	}
	line := runes[from..].string()
	for keyword in ['import', 'export', 'const', 'let', 'var'] {
		if line.starts_with(keyword) {
			next := untext_at(line, keyword.len)
			return !next.is_alnum() && next != `_` && !line.contains_any(';={}')
		}
	}
	return false
}

// untxti_comment_ranges ports getBlockCommentRanges: the closed `/* … */` of the text of the template,
// with its interpolations masked.
fn (c &Checker) untxti_comment_ranges(t &estree.EsTree, node int, quasis []int) []UntextMatch {
	start := t.nodes[node].start + 1
	mut raw := c.src[start..t.nodes[node].end - 1].bytes()
	for i in 1 .. quasis.len {
		for at in t.nodes[quasis[i - 1]].end - 2 - start .. t.nodes[quasis[i]].start + 1 - start {
			raw[at] = ` `
		}
	}
	text := raw.bytestr()
	mut out := []UntextMatch{}
	mut from := 0
	for {
		opening := text.index_after('/*', from) or { break }
		closing := text.index_after('*/', opening + 2) or { break }
		out << UntextMatch{
			start: opening
			end:   closing + 2
		}
		from = closing + 2
	}
	return out
}

fn (mut c Checker) lint_unicorn_no_incorrect_template_string_interpolation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	allows_import_meta := c.ix_source_type() == 'module' && c.ecma_version >= 2020
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .template_literal {
			continue
		}
		stats.checked++
		if un_is_tagged_template(t, node, []) || !c.un_text(t, node).contains_u8(`}`) {
			continue
		}
		quasis := t.list(node, .quasis) or { continue }
		comments := c.untxti_comment_ranges(t, node, quasis)
		context := UntxtiContext{
			allows_import_meta: allows_import_meta
			lexical:            untxti_lexical_context(t, node)
		}
		for quasi in quasis {
			raw := c.unb_template_element_raw(t, quasi)
			raw_start := t.nodes[quasi].start + 1
			offset := raw_start - t.nodes[node].start - 1
			for found in untxti_matches(raw) {
				at := offset + found.start
				if (raw[found.start] == `{` && untxti_is_binding_declaration(raw, found.start))
					|| !untxti_has_valid_root(found.expression, context)
					|| comments.any(at >= it.start && at < it.end) {
					continue
				}
				correct := '\${' + found.expression + '}'
				findings << Finding{
					stmt:        c.position_range(raw_start + found.start, raw_start + found.end)
					message_id:  'no-incorrect-template-string-interpolation'
					data:        {
						'correct': correct
					}
					text_loc:    true
					suggestions: [
						Suggestion{
							message_id: 'no-incorrect-template-string-interpolation/suggestion'
							data:       {
								'incorrect': raw[found.start..found.end]
								'correct':   correct
							}
							fix:        fix_replace_range(raw_start + found.start,
								raw_start + found.end, correct)
						},
					]
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
