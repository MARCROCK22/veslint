module globs

import jsregexp

// The AST class of minimatch 10.2.6 (dist/esm/ast.js), with its parseClass and unescape: the regular
// expression of one part of a pattern. The regular expressions are the same texts, so that what
// minimatch gets wrong is the same here.

// MmChild is a child of a node: a text, or a node by its index.
type MmChild = int | string

// MmNode is an AST: an extended group (`@(a|b)`) when `typ` is not 0.
struct MmNode {
mut:
	typ          u8
	parent       int = -1
	parent_index int
	parts        []MmChild
	magic        bool
	uflag        bool
	empty_ext    bool
	// str is the text it was read from (toString), kept until the node changes.
	has_str bool
	str     string
}

struct MmTree {
	options MinimatchOptions
mut:
	nodes       []MmNode
	negs        []int
	filled_negs bool
}

const mm_star = '[^/]*?'
const mm_star_no_empty = '[^/]+?'
const mm_no_traversal = '(?!(?:^|/)\\.\\.?(?:$|/))'
const mm_no_dot = '(?!\\.)'
const mm_max_depth = 2

// The groups whose alternatives can become those of the group they are in (adoptionMap), those that
// can with an empty alternative more (adoptionWithSpaceMap), and both (adoptionAnyMap).
const mm_adoption = {
	'!': '@'
	'?': '?@'
	'@': '@'
	'*': '*+?@'
	'+': '+@'
}
const mm_adoption_with_space = {
	'!': '?'
	'@': '?'
	'+': '?*'
}
const mm_adoption_any = {
	'!': '?@'
	'?': '?@'
	'@': '?@'
	'*': '*+?@'
	'+': '+@?*'
}

// mm_usurp is what a group with only another group in it is (usurpMap), 0 when it stays.
fn mm_usurp(parent u8, child u8) u8 {
	if parent == `!` && child == `!` {
		return `@`
	}
	if parent == `?` && child in [`*`, `+`] {
		return `*`
	}
	if parent == `@` {
		return child
	}
	if parent == `+` && child in [`?`, `*`] {
		return `*`
	}
	return 0
}

// mm_pattern ports AST.fromGlob(pattern, options).toMMPattern(): the source of the regular expression
// and its flags or, without magic, the text the name must be.
fn mm_pattern(pattern string, options MinimatchOptions) (bool, string, string) {
	mut t := MmTree{
		options: options
	}
	root := t.add(0, -1)
	t.parse(pattern.runes(), root, 0, 0)
	glob := t.text_of(root)
	re, body, magic := t.source(root, options.dot)
	if !magic && !(options.nocase && mm_upper(glob) != mm_lower(glob)) {
		return false, body, ''
	}
	mut flags := if options.nocase { 'i' } else { '' }
	if t.nodes[root].uflag {
		flags += 'u'
	}
	return true, re, flags
}

fn mm_upper(text string) string {
	return string_of_units(jsregexp.js_to_upper(mm_units(text)))
}

// add is `new AST(typ, parent)`.
fn (mut t MmTree) add(typ u8, parent int) int {
	index := t.nodes.len
	t.nodes << MmNode{
		typ:          typ
		parent:       parent
		parent_index: if parent >= 0 { t.nodes[parent].parts.len } else { 0 }
		magic:        typ != 0
	}
	if typ == `!` && !t.filled_negs {
		t.negs << index
	}
	return index
}

fn (mut t MmTree) push_text(node int, text string) {
	if text != '' {
		t.nodes[node].parts << MmChild(text)
	}
}

fn (mut t MmTree) text_of(node int) string {
	if t.nodes[node].has_str {
		return t.nodes[node].str
	}
	mut texts := []string{}
	for part in t.nodes[node].parts.clone() {
		texts << match part {
			string { part }
			int { t.text_of(part) }
		}
	}
	typ := t.nodes[node].typ
	str := if typ == 0 { texts.join('') } else { typ.ascii_str() + '(' + texts.join('|') + ')' }
	t.nodes[node].str = str
	t.nodes[node].has_str = true
	return str
}

