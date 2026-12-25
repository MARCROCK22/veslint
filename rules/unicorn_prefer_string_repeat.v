module rules

import json2
import math
import time

// Port of the `unicorn/prefer-string-repeat` rule of eslint-plugin-unicorn 81.0.2, with its option, its
// suggestion (in TypeScript source: the replacement widens a literal type) and its fix (elsewhere, a
// .vue or .svelte file whose SourceFile has another ScriptKind).

const untxsr_messages = {
	'prefer-string-repeat': 'Use `String#repeat()` for repeated whitespace.'
	'replace':              'Replace the literal with `String#repeat()`.'
}

// untxsr_options is `minimumRepetitions`, 3 by default.
fn untxsr_options(options []json2.Any) !int {
	o := option_object(unicorn_prefer_string_repeat, options, ['minimumRepetitions'])!
	written := o.values['minimumRepetitions'] or { return 3 }
	number := json_number(written)
	if json_kind(written) != .number || number < 2 || number != math.floor(number) {
		return error('option `minimumRepetitions` of `${unicorn_prefer_string_repeat}` must be an integer, 2 or more')
	}
	// No text is that long: a larger minimum reports the same.
	return if number > 0x3fffffff { 0x3fffffff } else { int(number) }
}

// untxsr_quote ports quoteWhitespace: a readable string literal of a whitespace character.
fn untxsr_quote(character rune) string {
	escape := match character {
		` ` { ' ' }
		`\t` { '\\t' }
		`\n` { '\\n' }
		`\r` { '\\r' }
		`\f` { '\\f' }
		else { untext_code_point_escape(u32(character)) }
	}
	return "'${escape}'"
}

fn (mut c Checker) lint_unicorn_prefer_string_repeat(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	minimum := untxsr_options(c.rule_options(unicorn_prefer_string_repeat))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	needs_type_review := c.is_typescript_source() || c.unc_has_javascript_type_checking(tokens)!
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.literal, .template_literal] {
			continue
		}
		stats.checked++
		if t.typ(node) == .template_literal
			&& un_is_type(t, t.nodes[node].parent, .tagged_template_expression) {
			continue
		}
		text := un_static_string_value(t, node) or { continue }
		if text.len < minimum || upsr_restricted(t, node) || upsr_jest_inline_snapshot(t, node) {
			continue
		}
		// Each character that `\s` matches is one UTF-16 code unit.
		characters := text.runes()
		character := characters[0]
		if characters.len < minimum || !is_js_space(character) || characters.any(it != character)
			|| unb_is_in_literal_context(t, node) {
			continue
		}
		mut replacement := '${untxsr_quote(character)}.repeat(${characters.len})'
		if c.unb_is_in_unparenthesized_new_callee(t, tokens, node) {
			replacement = '(${replacement})'
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, replacement)
		has_fix, fix := c.merge_fixes(fixes)!
		if !needs_type_review {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'prefer-string-repeat'
				has_fix:    has_fix
				fix:        fix
			}
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'prefer-string-repeat'
			suggestions: [
				Suggestion{
					message_id: 'replace'
					fix:        fix
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
