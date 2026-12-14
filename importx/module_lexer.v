module importx

import jsregexp

#include "@VMODROOT/importx/lexer/module_lexers.h"

// A port of src/core/module-lexer.ts: what a JavaScript file imports and exports, read with
// es-module-lexer and cjs-module-lexer (importx/lexer) and no parser.

@[typedef]
struct C.vt_ml_import {
	start           int
	end             int
	statement_start int
	kind            u8
	text            bool
	type_only       bool
}

@[typedef]
struct C.vt_ml_export {
	start           int
	end             int
	local_start     int
	local_end       int
	statement_start int
	import_index    int
	kind            u8
	imported        u8
	type_only       bool
}

@[typedef]
struct C.vt_ml_text {
	start int
	end   int
}

@[typedef]
struct C.vt_ml_module {
	parsed        bool
	module_syntax bool
	import_count  int
	export_count  int
	text_count    int
	imports       &C.vt_ml_import = unsafe { nil }
	exports       &C.vt_ml_export = unsafe { nil }
	texts         &C.vt_ml_text   = unsafe { nil }
}

fn C.vt_lex_es_module(text &char, length int) C.vt_ml_module
fn C.vt_ml_module_free(module &C.vt_ml_module)
fn C.vt_lex_cjs_module(text &char, length int) bool

// The kinds of a vt_ml_import and of a vt_ml_export.
const import_meta = u8(3)
const import_star = u8(8)
const dynamic_imports = [u8(2), 5, 7]
const export_reexport = u8(2)
const export_all = u8(3)

// LexedKind is what the lexers say of a text.
enum LexedKind as u8 {
	unread // the text has to be parsed
	script // it has no syntax of modules
	found
}

// LexedImport is a vt_ml_import with its specifier.
struct LexedImport {
	start     int
	end       int
	kind      u8
	specifier ?string
}

// is_lexable ports LEXABLE_EXTENSIONS_PATTERN.
fn is_lexable(path string) bool {
	return path.ends_with('.js') || path.ends_with('.mjs') || path.ends_with('.cjs')
}

