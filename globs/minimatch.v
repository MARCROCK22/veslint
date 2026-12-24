module globs

import jsregexp

// Port of minimatch 10.2.6 (the one of eslint-plugin-import-x 4.20.4), with its options: unlike Glob,
// which only knows the paths ESLint's `ignores` see, it takes any path (`../a`, `./a`, `/a`, `C:/a`)
// and any pattern. A part of a pattern becomes the regular expression minimatch makes of it
// (minimatch_ast.v), run by jsregexp.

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
	regex    // the name matches `regex`
	globstar // `**`
	// The tests minimatch has for the most common parts (`fastTest`), which take the place of the
	// regular expression: what they say of `.`, `..` and the empty name is not always the same.
	star          // `*`
	star_dot_ext  // `*.ts`: `text` is what follows the stars
	qmarks        // `???.ts`: `count` characters in all, the last ones `text`
	star_dot_star // `*.*`
	dot_star      // `.*`
}

struct MmPart {
	kind  MmKind
	text  string
	count int
	regex jsregexp.JsRegex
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

// new_minimatch ports `new Minimatch(pattern, options)`: an error when a part of the pattern makes a
// regular expression that does not compile, as there.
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
	mut set := [][]MmPart{}
	for expanded in if options.nobrace { [pattern] } else { brace_expand(pattern) } {
		mut parts := mm_split(expanded, options)
		if options.noglobstar {
			parts = parts.map(if it == '**' { '*' } else { it })
		}
		mut row := []MmPart{}
		for part in joined_parts(parts) {
			row << mm_part(part, options)!
		}
		set << row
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
	magic, text, flags := mm_pattern(pattern, options)
	if !magic {
		return MmPart{
			text: text
		}
	}
	rest := pattern.trim_left('*')
	stars := pattern.len - rest.len
	if stars > 0 && rest == '' {
		return MmPart{
			kind: .star
		}
	}
	if stars > 0 && !rest.contains_any('+@!?*[(') {
		return MmPart{
			kind: .star_dot_ext
			text: if options.nocase { mm_lower(rest) } else { rest }
		}
	}
	after := pattern.trim_left('?')
	marks := pattern.len - after.len
	if marks > 0 && !after.contains_any('+@!?*[(') {
		return MmPart{
			kind:  .qmarks
			text:  if options.nocase { mm_lower(after) } else { after }
			count: utf16_length(pattern)
		}
	}
	if rest.starts_with('.') && rest.len > 1 && rest[1..].trim_left('*') == '' {
		return MmPart{
			kind: if stars > 0 { .star_dot_star } else { .dot_star }
		}
	}
	return MmPart{
		kind:  .regex
		regex: jsregexp.js_regex_new('^${text}$', flags)!
	}
}

fn utf16_length(text string) int {
	mut length := 0
	for r in text.runes() {
		length += if r > 0xffff { 2 } else { 1 }
	}
	return length
}

fn mm_units(text string) []u16 {
	mut units := []u16{cap: text.len}
	for r in text.runes() {
		jsregexp.append_utf16(mut units, u32(r))
	}
	return units
}

fn mm_lower(text string) string {
	return string_of_units(jsregexp.js_to_lower(mm_units(text)))
}

fn string_of_units(units []u16) string {
	mut runes := []rune{cap: units.len}
	for point in jsregexp.utf16_code_points(units) {
		runes << rune(point)
	}
	return runes.string()
}

fn (m &Minimatch) part_matches(part MmPart, name string) bool {
	match part.kind {
		.text {
			return name == part.text
		}
		.regex {
			return part.regex.test(mm_units(name)) or { false }
		}
		.globstar {
			return false
		}
		.star {
			return name != '' && m.visible(name)
		}
		.star_dot_ext {
			if !m.options.dot && name.starts_with('.') {
				return false
			}
			return if m.options.nocase {
				mm_lower(name).ends_with(part.text)
			} else {
				name.ends_with(part.text)
			}
		}
		.qmarks {
			if utf16_length(name) != part.count || !m.visible(name) {
				return false
			}
			return if m.options.nocase {
				mm_lower(name).ends_with(part.text)
			} else {
				name.ends_with(part.text)
			}
		}
		.star_dot_star {
			return m.visible(name) && name.contains('.')
		}
		.dot_star {
			return name !in ['.', '..'] && name.starts_with('.')
		}
	}
}

// visible: the name is not `.` nor `..` and, without the option `dot`, does not start with `.`.
fn (m &Minimatch) visible(name string) bool {
	return if m.options.dot { name !in ['.', '..'] } else { !name.starts_with('.') }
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
		if m.match_one(file, row) {
			return if m.options.flip_negate { true } else { !m.negate }
		}
	}
	return if m.options.flip_negate { false } else { m.negate }
}

fn mm_is_drive(name string) bool {
	return name.len == 2 && name[0].is_letter() && name[1] == `:`
}

// mm_drive_index is where a path or a pattern has its drive: 0 for `c:/a`, 3 for `//?/c:/a`, else -1.
fn mm_drive_index(names []string) int {
	if names.len > 0 && mm_is_drive(names[0]) {
		return 0
	}
	if names.len > 3 && names[0] == '' && names[1] == '' && names[2] == '?' && mm_is_drive(names[3]) {
		return 3
	}
	return -1
}

