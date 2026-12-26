module jsregexp

// Syntax of JavaScript regular expressions as V8 (the engine ESLint runs on, Node 26) accepts
// it: ECMAScript 2025 with Annex B, the `u` and `v` modes, named groups (duplicates only in
// different alternatives), lookbehind and modifiers. Unicode property names and group name
// characters come from regexp_unicode.v (generated from V8). There is no matcher: the rules only
// need to know whether `new RegExp(pattern, flags)` throws, the `source` and `flags` of the
// RegExp, and the top-level structure @eslint-community/regexpp 4.12.2 gives a valid pattern
// (alternatives, and per alternative whether each element is a Character and its value).
// Patterns are UTF-16 units, like JavaScript strings. The errors have V8's own texts, and are the
// one V8 finds first (regexp-parser.cc): a rule that makes a RegExp of an option throws them.

// RegexpMode is how a pattern is parsed: Annex B (no `u` nor `v` flag), `u` or `v`.
pub enum RegexpMode {
	annex_b
	unicode
	unicode_sets
}

// RegexpElementKind is what regexpp makes of an element of an alternative, as the rules tell
// them apart.
pub enum RegexpElementKind {
	character       // a Character
	assertion_start // `^`
	assertion_end   // `$`
	other           // quantifier, group, class, set, backreference or another assertion
}

pub struct RegexpElement {
pub:
	kind  RegexpElementKind
	value u32 // code point of a Character (a UTF-16 unit outside the `u` and `v` modes)
}

// RegexpPattern is a parsed pattern: whether V8 accepts it and, if so, its top-level
// alternatives; if not, V8's reason (`Unterminated group`).
pub struct RegexpPattern {
pub:
	valid        bool
	alternatives [][]RegexpElement
	reason       string
}

// RegexpValue is a RegExp object: its `source` (escaped like V8's EscapeRegExpSource) and its
// `flags` (in V8's order).
pub struct RegexpValue {
pub:
	pattern []u16 // the pattern it was created with
	source  []u16
	flags   string
}

// regexp_flag_order is the order of RegExp.prototype.flags in V8: hasIndices, global,
// ignoreCase, multiline, dotAll, unicode, unicodeSets, sticky.
const regexp_flag_order = 'dgimsuvy'

// regexp_new ports `new RegExp(pattern, flags)` with string arguments: none when V8 throws.
pub fn regexp_new(pattern []u16, flags string) ?RegexpValue {
	if !regexp_flags_valid(flags) {
		return none
	}
	if !regexp_parse(pattern, regexp_mode(flags)).valid {
		return none
	}
	mut canonical := []u8{}
	for f in regexp_flag_order {
		if flags.contains_u8(f) {
			canonical << f
		}
	}
	return RegexpValue{
		pattern: pattern
		source:  regexp_escape_source(pattern)
		flags:   canonical.bytestr()
	}
}

// regexp_error is the message of the SyntaxError V8 throws for `new RegExp(pattern, flags)`, '' when
// it takes them.
pub fn regexp_error(pattern string, flags string) string {
	if !regexp_flags_valid(flags) {
		return "Invalid flags supplied to RegExp constructor '${flags}'"
	}
	parsed := regexp_parse(units_of_string(pattern), regexp_mode(flags))
	if parsed.valid {
		return ''
	}
	mut canonical := []u8{}
	for f in regexp_flag_order {
		if flags.contains_u8(f) {
			canonical << f
		}
	}
	return 'Invalid regular expression: /${pattern}/${canonical.bytestr()}: ${parsed.reason}'
}

// regexp_flags_valid: only `dgimsuvy`, without repeats, and not both `u` and `v`.
fn regexp_flags_valid(flags string) bool {
	for i, f in flags {
		if !regexp_flag_order.contains_u8(f) || flags.index_u8(f) != i {
			return false
		}
	}
	return !(flags.contains_u8(`u`) && flags.contains_u8(`v`))
}

pub fn regexp_mode(flags string) RegexpMode {
	return if flags.contains_u8(`v`) {
		.unicode_sets
	} else if flags.contains_u8(`u`) {
		.unicode
	} else {
		.annex_b
	}
}