fn (t &MmTree) is_start(node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return true
	}
	if !t.is_start(parent) {
		return false
	}
	// What has only negations before it is still at the start.
	for i in 0 .. t.nodes[node].parent_index {
		if i >= t.nodes[parent].parts.len {
			return false
		}
		part := t.nodes[parent].parts[i]
		if part is int {
			if t.nodes[part].typ == `!` {
				continue
			}
		}
		return false
	}
	return true
}

fn (t &MmTree) is_end(node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 || t.nodes[parent].typ == `!` {
		return true
	}
	if !t.is_end(parent) {
		return false
	}
	return t.nodes[node].typ == 0
		|| t.nodes[node].parent_index == t.nodes[parent].parts.len - 1
}

// copy_in ports copyIn (and clone): the child goes, copied, at the end of the node.
fn (mut t MmTree) copy_in(node int, part MmChild) {
	match part {
		string {
			t.push_text(node, part)
		}
		int {
			cloned := t.add(t.nodes[part].typ, node)
			for child in t.nodes[part].parts.clone() {
				t.copy_in(cloned, child)
			}
			t.nodes[node].parts << MmChild(cloned)
		}
	}
}

// fill_negs ports #fillNegs: what comes after a negation is put in its alternatives, because it
// matches as much as it can.
fn (mut t MmTree) fill_negs() {
	if t.filled_negs {
		return
	}
	t.text_of(0)
	t.filled_negs = true
	for t.negs.len > 0 {
		n := t.negs.pop()
		if t.nodes[n].typ != `!` {
			continue
		}
		mut p := n
		mut pp := t.nodes[p].parent
		for pp >= 0 {
			for i := t.nodes[p].parent_index + 1; t.nodes[pp].typ == 0 && i < t.nodes[pp].parts.len; i++ {
				for part in t.nodes[n].parts.clone() {
					if part is int {
						t.copy_in(part, t.nodes[pp].parts[i])
					}
				}
			}
			p = pp
			pp = t.nodes[p].parent
		}
	}
}

fn mm_is_ext(c rune) bool {
	return c in [`!`, `?`, `+`, `*`, `@`]
}

// MmClassScan follows the classes (`[…]`) and the escapes of a pattern, where a group does not start.
struct MmClassScan {
mut:
	escaping bool
	in_class bool
	start    int = -1
	negated  bool
}

// takes tells whether the character before `i` is only a character.
fn (mut s MmClassScan) takes(c rune, i int) bool {
	if s.escaping || c == `\\` {
		s.escaping = !s.escaping
		return true
	}
	if s.in_class {
		if i == s.start + 1 {
			if c in [`^`, `!`] {
				s.negated = true
			}
		} else if c == `]` && !(i == s.start + 2 && s.negated) {
			s.in_class = false
		}
		return true
	}
	if c == `[` {
		s.in_class = true
		s.start = i
		s.negated = false
		return true
	}
	return false
}