// lex_module ports lexModule and lexedToFacts. `marked` goes to the facts.
fn lex_module(src string, marked bool) (LexedKind, &ModuleFacts) {
	nothing := &ModuleFacts(unsafe { nil })
	// U+2028 and U+2029, after which the lexer loses the imports.
	if src.contains('\xe2\x80\xa8') || src.contains('\xe2\x80\xa9') {
		return LexedKind.unread, nothing
	}
	if exports_a_type(src) {
		return LexedKind.unread, nothing
	}
	lexed := C.vt_lex_es_module(src.str, src.len)
	if !lexed.parsed {
		return LexedKind.unread, nothing
	}
	defer {
		C.vt_ml_module_free(&lexed)
	}
	mut imports := []LexedImport{cap: lexed.import_count}
	mut dynamic := false
	mut declared := false
	mut meta := false
	for i in 0 .. lexed.import_count {
		row := unsafe { lexed.imports[i] }
		mut specifier := ?string(none)
		is_dynamic := row.kind in dynamic_imports
		dynamic = dynamic || is_dynamic
		meta = meta || row.kind == import_meta
		declared = declared || (!is_dynamic && row.kind != import_meta)
		if row.text {
			specifier = if is_dynamic {
				js_string(cut(src, row.start + 1, row.end - 1)) or { return LexedKind.unread, nothing }
			} else {
				js_string(cut(src, row.start, row.end)) or { return LexedKind.unread, nothing }
			}
		}
		imports << LexedImport{
			start:     row.start
			end:       row.end
			kind:      row.kind
			specifier: specifier
		}
	}
	for i in 0 .. lexed.text_count {
		text := unsafe { lexed.texts[i] }
		unquoted(src, text.start, text.end) or { return LexedKind.unread, nothing }
	}
	for i in 0 .. lexed.export_count {
		row := unsafe { lexed.exports[i] }
		if row.kind != export_all {
			unquoted(src, row.start, row.end) or { return LexedKind.unread, nothing }
			if row.local_start >= 0 {
				unquoted(src, row.local_start, row.local_end) or {
					return LexedKind.unread, nothing
				}
			}
		}
	}
	is_module := lexed.module_syntax && (lexed.export_count > 0 || declared || !meta)
	if is_module && has_non_standard_export_from(src) {
		return LexedKind.unread, nothing
	}
	if (lexed.module_syntax || dynamic) && has_unlexable_export_head(src) {
		return LexedKind.unread, nothing
	}
	if !is_module {
		if dynamic {
			return LexedKind.found, new_facts(ModuleFacts{
				imports:      lexed_imports(src, imports)
				export_count: 0
				marked:       marked
			})
		}
		// A text without `import` and `export` where a statement may start is no module for a parser
		// either: only then does it matter whether cjs-module-lexer takes it.
		if !is_maybe_module(src) || C.vt_lex_cjs_module(src.str, src.len) {
			return LexedKind.script, nothing
		}
		return LexedKind.unread, nothing
	}
	mut namespaces := map[string]string{}
	for i, item in imports {
		if item.kind in dynamic_imports || item.kind == import_meta {
			continue
		}
		row := unsafe { lexed.imports[i] }
		if row.type_only {
			return LexedKind.unread, nothing
		}
		mut clause_end := item.start - 1
		if clause_end < row.statement_start {
			clause_end = row.statement_start
		}
		clause := strip_comments(src[row.statement_start..clause_end])
		if has_type_modifier(clause) {
			return LexedKind.unread, nothing
		}
		if clause.starts_with('export') {
			continue
		}
		if name := namespace_of_clause(clause) {
			namespaces[name] = item.specifier or { '' }
		}
	}
	mut own := []OwnExport{}
	mut own_at := map[string]int{}
	mut spaces := []OwnExport{}
	mut reexports := []Reexport{}
	mut reexport_at := map[string]int{}
	mut stars := 0
	mut own_count := 0
	mut reexport_count := 0
	mut default_name := ?DefaultName(none)
	for i in 0 .. lexed.export_count {
		row := unsafe { lexed.exports[i] }
		if row.type_only {
			return LexedKind.unread, nothing
		}
		if row.kind == export_all {
			continue
		}
		name := unquoted(src, row.start, row.end) or { '' }
		if row.kind == export_reexport {
			from := if row.import_index >= 0 && row.import_index < imports.len {
				imports[row.import_index].specifier or { '' }
			} else {
				''
			}
			if row.imported > 1 {
				spaces << OwnExport{
					name:      name
					namespace: true
					target:    from
				}
				continue
			}
			reexport := Reexport{
				name:      name
				local:     if row.imported == 1 {
					'default'
				} else {
					unquoted(src, row.local_start, row.local_end) or { '' }
				}
				specifier: from
			}
			reexport_count++
			if at := reexport_at[name] {
				reexports[at] = reexport
			} else {
				reexport_at[name] = reexports.len
				reexports << reexport
			}
			continue
		}
		mut local := ?string(none)
		if row.local_start >= 0 {
			local = unquoted(src, row.local_start, row.local_end) or { '' }
		}
		if name == 'default' {
			if text := local {
				default_name = DefaultName{
					name: text
				}
			} else if derived := derive_default_name(src, row.statement_start) {
				default_name = DefaultName{
					name:  derived.name
					bound: true
				}
				if derived.is_identifier {
					local = derived.name
				}
			}
		}
		if text := local {
			if target := namespaces[text] {
				spaces << OwnExport{
					name:      name
					namespace: true
					target:    target
				}
				continue
			}
		}
		own_count++
		if name !in own_at {
			own_at[name] = own.len
			own << OwnExport{
				name: name
			}
		}
	}
	for space in spaces {
		if at := own_at[space.name] {
			own[at] = space
		} else {
			own_at[space.name] = own.len
			own << space
		}
	}
	mut star_exports := []StarExport{}
	for item in imports {
		if item.kind == import_star {
			if specifier := item.specifier {
				stars++
				star_exports << StarExport{
					specifier: specifier
				}
			}
		}
	}
	return LexedKind.found, new_facts(ModuleFacts{
		format:       .es_module
		own_exports:  own
		reexports:    reexports
		star_exports: star_exports
		imports:      lexed_imports(src, imports)
		default_name: default_name
		export_count: own_count + spaces.len + reexport_count + stars
		marked:       marked
	})
}