// match_one ports matchOne.
fn (m &Minimatch) match_one(file []string, pattern []MmPart) bool {
	mut row := unsafe { pattern }
	mut file_start := 0
	mut row_start := 0
	if m.options.windows {
		texts := pattern.map(if it.kind == .text { it.text } else { '*' })
		file_drive := mm_drive_index(file)
		row_drive := mm_drive_index(texts)
		if file_drive >= 0 && row_drive >= 0
			&& file[file_drive].to_lower_ascii() == texts[row_drive].to_lower_ascii() {
			row = pattern.clone()
			row[row_drive] = MmPart{
				text: file[file_drive]
			}
			file_start = file_drive
			row_start = row_drive
		}
	}
	if row.any(it.kind == .globstar) {
		return m.match_globstar(file, row, file_start, row_start)
	}
	return m.match_run(file, row, file_start, row_start)
}

// match_run ports #matchOne.
fn (m &Minimatch) match_run(file []string, pattern []MmPart, file_start int, pattern_start int) bool {
	mut i := file_start
	mut j := pattern_start
	for i < file.len && j < pattern.len {
		if !m.part_matches(pattern[j], file[i]) {
			return false
		}
		i++
		j++
	}
	if i == file.len && j == pattern.len {
		return true
	}
	if i == file.len {
		return m.options.partial
	}
	return i == file.len - 1 && file[i] == ''
}

// hidden tells the names `**` does not go through.
fn (m &Minimatch) hidden(name string) bool {
	return name == '.' || name == '..' || (!m.options.dot && name.starts_with('.'))
}

struct MmSection {
	parts []MmPart
mut:
	after int // the last place it can be at
}

// match_globstar ports #matchGlobstar.
fn (m &Minimatch) match_globstar(file []string, pattern []MmPart, file_start int, pattern_start int) bool {
	mut first := -1
	mut last := -1
	for i in pattern_start .. pattern.len {
		if pattern[i].kind == .globstar {
			if first < 0 {
				first = i
			}
			last = i
		}
	}
	head := pattern[pattern_start..first]
	partial := m.options.partial
	body := if partial {
		pattern[first + 1..]
	} else {
		pattern[first + 1..if last > first {
			last
		} else {
			first + 1
		}]
	}
	tail := if partial { []MmPart{} } else { pattern[last + 1..] }
	mut index := file_start
	if head.len > 0 {
		end := if index + head.len > file.len { file.len } else { index + head.len }
		if !m.match_run(file[index..end], head, 0, 0) {
			return false
		}
		index += head.len
	}
	mut tail_match := 0
	if tail.len > 0 {
		if tail.len + index > file.len {
			return false
		}
		mut tail_start := file.len - tail.len
		if m.match_run(file, tail, tail_start, 0) {
			tail_match = tail.len
		} else {
			if file[file.len - 1] != '' || index + tail.len == file.len {
				return false
			}
			tail_start--
			if !m.match_run(file, tail, tail_start, 0) {
				return false
			}
			tail_match = tail.len + 1
		}
	}
	if body.len == 0 {
		mut saw_some := tail_match > 0
		for i := index; i < file.len - tail_match; i++ {
			saw_some = true
			if m.hidden(file[i]) {
				return false
			}
		}
		return partial || saw_some
	}
	mut sections := []MmSection{}
	mut section := []MmPart{}
	for part in body {
		if part.kind == .globstar {
			sections << MmSection{
				parts: section
			}
			section = []MmPart{}
		} else {
			section << part
		}
	}
	sections << MmSection{
		parts: section
	}
	// The last place of a section leaves room for the ones after it. minimatch numbers the sums of the
	// lengths from the end: the place of each section takes the sum of as many sections as there are
	// after it, but of the first ones.
	mut sums := [0]
	for s in sections[..sections.len - 1] {
		sums << sums.last() + s.parts.len
	}
	length := file.len - tail_match
	for i in 0 .. sections.len {
		sections[i].after = length - (sums[sections.len - 1 - i] + sections[i].parts.len)
	}
	found, _ := m.match_sections(file, sections, index, 0, 0, tail_match > 0)
	return found
}

// match_sections ports #matchGlobStarBodySections: whether it matches, and whether it is of use to go
// on looking (`false`, and not `null`, when a name stops `**`).
fn (m &Minimatch) match_sections(file []string, sections []MmSection, start int, index int, depth int, tail bool) (bool, bool) {
	if index >= sections.len {
		mut saw_tail := tail
		for i := start; i < file.len; i++ {
			saw_tail = true
			if m.hidden(file[i]) {
				return false, true
			}
		}
		return saw_tail, true
	}
	section := sections[index]
	mut at := start
	for at <= section.after {
		end := if at + section.parts.len > file.len { file.len } else { at + section.parts.len }
		if depth < globstar_limit && m.match_run(file[..end], section.parts, at, 0) {
			found, goes_on := m.match_sections(file, sections, at + section.parts.len, index + 1,
				depth + 1, tail)
			if found || !goes_on {
				return found, goes_on
			}
		}
		if at < file.len && m.hidden(file[at]) {
			return false, true
		}
		at++
	}
	return m.options.partial, m.options.partial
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