// parse ports #parseAST: where it ends.
fn (mut t MmTree) parse(str []rune, ast int, pos int, depth int) int {
	mut scan := MmClassScan{}
	mut acc := []rune{}
	if t.nodes[ast].typ == 0 {
		mut i := pos
		for i < str.len {
			c := str[i]
			i++
			if scan.takes(c, i) {
				acc << c
				continue
			}
			if !t.options.noext && mm_is_ext(c) && i < str.len && str[i] == `(` && depth <= mm_max_depth {
				t.push_text(ast, acc.string())
				acc = []rune{}
				ext := t.add(u8(c), ast)
				i = t.parse(str, ext, i, depth + 1)
				t.nodes[ast].parts << MmChild(ext)
				continue
			}
			acc << c
		}
		t.push_text(ast, acc.string())
		return i
	}
	// A group: `pos` is its `(`.
	mut i := pos + 1
	mut part := t.add(0, ast)
	mut parts := []int{}
	for i < str.len {
		c := str[i]
		i++
		if scan.takes(c, i) {
			acc << c
			continue
		}
		if !t.options.noext && mm_is_ext(c) && i < str.len && str[i] == `(` {
			adopts := t.can_adopt_type(ast, u8(c), mm_adoption_any)
			if depth <= mm_max_depth || adopts {
				t.push_text(part, acc.string())
				acc = []rune{}
				ext := t.add(u8(c), part)
				t.nodes[part].parts << MmChild(ext)
				i = t.parse(str, ext, i, depth + if adopts { 0 } else { 1 })
				continue
			}
		}
		if c == `|` {
			t.push_text(part, acc.string())
			acc = []rune{}
			parts << part
			part = t.add(0, ast)
			continue
		}
		if c == `)` {
			if acc.len == 0 && t.nodes[ast].parts.len == 0 {
				t.nodes[ast].empty_ext = true
			}
			t.push_text(part, acc.string())
			parts << part
			for alternative in parts {
				t.nodes[ast].parts << MmChild(alternative)
			}
			return i
		}
		acc << c
	}
	// A group that is not closed is its text.
	t.nodes[ast].typ = 0
	t.nodes[ast].magic = false
	t.nodes[ast].parts = [MmChild(str[pos - 1..].string())]
	return i
}

fn (t &MmTree) can_adopt_type(node int, typ u8, types map[string]string) bool {
	accepted := types[t.nodes[node].typ.ascii_str()] or { return false }
	return accepted.contains(typ.ascii_str())
}

// only_group is the group that is all an alternative has (`child.#parts[0]`), or -1.
fn (t &MmTree) only_group(node int, child int) int {
	if t.nodes[child].typ != 0 || t.nodes[child].parts.len != 1 || t.nodes[node].typ == 0 {
		return -1
	}
	group := t.nodes[child].parts[0]
	if group is int {
		if t.nodes[group].typ != 0 {
			return group
		}
	}
	return -1
}

// adopt ports #adopt: the alternatives of the group in the alternative `index` take its place.
fn (mut t MmTree) adopt(node int, group int, index int) {
	parts := t.nodes[group].parts.clone()
	mut out := []MmChild{}
	out << t.nodes[node].parts[..index]
	out << parts
	out << t.nodes[node].parts[index + 1..]
	t.nodes[node].parts = out
	for part in parts {
		if part is int {
			t.nodes[part].parent = node
		}
	}
	t.nodes[node].has_str = false
}

// flatten ports #flatten.
fn (mut t MmTree) flatten(node int) {
	if t.nodes[node].typ == 0 {
		for part in t.nodes[node].parts.clone() {
			if part is int {
				t.flatten(part)
			}
		}
		t.nodes[node].has_str = false
		return
	}
	for _ in 0 .. 10 {
		mut done := true
		for i := 0; i < t.nodes[node].parts.len; i++ {
			part := t.nodes[node].parts[i]
			mut child := -1
			if part is int {
				child = part
			}
			if child < 0 {
				continue
			}
			t.flatten(child)
			group := t.only_group(node, child)
			if group < 0 {
				continue
			}
			typ := t.nodes[group].typ
			if t.can_adopt_type(node, typ, mm_adoption) {
				done = false
				t.adopt(node, group, i)
			} else if t.can_adopt_type(node, typ, mm_adoption_with_space) {
				done = false
				blank := t.add(0, group)
				t.nodes[blank].parts << MmChild('')
				t.nodes[group].parts << MmChild(blank)
				t.adopt(node, group, i)
			} else if t.nodes[node].parts.len == 1 {
				usurped := mm_usurp(t.nodes[node].typ, typ)
				if usurped == 0 {
					continue
				}
				done = false
				parts := t.nodes[group].parts.clone()
				for other in parts {
					if other is int {
						t.nodes[other].parent = node
					}
				}
				t.nodes[node].parts = parts
				t.nodes[node].typ = usurped
				t.nodes[node].has_str = false
				t.nodes[node].empty_ext = false
			}
		}
		if done {
			break
		}
	}
	t.nodes[node].has_str = false
}

