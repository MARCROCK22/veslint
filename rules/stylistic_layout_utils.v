module rules

import estree
import jsregexp
import x.json2

// Helpers of @stylistic/eslint-plugin 6.1.1 (shared/utils of eslint-stylistic) for the rules about
// lines, comments and padding, beside those of stylistic_utils.v.

// SlayLine is a line of SourceCode#lines, from `start` to `end` in bytes, without its line break.
struct SlayLine {
	start int
	end   int
}

// slay_lines are SourceCode#lines (they end at CRLF, LF, CR, U+2028 and U+2029).
fn slay_lines(src string) []SlayLine {
	mut lines := []SlayLine{}
	mut start := 0
	for start >= 0 {
		end, next := sntr_line_end(src, start)
		lines << SlayLine{
			start: start
			end:   end
		}
		start = next
	}
	return lines
}

// slay_split_lines is `text.split(LINEBREAK_MATCHER)`.
fn slay_split_lines(text string) []string {
	return slay_lines(text).map(text[it.start..it.end])
}

// slay_line is the line of `loc`, from 1, of the byte offset.
fn slay_line(t &estree.EsTree, offset int) int {
	return t.line_of(offset) + 1
}

// slay_is_single_line ports isSingleLine(node).
fn slay_is_single_line(t &estree.EsTree, node int) bool {
	return t.line_of(t.nodes[node].start) == t.line_of(t.nodes[node].end)
}

// slay_space_prefix is the length in bytes of the match of `/^\s*/u`.
fn slay_space_prefix(text string) int {
	mut i := 0
	for i < text.len {
		b := text[i]
		if b < 0x80 {
			if b == ` ` || (b >= 9 && b <= 13) {
				i++
				continue
			}
			break
		}
		next := i + utf8_char_len(b)
		if next > text.len || !is_js_space(text[i..next].runes()[0]) {
			break
		}
		i = next
	}
	return i
}

// slay_is_white_spaces ports isWhiteSpaces: `/^\s*$/u`.
fn slay_is_white_spaces(text string) bool {
	return slay_space_prefix(text) == text.len
}

// slay_offset_at is getIndexFromLoc for a column of a line, in UTF-16 units: the byte offset, at
// most the end of the line.
fn slay_offset_at(src string, line SlayLine, column int) int {
	mut offset := line.start
	mut units := 0
	for offset < line.end && units < column {
		units += if src[offset] >= 0xf0 { 2 } else { 1 }
		offset += utf8_char_len(src[offset])
	}
	return offset
}

// slay_token_value is the `value` of a token or of a comment (its text without its delimiters).
fn (c &Checker) slay_token_value(token SourceToken) string {
	return match token.kind {
		.block_comment { c.src[token.start + 2..token.end - 2] }
		.line_comment, .shebang_comment { c.src[token.start + 2..token.end] }
		else { c.sty_token_value(token) }
	}
}

// slay_is_parenthesised ports isParenthesised: any `(` right before the node and `)` right after,
// those of the syntax of its parent too.
fn (c &Checker) slay_is_parenthesised(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	before := tokens.before(t.nodes[node].start, false) or { return false }
	after := tokens.after(t.nodes[node].end, false) or { return false }
	return c.token_is(before, '(') && c.token_is(after, ')')
		&& !c.un_is_svelte_wrapper_paren(before.start, t.nodes[node].start, t.nodes[node].end)
}

// slay_not_closing_paren_after ports getTokenAfter(node, isNotClosingParenToken) for the node that
// ends at `offset`.
fn (c &Checker) slay_not_closing_paren_after(tokens &SourceTokens, offset int) ?SourceToken {
	for i := source_tokens_index(tokens.tokens, offset); i < tokens.tokens.len; i++ {
		if !c.token_is(tokens.tokens[i], ')') {
			return tokens.tokens[i]
		}
	}
	return none
}

// slay_last_token_not_semicolon ports getLastToken(node, isNotSemicolonToken).
fn (c &Checker) slay_last_token_not_semicolon(t &estree.EsTree, tokens &SourceTokens, node int) ?SourceToken {
	for i := source_tokens_index(tokens.tokens, t.nodes[node].end) - 1; i >= 0; i-- {
		token := tokens.tokens[i]
		if token.start < t.nodes[node].start {
			break
		}
		if !c.token_is(token, ';') {
			return token
		}
	}
	return none
}

// slay_finding is a report of a place, with its fix if there is one.
fn (c &Checker) slay_finding(start int, end int, message_id string, fix ?Fix) Finding {
	return Finding{
		stmt:       c.position_range(start, end)
		message_id: message_id
		has_fix:    fix != none
		fix:        fix or { Fix{} }
	}
}

// SlayPattern is `new RegExp(option, 'u')`, or nothing without the option (or with an empty one).
struct SlayPattern {
	given bool
	regex jsregexp.JsRegex
}

fn slay_pattern(object map[string]json2.Any, key string) !SlayPattern {
	value := object[key] or { return SlayPattern{} }
	if value is string {
		if value != '' {
			return SlayPattern{
				given: true
				regex: jsregexp.js_regex_new(value, 'u')!
			}
		}
	}
	return SlayPattern{}
}

