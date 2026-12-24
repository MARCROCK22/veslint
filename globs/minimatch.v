module globs

import jsregexp

// Port of minimatch 11.0.22 (the one of eslint-plugin-import-x 4.20.4), with its options: unlike Glob,
// which only knows the paths ESLint's `ignores` see, it takes any path (`../a`, `./a`, `/a`, `C:/a`)
// and any pattern. What it gets wrong with a class without characters in a set is not here either.

// MinimatchOptions are the options of minimatch, with its names in snake case.
pub struct MinimatchOptions {
pub:
	dot                       bool
	match_base                bool
	nocomment                 bool
	nonegate                  bool
	flip_negate               bool
	nobrace                   bool
	noglobstar                bool
	noext                     bool
	nocase                    bool
	partial                   bool
	preserve_multiple_slashes bool
	windows_paths_no_escape   bool
	// windows: a path is one of Windows (minimatch takes it from the system too).
	windows bool = on_windows
}

const on_windows = $if windows { true } $else { false }

enum MmKind {
	text     // the name is `text`
	segment  // the name matches `segment`
	globstar // `**`
}

struct MmPart {
	kind    MmKind
	text    string
	segment Segment
}

// Minimatch is a pattern, compiled.
pub struct Minimatch {
	options MinimatchOptions
	comment bool
	empty   bool
	negate  bool
	set     [][]MmPart
}

// minimatch ports minimatch(path, pattern, options).
pub fn minimatch(path string, pattern string, options MinimatchOptions) !bool {
	m := new_minimatch(pattern, options)!
	return m.matches(path)
}

// new_minimatch ports `new Minimatch(pattern, options)`: an error for a class that jsregexp cannot read.
pub fn new_minimatch(pattern_text string, options MinimatchOptions) !Minimatch {
	mut pattern := pattern_text
	if options.windows_paths_no_escape {
		pattern = pattern.replace('\\', '/')
	}
	if !options.nocomment && pattern.starts_with('#') {
		return Minimatch{
			options: options
			comment: true
		}
	}
	if pattern == '' {
		return Minimatch{
			options: options
			empty:   true
		}
	}
	mut negate := false
	if !options.nonegate {
		for pattern.starts_with('!') {
			negate = !negate
			pattern = pattern[1..]
		}
	}
	if options.windows_paths_no_escape && !options.nobrace {
		// There a class is how a brace is written that is not one of a set.
		pattern = pattern.replace('[{]', '[\\{]').replace('[}]', '[\\}]')
	}
	mut set := [][]MmPart{}
	for expanded in if options.nobrace { [pattern] } else { brace_expand(pattern) } {
		mut parts := mm_split(expanded, options)
		if options.noglobstar {
			parts = parts.map(if it == '**' { '*' } else { it })
		}
		root := if options.windows { mm_root(parts) } else { 0 }
		set << mm_row(joined_parts(parts, root), options)!
	}
	return Minimatch{
		options: options
		negate:  negate
		set:     set
	}
}

// mm_split ports slashSplit: an empty part at the start is kept, and two of them on Windows before
// the name of a server (`//server/share`).
fn mm_split(path string, options MinimatchOptions) []string {
	if options.preserve_multiple_slashes {
		return path.split('/')
	}
	mut out := []string{}
	if options.windows {
		if path.len > 2 && path.starts_with('//') && path[2] != `/` {
			out << ''
		}
	}
	pieces := path.split('/')
	for i, piece in pieces {
		// `a//b` is `a`, `b`: the empty texts between slashes are not parts, but the ones at the ends are.
		if piece == '' && i > 0 && i < pieces.len - 1 {
			continue
		}
		out << piece
	}
	return out
}

// mm_row compiles the parts of a pattern without braces.
fn mm_row(parts []string, options MinimatchOptions) ![]MmPart {
	mut row := []MmPart{cap: parts.len}
	plain := if options.windows && options.nocase { mm_plain_root(parts) } else { 0 }
	for i, part in parts {
		if i < plain {
			row << MmPart{
				text: part
			}
		} else {
			row << mm_part(part, options)!
		}
	}
	if options.windows && parts.len > 3 && parts[0] == '' && parts[1] == '' && parts[2] == '?' {
		// The `?` of `//?/c:/a` is not a wildcard.
		long := parts[3].to_lower_ascii() == 'unc'
		if long || (row[3].kind == .text && mm_is_drive(row[3].text)) {
			row[2] = MmPart{
				text: '?'
			}
		}
		if long {
			row[3] = MmPart{
				text: 'UNC'
			}
		}
	}
	return row
}