// regexp_escape_source ports V8's EscapeRegExpSource: `/` outside a class is escaped, line
// terminators become escapes (a `\` before one is dropped) and the empty pattern is `(?:)`.
pub fn regexp_escape_source(pattern []u16) []u16 {
	if pattern.len == 0 {
		return [u16(`(`), `?`, `:`, `)`]
	}
	mut out := []u16{cap: pattern.len}
	mut in_class := false
	mut i := 0
	for i < pattern.len {
		c := pattern[i]
		if c == `\\` {
			if i + 1 < pattern.len && regexp_is_line_terminator(pattern[i + 1]) {
				i++
				continue
			}
			out << c
			i++
			if i < pattern.len {
				out << pattern[i]
				i++
			}
			continue
		}
		match c {
			`/` {
				if !in_class {
					out << u16(`\\`)
				}
			}
			`[` {
				in_class = true
			}
			`]` {
				in_class = false
			}
			`\n` {
				out << [u16(`\\`), `n`]
				i++
				continue
			}
			`\r` {
				out << [u16(`\\`), `r`]
				i++
				continue
			}
			0x2028, 0x2029 {
				out << [u16(`\\`), `u`, `2`, `0`, `2`, if c == 0x2028 { u16(`8`) } else { u16(`9`) }]
				i++
				continue
			}
			else {}
		}
		out << c
		i++
	}
	return out
}

fn regexp_is_line_terminator(c u16) bool {
	return c == `\n` || c == `\r` || c == 0x2028 || c == 0x2029
}

// RegexpGroup is a named capture group, with the alternative it is in at each enclosing
// disjunction (to allow the same name in different alternatives).
struct RegexpGroup {
	name string
	path []u64 // disjunction id << 32 | alternative index, from the outermost
}

// RegexpParser walks a pattern: `chars` are its code points in the `u` and `v` modes (a pair of
// surrogates is one) and its UTF-16 units in Annex B.
struct RegexpParser {
	chars []u32
	mode  RegexpMode
mut:
	pos         int
	captures    int      // capturing groups of the whole pattern (V8 counts them first)
	names       []string // group names of the whole pattern
	named       bool     // it has a `(?<`, whose name may not be one
	referenced  []string // the names of its `\k<…>`
	groups      []RegexpGroup
	path        []u64 // current disjunction/alternative path
	disjunction int   // ids of the disjunctions
	depth       int
}

// V8's limit, half of RegExpMacroAssembler::kMaxRegisterCount: with more, "Too many captures".
const regexp_max_captures = 32767

// regexp_parse parses a pattern in a mode, like V8 (validity) and regexpp (structure).
pub fn regexp_parse(pattern []u16, mode RegexpMode) RegexpPattern {
	mut p := RegexpParser{
		chars: regexp_chars(pattern, mode)
		mode:  mode
	}
	p.prescan()
	alternatives := p.parse_pattern() or {
		return RegexpPattern{
			reason: err.msg()
		}
	}
	if p.captures > regexp_max_captures {
		return RegexpPattern{
			reason: 'Too many captures'
		}
	}
	return RegexpPattern{
		valid:        true
		alternatives: alternatives
	}
}

fn regexp_chars(pattern []u16, mode RegexpMode) []u32 {
	mut chars := []u32{cap: pattern.len}
	mut i := 0
	for i < pattern.len {
		c := u32(pattern[i])
		if mode != .annex_b && c >= 0xd800 && c <= 0xdbff && i + 1 < pattern.len
			&& pattern[i + 1] >= 0xdc00 && pattern[i + 1] <= 0xdfff {
			chars << 0x10000 + ((c - 0xd800) << 10) + (u32(pattern[i + 1]) - 0xdc00)
			i += 2
			continue
		}
		chars << c
		i++
	}
	return chars
}

fn (p &RegexpParser) unicode_mode() bool {
	return p.mode != .annex_b
}

fn (p &RegexpParser) at(offset int) u32 {
	i := p.pos + offset
	return if i < p.chars.len { p.chars[i] } else { u32(0xffffffff) }
}

fn (p &RegexpParser) at_end() bool {
	return p.pos >= p.chars.len
}

fn (mut p RegexpParser) eat(c u32) bool {
	if p.at(0) == c {
		p.pos++
		return true
	}
	return false
}