// source ports toRegExpSource: the source of the regular expression, the text without escapes, and
// whether it has magic.
fn (mut t MmTree) source(node int, dot bool) (string, string, bool) {
	if node == 0 {
		t.flatten(0)
		t.fill_negs()
	}
	if t.nodes[node].typ == 0 {
		return t.text_source(node, dot)
	}
	typ := t.nodes[node].typ
	at_start := t.is_start(node)
	at_end := t.is_end(node)
	mut body := t.alternatives(node, dot)
	if at_start && at_end && body == '' && typ != `!` {
		// Only an empty group is its text.
		text := t.text_of(node)
		t.nodes[node].parts = [MmChild(text)]
		t.nodes[node].typ = 0
		t.nodes[node].magic = false
		return text, mm_unescape(text), false
	}
	mut with_dots := ''
	if typ in [`*`, `+`] && !dot {
		with_dots = t.alternatives(node, true)
	}
	if with_dots == body {
		with_dots = ''
	}
	if with_dots != '' {
		body = '(?:${body})(?:${with_dots})*?'
	}
	no_dot := if at_start && !dot { mm_no_dot } else { '' }
	mut out := ''
	if typ == `!` && t.nodes[node].empty_ext {
		out = no_dot + mm_star_no_empty
	} else if typ == `!` {
		out = '(?:(?!(?:' + body + '))' + no_dot + mm_star + ')'
	} else {
		close := if typ == `@` {
			')'
		} else if typ == `?` {
			')?'
		} else if typ == `+` && with_dots != '' {
			')'
		} else if typ == `*` && with_dots != '' {
			')?'
		} else {
			')' + typ.ascii_str()
		}
		out = '(?:' + body + close
	}
	return out, mm_unescape(body), t.nodes[node].magic
}

// text_source is toRegExpSource of what is not a group.
fn (mut t MmTree) text_source(node int, dot bool) (string, string, bool) {
	at_start := t.is_start(node)
	at_end := t.is_end(node)
	parts := t.nodes[node].parts.clone()
	no_empty := at_start && at_end && !parts.any(it is int)
	mut src := ''
	for part in parts {
		mut re := ''
		mut magic := false
		mut uflag := false
		match part {
			string {
				re, magic, uflag = mm_parse_glob(part, t.nodes[node].magic, no_empty)
			}
			int {
				re, _, magic = t.source(part, dot)
				uflag = t.nodes[part].uflag
			}
		}
		t.nodes[node].magic = t.nodes[node].magic || magic
		t.nodes[node].uflag = t.nodes[node].uflag || uflag
		src += re
	}
	mut start := ''
	if at_start && parts.len > 0 {
		first := parts[0]
		if first is string {
			if !(parts.len == 1 && first in ['.', '..']) {
				if (dot && mm_starts_pattern(src, 0))
					|| (src.starts_with('\\.') && mm_starts_pattern(src, 2))
					|| (src.starts_with('\\.\\.') && mm_starts_pattern(src, 4)) {
					start = mm_no_traversal
				} else if !dot && mm_starts_pattern(src, 0) {
					start = mm_no_dot
				}
			}
		}
	}
	mut end := ''
	parent := t.nodes[node].parent
	if at_end && t.filled_negs && parent >= 0 && t.nodes[parent].typ == `!` {
		end = '(?:$|\\/)'
	}
	return start + src + end, mm_unescape(src), t.nodes[node].magic
}

// mm_starts_pattern: the character at `at` is one of addPatternStart.
fn mm_starts_pattern(src string, at int) bool {
	return at < src.len && src[at] in [`[`, `.`]
}