// test is `pattern?.test(value)`.
fn (p &SlayPattern) test(value string) !bool {
	return p.given && p.regex.test(utf16_units(value))!
}

// slay_number is the value of an option that may be a number or something else.
fn slay_number(value json2.Any) ?int {
	if value is string || value is bool || value is json2.Null || value is map[string]json2.Any
		|| value is []json2.Any {
		return none
	}
	return sty_option_count(value)
}

// slay_is_directive_comment ports isDirectiveComment (COMMENT_DIRECTIVE_PATTERNS) on the value of a
// comment, which is any comment that must keep its position and form.
fn slay_is_directive_comment(value string) bool {
	text := value[slay_space_prefix(value)..]
	// /^\s*eslint/u, /^\s*jscs/u, /^\s*cspell:/u, /^\s*biome-ignore/u
	for prefix in ['eslint', 'jscs', 'cspell:', 'biome-ignore'] {
		if text.starts_with(prefix) {
			return true
		}
	}
	// /^\s*oxlint-(?:disable(?:-next-line|-line)?|enable)(?=\s|$)/u
	for word in ['oxlint-disable-next-line', 'oxlint-disable-line', 'oxlint-disable', 'oxlint-enable'] {
		if text.starts_with(word)
			&& (text.len == word.len || slay_space_prefix(text[word.len..]) > 0) {
			return true
		}
	}
	// /^\s*@ts-(?:expect-error|ignore|nocheck|check)(?![\w-])/u, /^\s*prettier-ignore(?![\w-])/u,
	// /^\s*#(?:end)?region(?![\w-])/u
	for word in ['@ts-expect-error', '@ts-ignore', '@ts-nocheck', '@ts-check', 'prettier-ignore',
		'#region', '#endregion'] {
		if text.starts_with(word) && slay_word_ends(text[word.len..]) {
			return true
		}
	}
	// /^\s*oxfmt-ignore\s*$/u
	if text.starts_with('oxfmt-ignore') && slay_is_white_spaces(text['oxfmt-ignore'.len..]) {
		return true
	}
	// /^\s*[vc]8\s+ignore(?![\w-])/u
	if text.starts_with('v8') || text.starts_with('c8') {
		if rest := slay_after_spaces(text[2..]) {
			if rest.starts_with('ignore') && slay_word_ends(rest['ignore'.len..]) {
				return true
			}
		}
	}
	// /^\s*node:coverage\s+(?:disable|enable|ignore\s+next)(?![\w-])/u
	if text.starts_with('node:coverage') {
		if rest := slay_after_spaces(text['node:coverage'.len..]) {
			for word in ['disable', 'enable'] {
				if rest.starts_with(word) && slay_word_ends(rest[word.len..]) {
					return true
				}
			}
			if rest.starts_with('ignore') {
				if next := slay_after_spaces(rest['ignore'.len..]) {
					if next.starts_with('next') && slay_word_ends(next['next'.len..]) {
						return true
					}
				}
			}
		}
	}
	// /^\s*webpack(?:ChunkName|FetchPriority|Mode|Exports|Include|Exclude|Prefetch|Preload|Ignore)\s*:/u
	if text.starts_with('webpack') {
		option := text['webpack'.len..]
		for name in ['ChunkName', 'FetchPriority', 'Mode', 'Exports', 'Include', 'Exclude', 'Prefetch',
			'Preload', 'Ignore'] {
			if option.starts_with(name) {
				rest := option[name.len..]
				if rest[slay_space_prefix(rest)..].starts_with(':') {
					return true
				}
			}
		}
	}
	// /^\s*jshint\s+/u, /^\s*jslint\s+/u, /^\s*istanbul\s+/u, /^\s*globals?\s+/u, /^\s*exported\s+/u
	for word in ['jshint', 'jslint', 'istanbul', 'global', 'globals', 'exported'] {
		if text.starts_with(word) && slay_space_prefix(text[word.len..]) > 0 {
			return true
		}
	}
	// /^\s*(?:todo|fixme)(?![\w-])/iu: with these flags `\w` has U+017F and U+212A too.
	for word in ['todo', 'fixme'] {
		if text.len >= word.len && text[..word.len].to_lower_ascii() == word {
			rest := text[word.len..]
			if slay_word_ends(rest) && !rest.starts_with('\u017f') && !rest.starts_with('\u212a') {
				return true
			}
		}
	}
	return sspc_is_triple_slash_reference(value)
}

// slay_word_ends is `(?![\w-])` at the start of the text.
fn slay_word_ends(rest string) bool {
	return rest == '' || !(rest[0].is_alnum() || rest[0] == `_` || rest[0] == `-`)
}

// slay_after_spaces is the text after `\s+`, none without any white space.
fn slay_after_spaces(text string) ?string {
	length := slay_space_prefix(text)
	if length == 0 {
		return none
	}
	return text[length..]
}