// prescan counts the capturing groups and collects the group names of the whole pattern, as V8
// does before parsing: they decide what `\1` and `\k` mean.
fn (mut p RegexpParser) prescan() {
	mut i := 0
	mut class_depth := 0
	for i < p.chars.len {
		c := p.chars[i]
		if c == `\\` {
			i += 2
			continue
		}
		if class_depth > 0 {
			if c == `]` {
				class_depth--
			} else if c == `[` && p.mode == .unicode_sets {
				class_depth++
			}
			i++
			continue
		}
		if c == `[` {
			class_depth = 1
		} else if c == `(` {
			if i + 1 < p.chars.len && p.chars[i + 1] == `?` {
				if i + 3 < p.chars.len && p.chars[i + 2] == `<` && p.chars[i + 3] != `=`
					&& p.chars[i + 3] != `!` {
					p.captures++
					p.named = true
					mut scanner := RegexpParser{
						chars: p.chars
						mode:  p.mode
						pos:   i + 3
					}
					if name := scanner.group_name() {
						p.names << name
					}
				}
			} else {
				p.captures++
			}
		}
		i++
	}
}

fn (mut p RegexpParser) parse_pattern() ![][]RegexpElement {
	alternatives := p.parse_disjunction(true)!
	if !p.at_end() {
		return error("Unmatched ')'")
	}
	// PatchNamedBackReferences: once the whole pattern is read.
	for name in p.referenced {
		if name !in p.names {
			return error('Invalid named capture referenced')
		}
	}
	return alternatives
}

// parse_disjunction parses alternatives up to the end or a `)`; only the top level keeps them.
fn (mut p RegexpParser) parse_disjunction(top bool) ![][]RegexpElement {
	p.depth++
	if p.depth > 1000 {
		return error('Regular expression too large')
	}
	p.disjunction++
	id := u64(p.disjunction)
	mut alternatives := [][]RegexpElement{}
	mut index := u64(0)
	for {
		p.path << (id << 32) | index
		elements := p.parse_alternative()!
		p.path.delete_last()
		if top {
			alternatives << elements
		}
		if !p.eat(`|`) {
			break
		}
		index++
	}
	p.depth--
	return alternatives
}

fn (mut p RegexpParser) parse_alternative() ![]RegexpElement {
	mut elements := []RegexpElement{}
	for !p.at_end() && p.at(0) != `|` && p.at(0) != `)` {
		elements << p.parse_term()!
	}
	return elements
}

// close_group reads the `)` of a group.
fn (mut p RegexpParser) close_group() ! {
	if !p.eat(`)`) {
		return error('Unterminated group')
	}
}

fn (mut p RegexpParser) parse_term() !RegexpElement {
	c := p.at(0)
	if c == `^` || c == `$` {
		p.pos++
		return RegexpElement{
			kind: if c == `^` { .assertion_start } else { .assertion_end }
		}
	}
	if c == `\\` && (p.at(1) == `b` || p.at(1) == `B`) {
		p.pos += 2
		return RegexpElement{
			kind: .other
		}
	}
	if c == `(` && p.at(1) == `?` {
		k := p.at(2)
		lookbehind := k == `<` && (p.at(3) == `=` || p.at(3) == `!`)
		if k == `=` || k == `!` || lookbehind {
			p.pos += if lookbehind { 4 } else { 3 }
			p.parse_disjunction(false)!
			p.close_group()!
			if p.parse_quantifier()! && (lookbehind || p.unicode_mode()) {
				return error('Invalid quantifier')
			}
			return RegexpElement{
				kind: .other
			}
		}
	}
	element := p.parse_atom()!
	if p.parse_quantifier()! {
		return RegexpElement{
			kind: .other
		}
	}
	return element
}

// braced_quantifier_end gives the position after a `{n}`, `{n,}` or `{n,m}` starting at `start`,
// or 0 if there is none there.
fn (p &RegexpParser) braced_quantifier_end(start int) int {
	mut i := start + 1
	digits := i
	for i < p.chars.len && p.chars[i] >= `0` && p.chars[i] <= `9` {
		i++
	}
	if i == digits {
		return 0
	}
	if i < p.chars.len && p.chars[i] == `,` {
		i++
		for i < p.chars.len && p.chars[i] >= `0` && p.chars[i] <= `9` {
			i++
		}
	}
	if i < p.chars.len && p.chars[i] == `}` {
		return i + 1
	}
	return 0
}

// regexp_infinity is the number a longer one of a quantifier becomes.
const regexp_infinity = u64(0x7fffffff)