// mm_plain_root is how many parts of a pattern are the root of a path of Windows, which the option
// `nocase` leaves as it is written (windowsNoMagicRoot).
fn mm_plain_root(parts []string) int {
	if parts[0].len > 1 && parts[0][0].is_letter() && parts[0][1] == `:` {
		return 1
	}
	if parts.len < 2 || parts[0] != '' || parts[1] != '' {
		return 0
	}
	question := parts.len > 2 && parts[2] == '?'
	long := question && parts.len > 3 && parts[3].to_lower_ascii() == 'unc'
	count := if long { 6 } else { 4 }
	end := if count < parts.len { count } else { parts.len }
	for i in 2 .. end {
		if !(i == 2 && question) && mm_has_magic(parts[i]) {
			return 0
		}
	}
	return end
}

// mm_has_magic is `/[?*]|[+@!]\(.*?\)|\[|\]/.test(part)`.
fn mm_has_magic(part string) bool {
	if part.contains_any('?*[]') {
		return true
	}
	for i in 0 .. part.len {
		if part[i] in [`+`, `@`, `!`] && part[i + 1..].starts_with('(') && part[i + 2..].contains(')') {
			return true
		}
	}
	return false
}

// mm_part ports parse.
fn mm_part(pattern string, options MinimatchOptions) !MmPart {
	if pattern == '**' {
		return MmPart{
			kind: .globstar
		}
	}
	if pattern == '' {
		return MmPart{}
	}
	if !options.nocase || !has_case(pattern) {
		if text := literal_text(pattern, options.noext) {
			return MmPart{
				text: text
			}
		}
	}
	return MmPart{
		kind:    .segment
		segment: new_segment(pattern, options.nocase, options.noext)!
	}
}

// literal_text ports literal: the text that a part without wildcards is. A class of one character is that
// character.
fn literal_text(pattern string, noext bool) ?string {
	if !noext && pattern in empty_groups {
		return pattern
	}
	text := pattern.runes()
	mut out := []rune{cap: text.len}
	for i := 0; i < text.len; i++ {
		c := text[i]
		if c == `\\` {
			// One at the end is itself.
			i++
			out << if i < text.len { text[i] } else { c }
		} else if c == `*` || c == `?` {
			return none
		} else if c == `[` {
			close := class_end(text, i) or {
				out << c
				continue
			}
			mut body := text[i + 1..close].clone()
			if body[0] == `\\` {
				body.delete(0)
			}
			if body.len != 1 || text[i + 1] in [`!`, `^`] {
				return none
			}
			out << body[0]
			i = close
		} else if !noext && c in [`+`, `@`, `!`] && i + 1 < text.len && text[i + 1] == `(`
			&& `)` in text[i + 2..] {
			return none
		} else {
			out << c
		}
	}
	return out.string()
}

// class_end ports classEnd: where the class that starts at `at` closes.
fn class_end(text []rune, at int) ?int {
	mut i := at + 1
	if i < text.len && text[i] in [`!`, `^`] {
		i++
	}
	first := i
	for i < text.len {
		if text[i] == `]` && i > first {
			return i
		}
		i += if text[i] == `\\` { 2 } else { 1 }
	}
	return none
}

// part_matches ports portionMatch: an empty name is only an empty part.
fn (m &Minimatch) part_matches(part MmPart, name string) bool {
	return match part.kind {
		.text { name == part.text }
		.segment { name != '' && part.segment.matches(name, m.options.dot) }
		.globstar { false }
	}
}

// matches ports match.
pub fn (m &Minimatch) matches(path_text string) bool {
	if m.comment {
		return false
	}
	if m.empty {
		return path_text == ''
	}
	if path_text == '/' && m.options.partial {
		return true
	}
	mut path := path_text
	if m.options.windows {
		path = path.replace('\\', '/')
	}
	names := mm_split(path, m.options)
	mut base := ''
	for i := names.len - 1; base == '' && i >= 0; i-- {
		base = names[i]
	}
	for row in m.set {
		file := if m.options.match_base && row.len == 1 { [base] } else { names }
		if m.match_row(file, row) {
			return if m.options.flip_negate { true } else { !m.negate }
		}
	}
	return if m.options.flip_negate { false } else { m.negate }
}