// alternatives ports #partsToRegExp.
fn (mut t MmTree) alternatives(node int, dot bool) string {
	whole := t.is_start(node) && t.is_end(node)
	mut out := []string{}
	for part in t.nodes[node].parts.clone() {
		if part is int {
			re, _, _ := t.source(part, dot)
			t.nodes[node].uflag = t.nodes[node].uflag || t.nodes[part].uflag
			if re != '' || !whole {
				out << re
			}
		}
	}
	return out.join('|')
}

// mm_escape escapes the characters a regular expression gives a meaning to (regExpEscape).
fn mm_escape(c rune) string {
	special := c in [`-`, `[`, `]`, `{`, `}`, `(`, `)`, `*`, `+`, `?`, `.`, `,`, `\\`, `^`, `$`,
		`|`, `#`]
	return if special || mm_is_space(c) { '\\' + c.str() } else { c.str() }
}

// mm_is_space is `\s`.
fn mm_is_space(c rune) bool {
	code := u32(c)
	return (code >= 9 && code <= 13) || (code >= 0x2000 && code <= 0x200a)
		|| code in [u32(0x20), 0xa0, 0x1680, 0x2028, 0x2029, 0x202f, 0x205f, 0x3000, 0xfeff]
}

// mm_parse_glob ports #parseGlob: the regular expression of a text without groups, whether it has
// magic and whether it needs the flag `u`.
fn mm_parse_glob(text string, has_magic bool, no_empty bool) (string, bool, bool) {
	glob := text.runes()
	mut magic := has_magic
	mut uflag := false
	mut escaping := false
	mut in_star := false
	mut re := ''
	for i := 0; i < glob.len; i++ {
		c := glob[i]
		if escaping {
			escaping = false
			if c in [`(`, `)`, `.`, `*`, `{`, `}`, `+`, `?`, `[`, `]`, `^`, `$`, `\\`, `!`] {
				re += '\\'
			}
			re += c.str()
			continue
		}
		if c == `*` {
			if in_star {
				continue
			}
			in_star = true
			re += if no_empty && text.trim_left('*') == '' { mm_star_no_empty } else { mm_star }
			magic = true
			continue
		}
		in_star = false
		if c == `\\` {
			if i == glob.len - 1 {
				re += '\\\\'
			} else {
				escaping = true
			}
			continue
		}
		if c == `[` {
			src, needs_u, consumed, is_magic := mm_parse_class(glob, i)
			if consumed > 0 {
				re += src
				uflag = uflag || needs_u
				i += consumed - 1
				magic = magic || is_magic
				continue
			}
		}
		if c == `?` {
			re += '[^/]'
			magic = true
			continue
		}
		re += mm_escape(c)
	}
	return re, magic, uflag
}

// mm_unescape ports unescape (without its options).
fn mm_unescape(text string) string {
	s := text.runes()
	// `/((?!\\).|^)\[([^/\\])\]/g`: `[a]` is `a`, unless a backslash is before it.
	mut first := []rune{}
	mut i := 0
	for i < s.len {
		if i + 3 < s.len && s[i + 1] == `[` && s[i + 3] == `]` && s[i + 2] !in [`/`, `\\`]
			&& s[i] !in [`\\`, `\n`, `\r`] {
			first << s[i]
			first << s[i + 2]
			i += 4
			continue
		}
		if i == 0 && s.len > 2 && s[0] == `[` && s[2] == `]` && s[1] !in [`/`, `\\`] {
			first << s[1]
			i = 3
			continue
		}
		first << s[i]
		i++
	}
	// `/\\([^/])/g`: the character after a backslash.
	mut out := []rune{}
	i = 0
	for i < first.len {
		if first[i] == `\\` && i + 1 < first.len && first[i + 1] != `/` {
			out << first[i + 1]
			i += 2
			continue
		}
		out << first[i]
		i++
	}
	return out.string()
}

struct MmPosixClass {
	name       string
	properties string
	uflag      bool
	negated    bool
}