// parse_quantifier reads an optional quantifier (and its lazy `?`).
fn (mut p RegexpParser) parse_quantifier() !bool {
	c := p.at(0)
	if c == `*` || c == `+` || c == `?` {
		p.pos++
	} else if c == `{` {
		end := p.braced_quantifier_end(p.pos)
		if end == 0 {
			if p.unicode_mode() {
				return error('Incomplete quantifier')
			}
			return false
		}
		body := p.chars[p.pos + 1..end - 1].clone()
		comma := body.index(u32(`,`))
		if comma >= 0 && comma + 1 < body.len
			&& regexp_quantifier_number(body[..comma]) > regexp_quantifier_number(body[comma + 1..]) {
			return error('numbers out of order in {} quantifier')
		}
		p.pos = end
	} else {
		return false
	}
	p.eat(`?`)
	return true
}

// regexp_quantifier_number is a number of a quantifier, at most V8's infinity.
fn regexp_quantifier_number(digits []u32) u64 {
	mut value := u64(0)
	for digit in digits {
		value = value * 10 + u64(digit - `0`)
		if value > regexp_infinity {
			return regexp_infinity
		}
	}
	return value
}

fn regexp_character(value u32) RegexpElement {
	return RegexpElement{
		kind:  .character
		value: value
	}
}

fn (mut p RegexpParser) parse_atom() !RegexpElement {
	c := p.at(0)
	match c {
		`.` {
			p.pos++
			return RegexpElement{
				kind: .other
			}
		}
		`(` {
			p.parse_group()!
			return RegexpElement{
				kind: .other
			}
		}
		`[` {
			if p.mode == .unicode_sets {
				p.parse_class_v()!
			} else {
				p.parse_class()!
			}
			return RegexpElement{
				kind: .other
			}
		}
		`\\` {
			p.pos++
			return p.parse_atom_escape()!
		}
		`*`, `+`, `?` {
			return error('Nothing to repeat')
		}
		`{` {
			if p.braced_quantifier_end(p.pos) > 0 {
				return error('Nothing to repeat')
			}
			if p.unicode_mode() {
				return error('Lone quantifier brackets')
			}
			p.pos++
			return regexp_character(c)
		}
		`}`, `]` {
			if p.unicode_mode() {
				return error('Lone quantifier brackets')
			}
			p.pos++
			return regexp_character(c)
		}
		else {
			p.pos++
			return regexp_character(c)
		}
	}
}

fn (mut p RegexpParser) parse_group() ! {
	p.pos++
	if !p.eat(`?`) {
		p.parse_disjunction(false)!
		p.close_group()!
		return
	}
	mut name := ''
	match p.at(0) {
		`:` {
			p.pos++
		}
		`<` {
			p.pos++
			name = p.group_name()!
		}
		else {
			p.parse_modifiers()!
		}
	}
	p.parse_disjunction(false)!
	p.close_group()!
	if name == '' {
		return
	}
	for g in p.groups {
		if g.name == name && !regexp_exclusive(g.path, p.path) {
			return error('Duplicate capture group name')
		}
	}
	p.groups << RegexpGroup{
		name: name
		path: p.path.clone()
	}
}

// regexp_exclusive: two groups are in different alternatives of some disjunction that contains
// both, so they cannot both participate in a match.
fn regexp_exclusive(a []u64, b []u64) bool {
	for x in a {
		for y in b {
			if x >> 32 == y >> 32 && x != y {
				return true
			}
		}
	}
	return false
}

// parse_modifiers reads the flags of `(?ims-ims:`: only i, m and s, none repeated, not both
// empty.
fn (mut p RegexpParser) parse_modifiers() ! {
	mut seen := []u32{}
	mut dashed := false
	for {
		c := p.at(0)
		if c == `-` {
			if dashed {
				return error('Multiple dashes in flag group')
			}
			dashed = true
		} else if c in [u32(`i`), `m`, `s`] {
			if c in seen {
				return error('Repeated flag in flag group')
			}
			seen << c
		} else if c == `:` && (dashed || seen.len > 0) {
			p.pos++
			break
		} else {
			return error('Invalid group')
		}
		p.pos++
	}
	if dashed && seen.len == 0 {
		return error('Invalid flag group')
	}
}