fn mm_is_drive(name string) bool {
	return name.len == 2 && name[0].is_letter() && name[1] == `:`
}

// mm_drive_index is where a path or a pattern of Windows has its drive: 0 for `c:/a`, 3 for `//?/c:/a`.
fn mm_drive_index(parts []string) ?int {
	if mm_is_drive(parts[0]) {
		return 0
	}
	if parts.len > 3 && parts[0] == '' && parts[1] == '' && parts[2] == '?' && mm_is_drive(parts[3]) {
		return 3
	}
	return none
}

// mm_server_index ports uncHost: where it has the name of its server, before the one of what it shares: 2
// for `//host/share`, 4 for `//?/UNC/host/share`.
fn mm_server_index(parts []string) ?int {
	if parts.len < 4 || parts[0] != '' || parts[1] != '' {
		return none
	}
	index := if parts[2] != '?' {
		2
	} else if parts[3].to_lower_ascii() == 'unc' {
		4
	} else {
		return none
	}
	if index + 1 >= parts.len || parts[index] in ['', '**'] || parts[index + 1] in ['', '**'] {
		return none
	}
	return index
}

// mm_root is how many parts are the root of a path or a pattern of Windows (#rootIndex).
fn mm_root(parts []string) int {
	if drive := mm_drive_index(parts) {
		return drive + 1
	}
	server := mm_server_index(parts) or { return 0 }
	return server + 2
}

// after_root gives where to start to match in the names of a path of Windows and in the parts of a
// pattern: after a drive, or a server and what it shares, which are the same in any case and with and
// without the `//?/` before them.
fn after_root(file []string, row []MmPart) (int, int) {
	// A wildcard is only a name that is not one of those.
	mut texts := []string{cap: row.len}
	for part in row {
		texts << match part.kind {
			.text { part.text }
			.segment { '*' }
			.globstar { '**' }
		}
	}
	if server := mm_server_index(file) {
		if index := mm_server_index(texts) {
			if row[index].kind != .text || row[index + 1].kind != .text {
				return server, index
			}
			if mm_lower(file[server]) == mm_lower(texts[index])
				&& mm_lower(file[server + 1]) == mm_lower(texts[index + 1]) {
				return server + 2, index + 2
			}
			return 0, 0
		}
	}
	drive := mm_drive_index(file) or { return 0, 0 }
	index := mm_drive_index(texts) or { return 0, 0 }
	if file[drive].to_lower_ascii() != texts[index].to_lower_ascii() {
		return 0, 0
	}
	return drive + 1, index + 1
}

fn mm_lower(text string) string {
	mut units := []u16{cap: text.len}
	for r in text.runes() {
		jsregexp.append_utf16(mut units, u32(r))
	}
	mut runes := []rune{cap: units.len}
	for point in jsregexp.utf16_code_points(jsregexp.js_to_lower(units)) {
		runes << rune(point)
	}
	return runes.string()
}

// match_row ports #matchRow.
fn (m &Minimatch) match_row(file []string, row []MmPart) bool {
	mut file_start := 0
	mut row_start := 0
	if m.options.windows {
		file_start, row_start = after_root(file, row)
	}
	if row.any(it.kind == .globstar) {
		return m.match_globstar(file, row[row_start..], file_start)
	}
	return m.match_run(file, row[row_start..], file_start, file.len)
}

// match_run ports #matchOne: the parts match the names from `start` on, up to `end`.
fn (m &Minimatch) match_run(file []string, parts []MmPart, start int, end int) bool {
	last := if end < file.len { end } else { file.len }
	mut i := start
	mut j := 0
	for i < last && j < parts.len {
		if !m.part_matches(parts[j], file[i]) {
			return false
		}
		i++
		j++
	}
	if j < parts.len {
		return m.options.partial
	}
	return i == last || (i == last - 1 && file[i] == '')
}

// hidden tells the names `**` does not go through.
fn (m &Minimatch) hidden(name string) bool {
	return name == '.' || name == '..' || (!m.options.dot && name.starts_with('.'))
}

struct MmSection {
mut:
	parts []MmPart
	need  int // how many parts it and the ones after it have
}