// lexed_imports ports collectImportEdges.
fn lexed_imports(src string, imports []LexedImport) []ImportDeclaration {
	mut out := []ImportDeclaration{cap: imports.len}
	mut lines := LineCounter{
		src: src
	}
	for item in imports {
		specifier := item.specifier or { continue }
		if item.kind == import_meta {
			continue
		}
		dynamic := item.kind in dynamic_imports
		if dynamic && src[item.start] == `\`` {
			continue
		}
		line, column := lines.position(if dynamic { item.start } else { item.start - 1 })
		out << ImportDeclaration{
			specifier: specifier
			line:      line
			column:    column
			dynamic:   dynamic
		}
	}
	return out
}

// LineCounter finds the lines of positions, the next one mostly after the one before.
struct LineCounter {
	src string
mut:
	at    int
	line  int = 1
	start int
}

// position is the line of a byte, from 1, and its column, from 0 in UTF-16 units.
fn (mut l LineCounter) position(offset int) (int, int) {
	if offset < l.at {
		l.at = 0
		l.line = 1
		l.start = 0
	}
	for l.at < offset && l.at < l.src.len {
		c := l.src[l.at]
		l.at++
		if c == `\n` || (c == `\r` && (l.at >= l.src.len || l.src[l.at] != `\n`)) {
			l.line++
			l.start = l.at
		}
	}
	mut column := 0
	for i in l.start .. offset {
		c := l.src[i]
		if c & 0xc0 != 0x80 {
			column += if c >= 0xf0 { 2 } else { 1 }
		}
	}
	return l.line, column
}

// unquoted ports decodeIfQuoted: an error for an escape JavaScript does not have.
fn unquoted(src string, start int, end int) !string {
	if start < src.len && src[start] in [`"`, `'`] {
		return js_string(cut(src, start + 1, end - 1))!
	}
	return cut(src, start, end)
}

// cut is the text between two bytes, '' when they are not in order (the lexer may say so of code that
// is not valid).
fn cut(src string, start int, end int) string {
	return if start >= 0 && start < end && end <= src.len { src[start..end] } else { '' }
}

// js_string ports decodeStringLiteral: the value of the inside of a string.
fn js_string(text string) !string {
	if !text.contains('\\') {
		return text
	}
	// The UTF-16 units of the escapes are joined at the end: two escapes may be the halves of a
	// character.
	mut units := []u16{cap: text.len}
	runes := text.runes()
	mut i := 0
	for i < runes.len {
		c := u32(runes[i])
		i++
		if c != `\\` {
			jsregexp.append_utf16(mut units, c)
			continue
		}
		if i >= runes.len {
			return error('escape')
		}
		e := u32(runes[i])
		i++
		match e {
			`\r` {
				if i < runes.len && runes[i] == `\n` {
					i++
				}
			}
			`\n`, 0x2028, 0x2029 {}
			`r` {
				units << u16(`\r`)
			}
			`n` {
				units << u16(`\n`)
			}
			`t` {
				units << u16(`\t`)
			}
			`b` {
				units << u16(8)
			}
			`f` {
				units << u16(12)
			}
			`v` {
				units << u16(11)
			}
			`x` {
				jsregexp.append_utf16(mut units, hex_value(runes, i, 2)!)
				i += 2
			}
			`u` {
				mut value := u32(0)
				if i < runes.len && runes[i] == `{` {
					i++
					mut close := i
					for close < runes.len && runes[close] != `}` {
						close++
					}
					if close >= runes.len {
						return error('escape')
					}
					value = hex_value(runes, i, close - i)!
					i = close + 1
				} else {
					value = hex_value(runes, i, 4)!
					i += 4
				}
				if value > 0x10ffff {
					return error('escape')
				}
				if value <= 0xffff {
					units << u16(value)
				} else {
					jsregexp.append_utf16(mut units, value)
				}
			}
			`0` {
				if i < runes.len && runes[i] >= `0` && runes[i] <= `9` {
					return error('escape')
				}
				units << u16(0)
			}
			else {
				if e >= `1` && e <= `9` {
					return error('escape')
				}
				jsregexp.append_utf16(mut units, e)
			}
		}
	}
	return jsregexp.utf16_code_points(units).map(rune(it)).string()
}