// group_name reads `name>` after `<`: a RegExpIdentifierName, escapes and surrogate pairs
// included.
fn (mut p RegexpParser) group_name() !string {
	mut runes := []rune{}
	for {
		if p.at_end() {
			return error('Invalid capture group name')
		}
		if p.eat(`>`) {
			break
		}
		mut c := p.at(0)
		if c == `\\` {
			p.pos++
			if !p.eat(`u`) {
				return error('Invalid capture group name')
			}
			c = p.unicode_escape_value(true) or { return error('Invalid Unicode escape') }
		} else {
			p.pos++
			if c >= 0xd800 && c <= 0xdbff && p.at(0) >= 0xdc00 && p.at(0) <= 0xdfff {
				c = 0x10000 + ((c - 0xd800) << 10) + (p.at(0) - 0xdc00)
				p.pos++
			}
		}
		table := if runes.len == 0 { regexp_group_name_start } else { regexp_group_name_part }
		if !regexp_in_ranges(table, c) {
			return error('Invalid capture group name')
		}
		runes << rune(c)
	}
	if runes.len == 0 {
		return error('Invalid capture group name')
	}
	return runes.string()
}

// regexp_in_ranges searches inclusive [first, last] pairs.
fn regexp_in_ranges(ranges []u32, c u32) bool {
	mut lo := 0
	mut hi := ranges.len / 2
	for lo < hi {
		mid := (lo + hi) / 2
		if c < ranges[2 * mid] {
			hi = mid
		} else if c > ranges[2 * mid + 1] {
			lo = mid + 1
		} else {
			return true
		}
	}
	return false
}

// unicode_escape_value reads what follows `\u`: `{hex}` (when `braces`) or four hex digits,
// joining an escaped surrogate pair (`😀`) when `braces` (the `u` and `v` modes and
// group names). none when it is not a valid escape.
fn (mut p RegexpParser) unicode_escape_value(braces bool) ?u32 {
	if braces && p.at(0) == `{` {
		mut i := p.pos + 1
		mut value := u64(0)
		for i < p.chars.len && regexp_hex_value(p.chars[i]) >= 0 {
			value = value * 16 + u64(regexp_hex_value(p.chars[i]))
			if value > 0x10ffff {
				return none
			}
			i++
		}
		if i == p.pos + 1 || i >= p.chars.len || p.chars[i] != `}` {
			return none
		}
		p.pos = i + 1
		return u32(value)
	}
	lead := p.hex_digits(p.pos, 4)?
	p.pos += 4
	if braces && lead >= 0xd800 && lead <= 0xdbff && p.at(0) == `\\` && p.at(1) == `u` {
		if trail := p.hex_digits(p.pos + 2, 4) {
			if trail >= 0xdc00 && trail <= 0xdfff {
				p.pos += 6
				return 0x10000 + ((lead - 0xd800) << 10) + (trail - 0xdc00)
			}
		}
	}
	return lead
}

fn (p &RegexpParser) hex_digits(start int, count int) ?u32 {
	if start + count > p.chars.len {
		return none
	}
	mut value := u32(0)
	for i in start .. start + count {
		digit := regexp_hex_value(p.chars[i])
		if digit < 0 {
			return none
		}
		value = value * 16 + u32(digit)
	}
	return value
}

pub fn regexp_hex_value(c u32) int {
	return if c >= `0` && c <= `9` {
		int(c - `0`)
	} else if c >= `a` && c <= `f` {
		int(c - `a` + 10)
	} else if c >= `A` && c <= `F` {
		int(c - `A` + 10)
	} else {
		-1
	}
}

fn regexp_is_syntax_character(c u32) bool {
	return c in [u32(`^`), `$`, `\\`, `.`, `*`, `+`, `?`, `(`, `)`, `[`, `]`, `{`, `}`, `|`]
}

