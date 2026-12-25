module rules

import estree
import regexpp
import time

// Port of the `unicorn/prefer-single-replace` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix. Characters are UTF-16 units, as WTF-8 text.

const upsinglerepl_messages = {
	'prefer-single-replace': 'Combine these single-character replacements into a single `replaceAll()` with a regular expression.'
}

// upsinglerepl_escape ports escapeCharacterClassCharacter: the character inside `[…]`.
fn upsinglerepl_escape(character string, is_first bool, is_last bool) string {
	units := regexpp.to_utf16(character)
	unit := units[0]
	if units.len > 1 {
		return character
	}
	return match unit {
		`\\` {
			'\\\\'
		}
		`]` {
			'\\]'
		}
		`\n` {
			'\\n'
		}
		`\r` {
			'\\r'
		}
		`\t` {
			'\\t'
		}
		`\f` {
			'\\f'
		}
		`\v` {
			'\\v'
		}
		0x2028 {
			'\\u2028'
		}
		0x2029 {
			'\\u2029'
		}
		`^` {
			if is_first {
				'\\^'
			} else {
				'^'
			}
		}
		`-` {
			if is_first || is_last {
				'-'
			} else {
				'\\-'
			}
		}
		else {
			if unit < 0x20 || unit == 0x7f {
				'\\x' + u8(unit).hex().to_upper()
			} else {
				character
			}
		}
	}
}

// upsinglerepl_regexp_character ports getRegexLiteralCharacter: the only character a regular
// expression with the `g` flag matches.
fn upsinglerepl_regexp_character(info estree.RegexInfo) ?string {
	// `i` and `y` change what matches, `u` and `v` the escapes; `m` and `s` do nothing here.
	if !info.flags.contains('g') || info.flags.bytes().any(it !in [`g`, `m`, `s`]) {
		return none
	}
	tree := upsra_parse(info)?
	mut value := tree.nodes[tree.root]
	if value.typ == .character_class && !value.negative && value.body.len == 1 {
		value = tree.nodes[value.body[0]]
	}
	if value.typ != .value {
		return none
	}
	return regexpp.utf16_to_wtf8([u16(value.code_point)])
}

// upsinglerepl_character ports getCharacter: the only character a `replace` or `replaceAll` call
// replaces everywhere.
fn upsinglerepl_character(t &estree.EsTree, call int) ?string {
	if !un_is_method_call(t, call,
		methods:          ['replace', 'replaceAll']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
		computed:         false
	) {
		return none
	}
	search := un_argument_at(t, call, 0)
	if value := un_static_string_value(t, search) {
		// `replace` with a string only replaces the first one.
		is_all := un_is_member(t, t.node(call, .callee)?, properties: ['replaceAll'])
		return if is_all && regexpp.to_utf16(value).len == 1 { value } else { none }
	}
	if un_is_regex_literal(t, search) {
		return upsinglerepl_regexp_character(t.get(search, .regex) as estree.RegexInfo)
	}
	return none
}

// upsinglerepl_mergeable ports isMergeableCall, with the character: the call replaces one with the
// same text.
fn upsinglerepl_mergeable(t &estree.EsTree, call int, replacement string) ?string {
	character := upsinglerepl_character(t, call)?
	value := un_static_string_value(t, un_argument_at(t, call, 1))?
	return if value == replacement { character } else { none }
}

fn (c &Checker) upsinglerepl_problem(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	if upsinglerepl_character(t, node) == none {
		return none
	}
	replacement := un_argument_at(t, node, 1)
	value := un_static_string_value(t, replacement)?
	// What is around a match is not the same in one pass.
	if value.contains('$`') || value.contains("$'") {
		return none
	}
	// Only the outermost call of a chain has the problem.
	parent := t.nodes[node].parent
	if un_is_type(t, parent, .member_expression) && t.node(parent, .object)? == node {
		call := t.nodes[parent].parent
		if un_is_type(t, call, .call_expression) && t.node(call, .callee)? == parent
			&& upsinglerepl_mergeable(t, call, value) != none {
			return none
		}
	}
	mut characters := []string{}
	mut current := node
	for {
		characters << upsinglerepl_mergeable(t, current, value) or { break }
		current = t.node(t.node(current, .callee)?, .object)?
	}
	if characters.len < 2 {
		return none
	}
	mut unique := []string{}
	for character in characters.reverse() {
		if character !in unique {
			unique << character
		}
	}
	// A later pass would replace what an earlier one inserted.
	if unique.any(value.contains(it)) || (unique.len != characters.len && value.contains('$&')) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-single-replace'
	}
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, tokens, current),
		c.unb_parenthesized_range(t, tokens, replacement),
	], false) {
		return finding
	}
	mut class := ''
	for i, character in unique {
		class += upsinglerepl_escape(character, i == 0, i == unique.len - 1)
	}
	// Two halves of a surrogate pair next to each other are one character.
	class = regexpp.utf16_to_wtf8(regexpp.to_utf16(class))
	base := c.unb_member_object_text(t, tokens, current, node)
	replacement_text := c.un_parenthesized_text(t, tokens, replacement)
	mut fixes := [
		unarrays2_replace(t, node, '${base}.replaceAll(/[${class}]/g, ${replacement_text})'),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	return c.unarrays2_with_fixes(finding, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_single_replace(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if finding := c.upsinglerepl_problem(t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return outer_first(findings)
}