fn hex_value(runes []rune, start int, length int) !u32 {
	if length < 1 || start + length > runes.len {
		return error('escape')
	}
	mut value := u64(0)
	for i in start .. start + length {
		c := u32(runes[i])
		lower := c | 32
		digit := if c >= `0` && c <= `9` {
			c - `0`
		} else if lower >= `a` && lower <= `f` {
			lower - 87
		} else {
			return error('escape')
		}
		value = value * 16 + digit
		if value > 0xffffffff {
			value = 0xffffffff
		}
	}
	return u32(value)
}

// The regular expressions of the plugin, on the bytes of the text.

fn is_ascii_word(c u8) bool {
	return c.is_alnum() || c == `_`
}

// word_at tells whether `word` is at a byte, with the `\b` of both ends.
fn word_at(s string, at int, word string) bool {
	return at >= 0 && at + word.len <= s.len && (at == 0 || !is_ascii_word(s[at - 1]))
		&& ends_word_at(s, at, word)
}

// ends_word_at is word_at without the `\b` of the start.
fn ends_word_at(s string, at int, word string) bool {
	if at + word.len > s.len || (at + word.len < s.len && is_ascii_word(s[at + word.len])) {
		return false
	}
	for i in 0 .. word.len {
		if s[at + i] != word[i] {
			return false
		}
	}
	return true
}

// js_space is the length of the white space (`\s`) at a byte, 0 when there is none.
fn js_space(s string, at int) int {
	if at >= s.len {
		return 0
	}
	c := s[at]
	if c == ` ` || (c >= 9 && c <= 13) {
		return 1
	}
	if c < 0x80 {
		return 0
	}
	if c == 0xc2 {
		return if at + 1 < s.len && s[at + 1] == 0xa0 { 2 } else { 0 }
	}
	if at + 2 >= s.len {
		return 0
	}
	b := s[at + 1]
	d := s[at + 2]
	is_space := match c {
		0xe1 { b == 0x9a && d == 0x80 }
		0xe2 {
			(b == 0x80 && ((d >= 0x80 && d <= 0x8a) || d in [u8(0xa8), 0xa9, 0xaf]))
				|| (b == 0x81 && d == 0x9f)
		}
		0xe3 { b == 0x80 && d == 0x80 }
		0xef { b == 0xbb && d == 0xbf }
		else { false }
	}
	return if is_space { 3 } else { 0 }
}

fn skip_spaces(s string, from int) int {
	mut at := from
	for {
		size := js_space(s, at)
		if size == 0 {
			return at
		}
		at += size
	}
	return at
}

// trim_start ports trimStart.
fn trim_start(s string) string {
	return s[skip_spaces(s, 0)..]
}

// space_before is the length of the white space that ends at a byte, without the ends of lines.
fn blank_before(s string, end int) int {
	if end <= 0 {
		return 0
	}
	c := s[end - 1]
	if c == `\n` || c == `\r` {
		return 0
	}
	if c < 0x80 {
		return js_space(s, end - 1)
	}
	for size in [2, 3] {
		if end >= size && js_space(s, end - size) == size {
			return size
		}
	}
	return 0
}

// next_word is where the next `word` with its two `\b` is, -1 without one.
fn next_word(s string, from int, word string) int {
	mut at := from
	for {
		at = s.index_after(word, at) or { return -1 }
		if word_at(s, at, word) {
			return at
		}
		at++
	}
	return -1
}

// exports_a_type ports TYPE_EXPORT_PATTERN.
fn exports_a_type(s string) bool {
	mut at := 0
	for {
		at = next_word(s, at, 'export')
		if at < 0 {
			return false
		}
		at += 6
		next := skip_spaces(s, at)
		if next > at && (ends_word_at(s, next, 'type') || ends_word_at(s, next, 'typeof')) {
			return true
		}
	}
	return false
}

// has_type_modifier ports TYPE_MODIFIER_PATTERN.
fn has_type_modifier(s string) bool {
	return next_word(s, 0, 'type') >= 0 || next_word(s, 0, 'typeof') >= 0
}