fn regexp_is_ascii_letter(c u32) bool {
	return (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`)
}

// parse_atom_escape reads what follows a `\` outside a class.
fn (mut p RegexpParser) parse_atom_escape() !RegexpElement {
	if p.at_end() {
		return error('\\ at end of pattern')
	}
	c := p.at(0)
	if c in [u32(`d`), `D`, `s`, `S`, `w`, `W`] {
		p.pos++
		return RegexpElement{
			kind: .other
		}
	}
	if c == `p` || c == `P` {
		if p.unicode_mode() {
			p.pos++
			p.property_escape(c == `P`, false)!
			return RegexpElement{
				kind: .other
			}
		}
		p.pos++
		return regexp_character(c)
	}
	if c == `k` {
		if p.unicode_mode() || p.named {
			p.pos++
			if !p.eat(`<`) {
				return error('Invalid named reference')
			}
			p.referenced << p.group_name()!
			return RegexpElement{
				kind: .other
			}
		}
		p.pos++
		return regexp_character(c)
	}
	if c >= `1` && c <= `9` {
		start := p.pos
		mut n := u64(0)
		for p.at(0) >= `0` && p.at(0) <= `9` {
			n = n * 10 + u64(p.at(0) - `0`)
			if n > 1 << 31 {
				n = 1 << 31
			}
			p.pos++
		}
		if n <= u64(p.captures) {
			return RegexpElement{
				kind: .other
			}
		}
		if p.unicode_mode() {
			return error('Invalid escape')
		}
		p.pos = start
		if c >= `8` {
			p.pos++
			return regexp_character(c)
		}
		return regexp_character(p.legacy_octal())
	}
	return regexp_character(p.character_escape(false)!)
}

// legacy_octal reads an Annex B octal escape (`\377` at most) at an octal digit.
fn (mut p RegexpParser) legacy_octal() u32 {
	first := p.at(0) - `0`
	p.pos++
	mut value := first
	max_digits := if first <= 3 { 2 } else { 1 }
	for _ in 0 .. max_digits {
		d := p.at(0)
		if d < `0` || d > `7` {
			break
		}
		value = value * 8 + (d - `0`)
		p.pos++
	}
	return value
}

// character_escape reads a CharacterEscape (control, `\c`, `\0`, `\x`, `\u` or an identity
// escape) and gives its value; `in_class` selects the class variants of Annex B.
fn (mut p RegexpParser) character_escape(in_class bool) !u32 {
	c := p.at(0)
	match c {
		`f` {
			p.pos++
			return 12
		}
		`n` {
			p.pos++
			return 10
		}
		`r` {
			p.pos++
			return 13
		}
		`t` {
			p.pos++
			return 9
		}
		`v` {
			p.pos++
			return 11
		}
		`c` {
			next := p.at(1)
			if regexp_is_ascii_letter(next) {
				p.pos += 2
				return next % 32
			}
			if p.unicode_mode() {
				return error('Invalid Unicode escape')
			}
			if in_class && ((next >= `0` && next <= `9`) || next == `_`) {
				p.pos += 2
				return next % 32
			}
			// Annex B: the `\` is a character and the `c` is read next.
			return u32(`\\`)
		}
		`0` {
			next := p.at(1)
			if next >= `0` && next <= `9` {
				if p.unicode_mode() {
					return error('Invalid decimal escape')
				}
				return p.legacy_octal()
			}
			p.pos++
			return 0
		}
		`x` {
			if value := p.hex_digits(p.pos + 1, 2) {
				p.pos += 3
				return value
			}
			if p.unicode_mode() {
				return error('Invalid escape')
			}
			p.pos++
			return c
		}
		`u` {
			p.pos++
			if value := p.unicode_escape_value(p.unicode_mode()) {
				return value
			}
			if p.unicode_mode() {
				return error('Invalid Unicode escape')
			}
			return c
		}
		else {
			if p.unicode_mode() {
				if regexp_is_syntax_character(c) || c == `/` || (in_class && c == `-`) {
					p.pos++
					return c
				}
				return error('Invalid escape')
			}
			if c == `k` && p.named {
				return error('Invalid escape')
			}
			if in_class && c >= `1` && c <= `7` {
				return p.legacy_octal()
			}
			p.pos++
			return c
		}
	}
}

// property_escape reads `{name}` or `{name=value}` after `\p`/`\P`; it tells whether the
// property is one of strings (only with `v`, not negated).
fn (mut p RegexpParser) property_escape(negated bool, in_class bool) !bool {
	return p.property_name(negated) or {
		return error(if in_class {
			'Invalid property name in character class'
		} else {
			'Invalid property name'
		})
	}
}

// property_name is property_escape, none for what is no property.
fn (mut p RegexpParser) property_name(negated bool) ?bool {
	if !p.eat(`{`) {
		return none
	}
	mut name := []u8{}
	mut value := []u8{}
	mut has_value := false
	for !p.at_end() && p.at(0) != `}` {
		c := p.at(0)
		if c == `=` && !has_value {
			has_value = true
		} else if regexp_is_ascii_letter(c) || (c >= `0` && c <= `9`) || c == `_` {
			if has_value {
				value << u8(c)
			} else {
				name << u8(c)
			}
		} else {
			return none
		}
		p.pos++
	}
	if !p.eat(`}`) {
		return none
	}
	n := name.bytestr()
	if has_value {
		v := value.bytestr()
		ok := match n {
			'General_Category', 'gc' { v in regexp_gc_values }
			'Script', 'sc' { v in regexp_script_values }
			'Script_Extensions', 'scx' { v in regexp_script_extensions_values }
			else { false }
		}
		if !ok {
			return none
		}
		return false
	}
	if n in regexp_gc_values || n in regexp_binary_properties {
		return false
	}
	if p.mode == .unicode_sets && !negated && n in regexp_string_properties {
		return true
	}
	return none
}

// RegexpClassAtom is an atom of a class without `v`: a character or a set (`\d`, `\p{…}`).
struct RegexpClassAtom {
	set   bool
	value u32
}

// parse_class parses a class without the `v` flag.
fn (mut p RegexpParser) parse_class() ! {
	p.pos++
	p.eat(`^`)
	for {
		if p.at_end() {
			return error('Unterminated character class')
		}
		if p.eat(`]`) {
			return
		}
		from := p.class_atom()!
		if p.at(0) == `-` && p.pos + 1 < p.chars.len && p.at(1) != `]` {
			p.pos++
			to := p.class_atom()!
			if from.set || to.set {
				if p.unicode_mode() {
					return error('Invalid character class')
				}
				continue
			}
			if from.value > to.value {
				return error('Range out of order in character class')
			}
		}
	}
}

fn (mut p RegexpParser) class_atom() !RegexpClassAtom {
	c := p.at(0)
	if c != `\\` {
		p.pos++
		return RegexpClassAtom{
			value: c
		}
	}
	p.pos++
	if p.at_end() {
		return error('\\ at end of pattern')
	}
	e := p.at(0)
	if e in [u32(`d`), `D`, `s`, `S`, `w`, `W`] {
		p.pos++
		return RegexpClassAtom{
			set: true
		}
	}
	if e == `p` || e == `P` {
		p.pos++
		if p.unicode_mode() {
			p.property_escape(e == `P`, true)!
			return RegexpClassAtom{
				set: true
			}
		}
		return RegexpClassAtom{
			value: e
		}
	}
	if e == `b` {
		p.pos++
		return RegexpClassAtom{
			value: 8
		}
	}
	if e == `-` && p.unicode_mode() {
		p.pos++
		return RegexpClassAtom{
			value: e
		}
	}
	if p.unicode_mode() && e >= `1` && e <= `7` {
		return error('Invalid decimal escape')
	}
	return RegexpClassAtom{
		value: p.character_escape(true)!
	}
}

// RegexpSetOperand is a ClassSetOperand of the `v` mode: whether it may contain strings and
// whether it is a single character (which may start a range).
struct RegexpSetOperand {
	strings   bool
	character bool
	value     u32
}

// regexp_double_punctuators are the ClassSetReservedDoublePunctuator characters.
const regexp_double_punctuators = [u32(`&`), `!`, `#`, `$`, `%`, `*`, `+`, `,`, `.`, `:`, `;`,
	`<`, `=`, `>`, `?`, `@`, `^`, `\``, `~`]

