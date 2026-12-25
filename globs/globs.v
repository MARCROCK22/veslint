// The patterns of the `files` and the `ignores` of a configuration, as ESLint matches them: @eslint/config-array
// 0.23.7 with minimatch 11.0.22 and its option `dot` (a name that starts with `.` is as any other).
// The paths are relative and have no `.` nor `..`, so what minimatch does with those, and with Windows
// drives (`c:/a`), is not here. Nor is what it gets wrong where it matches the members of a set as one
// group: a class that has no characters (`{a*,[b-a]}`) spoils the others.
module globs

// The most `**` with something after them that a match goes through (maxGlobstarRecursion).
const globstar_limit = 200

// Row is a pattern without braces, by its parts; a part is none where it is `**`.
type Row = []?Segment

// Glob is a compiled pattern.
pub struct Glob {
	rows []Row
pub:
	negated bool // it starts with `!`: what it matches is not ignored after all
}

// new_glob compiles a pattern. The `!` at its start are not part of what it matches.
pub fn new_glob(pattern string) !Glob {
	if pattern.starts_with('#') {
		// A comment.
		return Glob{}
	}
	negated := pattern.starts_with('!')
	if pattern == '' {
		return Glob{}
	}
	mut rows := []Row{}
	for expanded in brace_expand(pattern.trim_left('!')) {
		mut row := Row([]?Segment{})
		for part in joined_parts(split_path(expanded), 0) {
			if part == '**' {
				row << ?Segment(none)
			} else {
				row << new_segment(part, false, false) or {
					return error('the pattern "${pattern}" cannot be read: ${err.msg()}')
				}
			}
		}
		rows << row
	}
	return Glob{
		rows:    rows
		negated: negated
	}
}

// split_path splits a path or a pattern at each run of `/`.
fn split_path(path string) []string {
	mut out := []string{}
	for i, part in path.split('/') {
		// The empty text between two `/` is not a part; before the first one or after the last one,
		// it is.
		if part == '' && i > 0 && i < path.count('/') {
			continue
		}
		out << part
	}
	if out.len == 1 && path.len > 0 && out[0] == '' {
		// Only `/`s.
		out << ''
	}
	return out
}

// joined_parts ports levelOneOptimize: `**/**` is `**`, and a name and the `..` after it are nothing. The
// first `root` parts stay.
fn joined_parts(parts []string, root int) []string {
	mut out := []string{}
	for part in parts {
		previous := if out.len > 0 { out[out.len - 1] } else { '' }
		if part == '**' && previous == '**' {
			continue
		}
		if part == '..' && out.len > root && previous !in ['', '..', '.', '**'] {
			out.pop()
			continue
		}
		out << part
	}
	return if out.len == 0 { [''] } else { out }
}

// matches tells whether the pattern (without its `!`) matches a path relative to its directory, with
// `/` between its names and at its end when it is a directory.
pub fn (g &Glob) matches(path string) bool {
	parts := split_path(path)
	return g.rows.any(row_matches(it, parts))
}

// part_matches: an empty name is only an empty part.
fn part_matches(part ?Segment, name string) bool {
	segment := part or { return false }
	if name == '' {
		return segment.items.len == 0
	}
	return segment.matches(name, true)
}

// run_matches ports #matchOne: the parts match the names from `from` up to `end`, or up to one before
// the last one when that is the empty one after a `/`.
fn run_matches(row []?Segment, names []string, from int, end int) bool {
	mut i := from
	mut j := 0
	for i < end && j < row.len {
		if !part_matches(row[j], names[i]) {
			return false
		}
		i++
		j++
	}
	if j < row.len {
		return false
	}
	return i == end || (i == end - 1 && names[i] == '')
}