// identifier_end is where the IDENTIFIER at a byte ends, `at` without one.
fn identifier_end(s string, at int) int {
	mut i := at
	for i < s.len {
		c := s[i]
		if c < 0x80 {
			if !(c.is_letter() || c == `$` || c == `_` || (i > at && c.is_digit())) {
				break
			}
			i++
			continue
		}
		size := utf8_char_len(c)
		if i + size > s.len {
			break
		}
		text := s[i..i + size]
		if i > at && text in ['‌', '‍'] {
			i += size
			continue
		}
		if !jsregexp.regexp_test(jsregexp.regexp_compile(if i > at {
			'^\\p{ID_Continue}$'
		} else {
			'^\\p{ID_Start}$'
		}) or { break }, text) or { false } {
			break
		}
		i += size
	}
	return i
}

// has_non_standard_export_from ports NON_STANDARD_EXPORT_FROM_PATTERN.
fn has_non_standard_export_from(s string) bool {
	mut at := 0
	for {
		at = s.index_after('export', at) or { return false }
		mut line := at
		for line > 0 && s[line - 1] in [` `, `\t`] {
			line--
		}
		at += 6
		if line > 0 && s[line - 1] !in [`\n`, `\r`] {
			continue
		}
		name := skip_spaces(s, at)
		if name == at {
			continue
		}
		after := identifier_end(s, name)
		from := skip_spaces(s, after)
		if after == name || from == after || !s[from..].starts_with('from') {
			continue
		}
		quote := skip_spaces(s, from + 4)
		if quote < s.len && s[quote] in [`'`, `"`] {
			return true
		}
	}
	return false
}

// skip_trivia ports skipTrivia.
fn skip_trivia(s string, from int) int {
	mut at := from
	for at < s.len {
		next := skip_spaces(s, at)
		if next > at {
			at = next
			continue
		}
		if s[at] == `/` && at + 1 < s.len {
			if s[at + 1] == `*` {
				at = s.index_after('*/', at + 2) or { return at } + 2
				continue
			}
			if s[at + 1] == `/` {
				for at < s.len && s[at] != `\n` && s[at] != `\r` {
					at++
				}
				continue
			}
		}
		break
	}
	return at
}

// has_unlexable_export_head ports hasUnlexableExportHead.
fn has_unlexable_export_head(s string) bool {
	mut at := 0
	for {
		at = s.index_after('export', at) or { return false }
		mut before := at
		for {
			size := blank_before(s, before)
			if size == 0 {
				break
			}
			before -= size
		}
		starts := before == 0 || s[before - 1] in [`\n`, `\r`, `;`, `}`, `/`]
		at += 6
		if !starts || (at < s.len && is_ascii_word(s[at])) {
			continue
		}
		head := skip_trivia(s, at)
		if head >= s.len {
			return true
		}
		if s[head] in [`{`, `*`] {
			continue
		}
		if ends_word_at(s, head, 'const') {
			if ends_word_at(s, skip_trivia(s, head + 5), 'enum') {
				return true
			}
			continue
		}
		if ['default', 'function', 'class', 'let', 'var'].any(ends_word_at(s, head, it)) {
			continue
		}
		if s[head..].starts_with('async') {
			next := skip_spaces(s, head + 5)
			if next > head + 5 && ends_word_at(s, next, 'function') {
				continue
			}
		}
		return true
	}
	return false
}

// is_maybe_module ports isMaybeUnambiguousModule.
pub fn is_maybe_module(s string) bool {
	for i, word in ['import', 'export'] {
		mut at := 0
		for {
			at = s.index_after(word, at) or { break }
			end := at + 6
			if i == 0 && end < s.len && s[end] == `(` {
				return true
			}
			start := at
			at = end
			if end < s.len && is_ascii_word(s[end]) {
				continue
			}
			// `(^|[;})]|\*\/)\s*`: the white space before, over the lines.
			mut before := start
			for before > 0 {
				c := s[before - 1]
				size := if c == `\n` || c == `\r` { 1 } else { blank_before(s, before) }
				if size == 0 {
					break
				}
				if c == `\n` || c == `\r` || size == 3 && js_line_end(s, before - 3) {
					return true
				}
				before -= size
			}
			if before == 0 || s[before - 1] in [`;`, `}`, `)`]
				|| (before > 1 && s[before - 1] == `/` && s[before - 2] == `*`) {
				return true
			}
		}
	}
	return false
}