// regexp_set_syntax are the ClassSetSyntaxCharacter characters.
const regexp_set_syntax = [u32(`(`), `)`, `[`, `]`, `{`, `}`, `/`, `-`, `\\`, `|`]

// regexp_set_reserved are the ClassSetReservedPunctuator characters, which may be escaped.
const regexp_set_reserved = [u32(`&`), `-`, `!`, `#`, `%`, `,`, `:`, `;`, `<`, `=`, `>`, `@`, `\``,
	`~`]

// parse_class_v parses a class with the `v` flag (ClassSetExpression) and tells whether it may
// contain strings.
fn (mut p RegexpParser) parse_class_v() !bool {
	p.depth++
	if p.depth > 1000 {
		return error('Regular expression too large')
	}
	p.pos++
	negated := p.eat(`^`)
	strings := p.class_set_expression()!
	if p.at_end() {
		return error('Unterminated character class')
	}
	if negated && strings {
		return error('Negated character class may contain strings')
	}
	p.pos++
	p.depth--
	return !negated && strings
}

fn (mut p RegexpParser) is_operator(op u32) bool {
	return p.at(0) == op && p.at(1) == op
}

// class_set_expression reads up to the `]` of the class, or up to the end without one.
fn (mut p RegexpParser) class_set_expression() !bool {
	if p.at(0) == `]` || p.at_end() {
		return false
	}
	first := p.class_set_operand()!
	mut strings := first.strings
	if p.is_operator(`&`) || p.is_operator(`-`) {
		op := p.at(0)
		for !p.at_end() && p.at(0) != `]` {
			if !p.is_operator(op) {
				return error('Invalid set operation in character class')
			}
			p.pos += 2
			if op == `&` && p.at(0) == `&` {
				return error('Invalid character in character class')
			}
			operand := p.class_set_operand()!
			if op == `&` {
				strings = strings && operand.strings
			}
		}
		return strings
	}
	mut previous := first
	for !p.at_end() && p.at(0) != `]` {
		if p.at(0) == `-` {
			if p.at(1) == `-` {
				return error('Invalid set operation in character class')
			}
			if !previous.character {
				return error('Invalid character class')
			}
			p.pos++
			to := p.class_set_operand()!
			if !to.character {
				return error('Invalid character class')
			}
			if previous.value > to.value {
				return error('Range out of order in character class')
			}
			previous = RegexpSetOperand{}
			continue
		}
		operand := p.class_set_operand()!
		strings = strings || operand.strings
		previous = operand
	}
	return strings
}