// posixClasses, which are not those of minimatch 11 (posix_classes).
const mm_posix_classes = [
	MmPosixClass{'[:alnum:]', '\\p{L}\\p{Nl}\\p{Nd}', true, false},
	MmPosixClass{'[:alpha:]', '\\p{L}\\p{Nl}', true, false},
	MmPosixClass{'[:ascii:]', '\\x00-\\x7f', false, false},
	MmPosixClass{'[:blank:]', '\\p{Zs}\\t', true, false},
	MmPosixClass{'[:cntrl:]', '\\p{Cc}', true, false},
	MmPosixClass{'[:digit:]', '\\p{Nd}', true, false},
	MmPosixClass{'[:graph:]', '\\p{Z}\\p{C}', true, true},
	MmPosixClass{'[:lower:]', '\\p{Ll}', true, false},
	MmPosixClass{'[:print:]', '\\p{C}', true, false},
	MmPosixClass{'[:punct:]', '\\p{P}', true, false},
	MmPosixClass{'[:space:]', '\\p{Z}\\t\\r\\n\\v\\f', true, false},
	MmPosixClass{'[:upper:]', '\\p{Lu}', true, false},
	MmPosixClass{'[:word:]', '\\p{L}\\p{Nl}\\p{Nd}\\p{Pc}', true, false},
	MmPosixClass{'[:xdigit:]', 'A-Fa-f0-9', false, false},
]

// mm_parse_class ports parseClass: the regular expression of the class that starts at `at`, whether
// it needs the flag `u`, how many characters it takes (0: it is not a class) and whether it is magic.
fn mm_parse_class(glob []rune, at int) (string, bool, int, bool) {
	mut ranges := []string{}
	mut negs := []string{}
	mut i := at + 1
	mut saw_start := false
	mut uflag := false
	mut escaping := false
	mut negate := false
	mut end := at
	mut range_start := rune(0)
	mut in_range := false
	scan: for i < glob.len {
		c := glob[i]
		if c in [`!`, `^`] && i == at + 1 {
			negate = true
			i++
			continue
		}
		if c == `]` && saw_start && !escaping {
			end = i + 1
			break
		}
		saw_start = true
		if c == `\\` && !escaping {
			escaping = true
			i++
			continue
		}
		if c == `[` && !escaping {
			for class in mm_posix_classes {
				if starts_at(glob, class.name, i) {
					if in_range {
						return '$.', false, glob.len - at, true
					}
					i += class.name.len
					if class.negated {
						negs << class.properties
					} else {
						ranges << class.properties
					}
					uflag = uflag || class.uflag
					continue scan
				}
			}
		}
		escaping = false
		if in_range {
			if c > range_start {
				ranges << class_escape(range_start) + '-' + class_escape(c)
			} else if c == range_start {
				ranges << class_escape(c)
			}
			in_range = false
			i++
			continue
		}
		if starts_at(glob, '-]', i + 1) {
			ranges << class_escape(c) + '\\-'
			i += 2
			continue
		}
		if i + 1 < glob.len && glob[i + 1] == `-` {
			range_start = c
			in_range = true
			i += 2
			continue
		}
		ranges << class_escape(c)
		i++
	}
	if end < i {
		return '', false, 0, false
	}
	if ranges.len == 0 && negs.len == 0 {
		return '$.', false, glob.len - at, true
	}
	if negs.len == 0 && ranges.len == 1 && !negate {
		// Only one character is that character.
		only := ranges[0].runes()
		if only.len == 1 || (only.len == 2 && only[0] == `\\`) {
			return mm_escape(only[only.len - 1]), false, end - at, false
		}
	}
	has := '[' + (if negate { '^' } else { '' }) + ranges.join('') + ']'
	has_not := '[' + (if negate { '' } else { '^' }) + negs.join('') + ']'
	re := if ranges.len > 0 && negs.len > 0 {
		'(${has}|${has_not})'
	} else if ranges.len > 0 {
		has
	} else {
		has_not
	}
	return re, uflag, end - at, true
}