fn js_line_end(s string, at int) bool {
	return s[at] == 0xe2 && s[at + 1] == 0x80 && s[at + 2] in [u8(0xa8), 0xa9]
}

// line_comment_end is the end of the `.*$` from a byte.
fn line_comment_end(s string, from int) int {
	mut at := from
	for at < s.len && s[at] != `\n` && s[at] != `\r` {
		if at + 2 < s.len && js_line_end(s, at) {
			break
		}
		at++
	}
	return at
}

// strip_comments ports stripComments: the block comments first, then the line ones.
fn strip_comments(s string) string {
	if !s.contains('/') {
		return trim_start(s)
	}
	mut without_blocks := []u8{cap: s.len}
	mut i := 0
	for i < s.len {
		if s[i] == `/` && i + 1 < s.len && s[i + 1] == `*` {
			if end := s.index_after('*/', i + 2) {
				without_blocks << ` `
				i = end + 2
				continue
			}
		}
		without_blocks << s[i]
		i++
	}
	text := without_blocks.bytestr()
	mut out := []u8{cap: text.len}
	i = 0
	for i < text.len {
		if text[i] == `/` && i + 1 < text.len && text[i + 1] == `/` {
			out << ` `
			i = line_comment_end(text, i)
			continue
		}
		out << text[i]
		i++
	}
	return trim_start(out.bytestr())
}

// namespace_of_clause ports NAMESPACE_CLAUSE_PATTERN.
fn namespace_of_clause(clause string) ?string {
	mut at := 0
	for {
		at = clause.index_after('*', at) or { return none } + 1
		word := skip_spaces(clause, at)
		if !clause[word..].starts_with('as') {
			continue
		}
		name := skip_spaces(clause, word + 2)
		end := identifier_end(clause, name)
		if name > word + 2 && end > name {
			return clause[name..end]
		}
	}
	return none
}

// mask_strings ports maskStringsAndStripComments.
fn mask_strings(s string) string {
	mut out := []u8{cap: s.len}
	mut i := 0
	for i < s.len {
		c := s[i]
		if c in [`'`, `"`] {
			mut at := i + 1
			mut closed := false
			for at < s.len {
				if s[at] == c {
					closed = true
					break
				}
				if s[at] == `\n` {
					break
				}
				if s[at] == `\\` {
					if at + 1 >= s.len || s[at + 1] in [`\n`, `\r`] {
						break
					}
					at++
				}
				at++
			}
			if closed {
				for _ in i .. at + 1 {
					out << `0`
				}
				i = at + 1
				continue
			}
		} else if c == `/` && i + 1 < s.len {
			if s[i + 1] == `*` {
				if end := s.index_after('*/', i + 2) {
					out << ` `
					i = end + 2
					continue
				}
			} else if s[i + 1] == `/` {
				out << ` `
				i = line_comment_end(s, i)
				continue
			}
		}
		out << c
		i++
	}
	return trim_start(out.bytestr())
}

const not_names = ['async', 'await', 'class', 'delete', 'do', 'false', 'function', 'if', 'in',
	'instanceof', 'new', 'null', 'switch', 'this', 'true', 'typeof', 'void', 'yield']

// is_expression_end ports isExpressionEnd.
fn is_expression_end(rest string) bool {
	if rest == '' {
		return true
	}
	return !(rest[0] in [`.`, `(`, `[`, `\``, `+`, `-`, `*`, `/`, `%`, `<`, `>`, `&`, `|`, `^`,
		`?`, `,`, `:`, `!`, `~`, `=`, `\\`] || ends_word_at(rest, 0, 'instanceof')
		|| ends_word_at(rest, 0, 'in'))
}

// skip_to_call_close ports skipToCallClose.
fn skip_to_call_close(text string) ?string {
	mut depth := 0
	for i in 0 .. text.len {
		match text[i] {
			`(`, `[`, `{` {
				depth++
			}
			`)`, `]`, `}` {
				if depth == 0 {
					return if text[i] == `)` { text[i..] } else { none }
				}
				depth--
			}
			`\``, `/`, `'`, `"` {
				return none
			}
			else {}
		}
	}
	return none
}