fn (mut p RegexpParser) class_set_operand() !RegexpSetOperand {
	if p.at_end() {
		return error('Unterminated character class')
	}
	c := p.at(0)
	if c == `[` {
		return RegexpSetOperand{
			strings: p.parse_class_v()!
		}
	}
	if c == `\\` {
		p.pos++
		if p.at_end() {
			return error('\\ at end of pattern')
		}
		e := p.at(0)
		if e in [u32(`d`), `D`, `s`, `S`, `w`, `W`] {
			p.pos++
			return RegexpSetOperand{}
		}
		if e == `p` || e == `P` {
			p.pos++
			return RegexpSetOperand{
				strings: p.property_escape(e == `P`, true)!
			}
		}
		if e == `q` {
			p.pos++
			return RegexpSetOperand{
				strings: p.class_string_disjunction()!
			}
		}
		value := p.class_set_escape()!
		return RegexpSetOperand{
			character: true
			value:     value
		}
	}
	if c in regexp_set_syntax {
		return error('Invalid character in character class')
	}
	if c in regexp_double_punctuators && p.at(1) == c {
		return error('Invalid set operation in character class')
	}
	p.pos++
	return RegexpSetOperand{
		character: true
		value:     c
	}
}

// class_set_escape reads the escape of a ClassSetCharacter after `\`: `\b`, a reserved
// punctuator or a CharacterEscape of the `u` mode.
fn (mut p RegexpParser) class_set_escape() !u32 {
	e := p.at(0)
	if e == `b` {
		p.pos++
		return 8
	}
	if e in regexp_set_reserved {
		p.pos++
		return e
	}
	if e >= `1` && e <= `7` {
		return error('Invalid decimal escape')
	}
	return p.character_escape(false)!
}

// class_string_disjunction reads `{a|bc|}` after `\q`; it tells whether some string does not
// have exactly one character.
fn (mut p RegexpParser) class_string_disjunction() !bool {
	if !p.eat(`{`) {
		return error('Invalid escape')
	}
	mut strings := false
	mut length := 0
	for {
		if p.at_end() {
			return error('Unterminated character class')
		}
		c := p.at(0)
		if c == `}` {
			p.pos++
			break
		}
		if c == `|` {
			p.pos++
			strings = strings || length != 1
			length = 0
			continue
		}
		if c == `\\` {
			p.pos++
			if p.at_end() {
				return error('\\ at end of pattern')
			}
			p.class_set_escape()!
		} else {
			if c in regexp_set_syntax {
				return error('Invalid character in character class')
			}
			if c in regexp_double_punctuators && p.at(1) == c {
				return error('Invalid set operation in character class')
			}
			p.pos++
		}
		length++
	}
	return strings || length != 1
}