// row_matches ports #matchRow and #matchGlobstar.
fn row_matches(row Row, names []string) bool {
	mut first := -1
	mut last := -1
	for i, part in row {
		if part == none {
			if first < 0 {
				first = i
			}
			last = i
		}
	}
	if first < 0 {
		return run_matches(row, names, 0, names.len)
	}
	head := row[..first]
	tail := row[last + 1..]
	if head.len > 0 && (head.len > names.len || !run_matches(head, names, 0, head.len)) {
		return false
	}
	start := head.len
	mut tail_len := 0
	if tail.len > 0 {
		if tail.len + start > names.len {
			return false
		}
		if run_matches(tail, names, names.len - tail.len, names.len) {
			tail_len = tail.len
		} else {
			// `a/**/*` matches `a/b/`: without the empty name.
			if names[names.len - 1] != '' || start + tail.len == names.len
				|| !run_matches(tail, names, names.len - tail.len - 1, names.len) {
				return false
			}
			tail_len = tail.len + 1
		}
	}
	end := names.len - tail_len
	if first == last {
		return tail_len > 0 || start < end
	}
	// The runs of parts between two `**`.
	mut sections := []Row{}
	mut section := Row([]?Segment{})
	for part in row[first + 1..last] {
		if part == none {
			sections << section
			section = Row([]?Segment{})
		} else {
			section << part
		}
	}
	sections << section
	mut walk := Walk{
		names:    names
		sections: sections
		end:      end
		has_tail: tail_len > 0
	}
	return walk.from(start, 0)
}

struct Walk {
	names    []string
	sections []Row
	end      int
	has_tail bool
mut:
	tried map[int]bool
}

// from ports #matchGlobStarBodySections: whether the sections from `index` on are, in order, in the
// names from `start` on.
fn (mut w Walk) from(start int, index int) bool {
	if index == w.sections.len {
		return w.has_tail || start < w.end
	}
	section := w.sections[index]
	mut need := 0
	for other in w.sections[index..] {
		need += other.len
	}
	for at := start; at <= w.end - need; at++ {
		key := index * (w.names.len + 1) + at
		if key in w.tried {
			return false
		}
		w.tried[key] = true
		if index < globstar_limit && run_matches(section, w.names, at, at + section.len)
			&& w.from(at + section.len, index + 1) {
			return true
		}
	}
	return false
}

// Ignores are the patterns of an `ignores`, for paths relative to the directory they are of.
pub struct Ignores {
	globs []Glob
mut:
	directories map[string]bool // the directories already looked at
}

// new_ignores compiles the patterns, in their order.
pub fn new_ignores(patterns []string) !Ignores {
	mut compiled := []Glob{cap: patterns.len}
	for pattern in patterns {
		compiled << new_glob(normal_pattern(pattern))!
	}
	return Ignores{
		globs: compiled
	}
}

// matches ports matchesIgnores: the last pattern that says something of the path decides. The
// `ignores` of a configuration for some files looks at the path alone, not at its directories.
pub fn (i &Ignores) matches(path string) bool {
	mut ignored := false
	for glob in i.globs {
		if ignored == glob.negated && glob.matches(path) {
			ignored = !glob.negated
		}
	}
	return ignored
}

// ignores tells whether a file is ignored, by its path relative to the directory of the patterns, with
// `/`: one of its directories is (and then no pattern brings the file back), or the file itself.
pub fn (mut i Ignores) ignores(path string) bool {
	mut at := 0
	for {
		slash := path.index_after('/', at) or { break }
		directory := path[..slash + 1]
		if directory !in i.directories {
			i.directories[directory] = i.matches(directory)
		}
		if i.directories[directory] {
			return true
		}
		at = slash + 1
	}
	return i.matches(path)
}

// Files is an element of the `files` of a configuration: a pattern, or several that a file must match
// all.
pub struct Files {
	globs []Glob
}

// new_files compiles the patterns of an element.
pub fn new_files(patterns []string) !Files {
	mut compiled := []Glob{cap: patterns.len}
	for pattern in patterns {
		normal := normal_pattern(pattern)
		// Each `!` turns the match around.
		compiled << Glob{
			...new_glob(normal)!
			negated: (normal.len - normal.trim_left('!').len) % 2 == 1
		}
	}
	return Files{
		globs: compiled
	}
}

// matches tells whether the patterns match a path relative to the directory of the configuration, with
// `/`. A pattern that starts with `!` matches what its rest does not.
pub fn (f &Files) matches(path string) bool {
	return f.globs.all(it.matches(path) != it.negated)
}

// normal_pattern is a pattern as normalizePattern writes it: `./a` is `a`.
fn normal_pattern(pattern string) string {
	return if pattern.starts_with('./') {
		pattern[2..]
	} else if pattern.starts_with('!./') {
		'!' + pattern[3..]
	} else {
		pattern
	}
}