// match_globstar ports #matchGlobstar.
fn (m &Minimatch) match_globstar(file []string, row []MmPart, start int) bool {
	mut first := -1
	mut last := -1
	for i, part in row {
		if part.kind == .globstar {
			if first < 0 {
				first = i
			}
			last = i
		}
	}
	partial := m.options.partial
	head := row[..first]
	body := if partial {
		row[first + 1..]
	} else if last > first {
		row[first + 1..last]
	} else {
		[]MmPart{}
	}
	tail := if partial { []MmPart{} } else { row[last + 1..] }
	mut index := start
	if head.len > 0 {
		if !m.match_run(file, head, index, index + head.len) {
			return false
		}
		index += head.len
	}
	mut tail_match := 0
	if tail.len > 0 {
		if tail.len + index > file.len {
			return false
		}
		if m.match_run(file, tail, file.len - tail.len, file.len) {
			tail_match = tail.len
		} else {
			// `a/**/*` matches `a/b/`: without the empty name.
			if file.last() != '' || index + tail.len == file.len
				|| !m.match_run(file, tail, file.len - tail.len - 1, file.len) {
				return false
			}
			tail_match = tail.len + 1
		}
	}
	end := file.len - tail_match
	if body.len == 0 {
		for i in index .. end {
			if m.hidden(file[i]) {
				return false
			}
		}
		return partial || tail_match > 0 || index < end
	}
	mut sections := [MmSection{}]
	for part in body {
		if part.kind == .globstar {
			sections << MmSection{}
		} else {
			sections[sections.len - 1].parts << part
		}
	}
	mut need := 0
	for i := sections.len - 1; i >= 0; i-- {
		need += sections[i].parts.len
		sections[i].need = need
	}
	mut walk := MmWalk{
		file:     file
		sections: sections
		end:      end
		has_tail: tail_match > 0
		tried:    []int{len: sections.len, init: -1}
	}
	found, _ := m.match_sections(mut walk, index, 0)
	return found
}

struct MmWalk {
	file     []string
	sections []MmSection
	end      int // where the names of the sections end
	has_tail bool
mut:
	tried []int // the last place each section was looked at
}

// match_sections ports #matchGlobStarBodySections: whether the sections from `index` on are in the names
// from `start` on, and whether it is of use to go on looking (`false`, and not `null`, when a name stops
// `**`).
fn (m &Minimatch) match_sections(mut w MmWalk, start int, index int) (bool, bool) {
	partial := m.options.partial
	if index >= w.sections.len {
		if partial {
			return start >= w.end || (start == w.end - 1 && w.file[start] == ''), true
		}
		for i in start .. w.end {
			if m.hidden(w.file[i]) {
				return false, true
			}
		}
		return w.has_tail || start < w.end, true
	}
	section := w.sections[index]
	after := if partial { w.end } else { w.end - section.need }
	for at := start; at <= after; at++ {
		if at <= w.tried[index] {
			return false, true
		}
		w.tried[index] = at
		if m.match_run(w.file, section.parts, at, at + section.parts.len) && index < globstar_limit {
			found, goes_on := m.match_sections(mut w, at + section.parts.len, index + 1)
			if found || !goes_on {
				return found, goes_on
			}
		}
		if at < after && m.hidden(w.file[at]) {
			return false, true
		}
	}
	return partial, false
}

// glob_set is globSet of a pattern: its alternatives, without the `!`s before it. A comment and an empty
// pattern have none.
pub fn glob_set(pattern string) []string {
	if pattern == '' || pattern.starts_with('#') {
		return []
	}
	return brace_expand(pattern.trim_left('!'))
}

// walk_start is the directory whose files the pattern, one without braces, may match, and whether it
// may match the ones of the directories inside.
pub fn (m &Minimatch) walk_start() (string, bool) {
	row := if m.set.len > 0 { m.set[0] } else { []MmPart{} }
	mut base := []string{}
	// The last part names files, also when it is only a text.
	for base.len < row.len - 1 && row[base.len].kind == .text {
		base << row[base.len].text
	}
	rest := row[base.len..]
	dir := base.join('/')
	return if dir == '' { '/' } else { dir }, rest.len > 1 || rest.any(it.kind == .globstar)
}

// is_negated tells whether the pattern has an odd number of `!` before it.
pub fn (m &Minimatch) is_negated() bool {
	return m.negate
}