// skip_to_wrapper_close ports skipToWrapperClose.
fn skip_to_wrapper_close(text string, count int) ?string {
	mut depth := 0
	for i in 0 .. text.len {
		match text[i] {
			`(`, `[`, `{` {
				depth++
			}
			`)`, `]`, `}` {
				if depth > 0 {
					depth--
					continue
				}
				mut rest := text[i + 1..]
				for _ in 1 .. count {
					rest = trim_start(rest)
					if !rest.starts_with(')') {
						return none
					}
					rest = rest[1..]
				}
				return rest
			}
			`,` {
				if depth == 0 {
					return none
				}
			}
			`\``, `/`, `'`, `"` {
				return none
			}
			else {}
		}
	}
	return none
}

// DerivedName is a name derive_default_name found.
struct DerivedName {
	name          string
	is_identifier bool
}

// call_head ports CALL_HEAD_PATTERN: the length of `a.b(` and of the callee, 0 without one.
fn call_head(s string) (int, int) {
	mut end := identifier_end(s, 0)
	if end == 0 {
		return 0, 0
	}
	for {
		dot := skip_spaces(s, end)
		if dot >= s.len || s[dot] != `.` {
			break
		}
		name := skip_spaces(s, dot + 1)
		next := identifier_end(s, name)
		if next == name {
			break
		}
		end = next
	}
	open := skip_spaces(s, end)
	if open >= s.len || s[open] != `(` {
		return 0, 0
	}
	return skip_spaces(s, open + 1), end
}

// derive_default_name ports deriveDefaultExportSourceName of the 512 units from a statement.
fn derive_default_name(src string, start int) ?DerivedName {
	mut end := start
	mut units := 0
	for end < src.len && units < 512 {
		units += if src[end] >= 0xf0 { 2 } else { 1 }
		end++
		for end < src.len && src[end] & 0xc0 == 0x80 {
			end++
		}
	}
	head := mask_strings(src[start..end])
	if !head.starts_with('export') {
		return none
	}
	word := skip_spaces(head, 6)
	if word == 6 || !head[word..].starts_with('default') {
		return none
	}
	from := skip_spaces(head, word + 7)
	if from == word + 7 {
		return none
	}
	mut expression := head[from..]
	mut opened := 0
	mut innermost_is_call := false
	mut saw_call := false
	for _ in 0 .. 8 {
		length, callee := call_head(expression)
		if length > 0 && expression[..callee] !in not_names {
			expression = expression[length..]
			opened++
			innermost_is_call = true
			saw_call = true
			continue
		}
		if expression.starts_with('(') {
			expression = trim_start(expression[1..])
			opened++
			innermost_is_call = false
			continue
		}
		name := expression[..identifier_end(expression, 0)]
		if name == '' || name in not_names {
			return none
		}
		mut rest := trim_start(expression[name.len..])
		assigned := rest.starts_with('=') && !rest.starts_with('==') && !rest.starts_with('=>')
		if opened == 0 {
			if assigned {
				return DerivedName{
					name: name
				}
			}
			if is_expression_end(rest) {
				return DerivedName{
					name:          name
					is_identifier: true
				}
			}
			return none
		}
		if rest.starts_with(',') {
			if !innermost_is_call {
				return none
			}
			rest = skip_to_call_close(rest)?
		}
		if !saw_call && rest.starts_with('=') && !rest.starts_with('==') && !rest.starts_with('=>') {
			if is_expression_end(trim_start(skip_to_wrapper_close(rest, opened)?)) {
				return DerivedName{
					name: name
				}
			}
			return none
		}
		for opened > 0 {
			if !rest.starts_with(')') {
				return none
			}
			rest = trim_start(rest[1..])
			opened--
		}
		if rest.starts_with('(') {
			expression = trim_start(rest[1..])
			opened = 1
			innermost_is_call = true
			continue
		}
		if is_expression_end(rest) {
			return DerivedName{
				name:          name
				is_identifier: !saw_call
			}
		}
		return none
	}
	return none
}
