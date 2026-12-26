module acorn

// acorn 8.19.2's regexp.js: RegExpValidationState and the checks of a regular expression literal,
// for ECMAScript 2025 (Annex B, named groups, lookbehind, `v`, modifiers). The pattern is read as
// UTF-16 units, like a JavaScript string.

// BranchId tells the alternatives of a disjunction apart (a group's name may repeat in another one).
@[heap]
struct BranchId {
	parent ?&BranchId
	depth  int
}

// separated_from: `alt` is in another alternative of a disjunction both are in. acorn marks the
// ancestors of one and looks for the first of the other's: neither may be the other's ancestor.
fn (b &BranchId) separated_from(alt &BranchId) bool {
	mut deep := unsafe { b }
	mut other := unsafe { alt }
	if deep.depth < other.depth {
		deep, other = other, deep
	}
	for deep.depth > other.depth {
		deep = deep.parent or { break }
	}
	return voidptr(deep) != voidptr(other)
}

struct GroupName {
	name     string
	branches []&BranchId
}

struct RegexpState {
	start  int
	source string
	units  []u16
mut:
	switch_u bool
	switch_v bool
	switch_n bool

	pos                            int
	last_int                       i64
	last_string                    string
	last_assertion_is_quantifiable bool
	capturing_parens               i64
	max_back_reference             i64
	group_names                    map[string][]&BranchId
	back_reference_names           []string
	branch                         ?&BranchId
}

fn append_units(mut out []u16, s string) {
	mut i := 0
	for i < s.len {
		code, n := code_point_at(s, i)
		if code > 0xffff {
			out << u16(0xd800 + ((code - 0x10000) >> 10))
			out << u16(0xdc00 + ((code - 0x10000) & 0x3ff))
		} else {
			out << u16(code)
		}
		i += n
	}
}

// validate_regexp is validateRegExpFlags and validateRegExpPattern of the literal whose pattern
// starts at `start`.
fn validate_regexp(start int, pattern string, flags string) ! {
	mut u := false
	mut v := false
	for i, flag in flags {
		if flag !in [`g`, `i`, `m`, `u`, `y`, `s`, `d`, `v`] {
			return SyntaxError{
				pos:     start
				message: 'Invalid regular expression flag'
			}
		}
		if flags[i + 1..].contains_u8(flag) {
			return SyntaxError{
				pos:     start
				message: 'Duplicate regular expression flag'
			}
		}
		u = u || flag == `u`
		v = v || flag == `v`
	}
	if u && v {
		return SyntaxError{
			pos:     start
			message: 'Invalid regular expression flag'
		}
	}
	mut units := []u16{cap: pattern.len}
	append_units(mut units, pattern)
	mut s := RegexpState{
		start:    start
		source:   pattern
		units:    units
		switch_u: u || v
		switch_v: v
		switch_n: u || v
	}
	s.pattern()!
	if !s.switch_n && s.group_names.len > 0 {
		s.switch_n = true
		s.pattern()!
	}
}

fn (s &RegexpState) fail(message string) IError {
	return SyntaxError{
		pos:     s.start
		message: 'Invalid regular expression: /${s.source}/: ${message}'
	}
}

fn (s &RegexpState) at(i int, force_u bool) int {
	if i >= s.units.len {
		return -1
	}
	c := int(s.units[i])
	if !(force_u || s.switch_u) || c <= 0xd7ff || c >= 0xe000 || i + 1 >= s.units.len {
		return c
	}
	next := int(s.units[i + 1])
	return if next >= 0xdc00 && next <= 0xdfff { (c << 10) + next - 0x35fdc00 } else { c }
}

fn (s &RegexpState) next_index(i int, force_u bool) int {
	if i >= s.units.len {
		return s.units.len
	}
	return if s.at(i, force_u) > 0xffff { i + 2 } else { i + 1 }
}

@[inline]
fn (s &RegexpState) current() int {
	return s.at(s.pos, false)
}

fn (mut s RegexpState) advance() {
	s.pos = s.next_index(s.pos, false)
}

fn (mut s RegexpState) eat(ch u8) bool {
	if s.pos < s.units.len && s.units[s.pos] == u16(ch) {
		s.pos++
		return true
	}
	return false
}

fn (mut s RegexpState) eat_chars(word string) bool {
	for i in 0 .. word.len {
		if s.pos + i >= s.units.len || s.units[s.pos + i] != u16(word[i]) {
			return false
		}
	}
	s.pos += word.len
	return true
}

fn (mut s RegexpState) pattern() ! {
	s.pos = 0
	s.last_int = 0
	s.last_string = ''
	s.last_assertion_is_quantifiable = false
	s.capturing_parens = 0
	s.max_back_reference = 0
	s.group_names = map[string][]&BranchId{}
	s.back_reference_names = []
	s.branch = none
	s.disjunction()!
	if s.pos != s.units.len {
		if s.eat(`)`) {
			return s.fail("Unmatched ')'")
		}
		if s.eat(`]`) || s.eat(`}`) {
			return s.fail('Lone quantifier brackets')
		}
	}
	if s.max_back_reference > s.capturing_parens {
		return s.fail('Invalid escape')
	}
	for name in s.back_reference_names {
		if name !in s.group_names {
			return s.fail('Invalid named capture referenced')
		}
	}
}

fn (mut s RegexpState) disjunction() ! {
	outer := s.branch
	depth := if o := outer { o.depth + 1 } else { 0 }
	s.branch = &BranchId{
		parent: outer
		depth:  depth
	}
	s.alternative()!
	for s.eat(`|`) {
		s.branch = &BranchId{
			parent: outer
			depth:  depth
		}
		s.alternative()!
	}
	s.branch = outer
	if s.eat_quantifier(true)! {
		return s.fail('Nothing to repeat')
	}
	if s.eat(`{`) {
		return s.fail('Lone quantifier brackets')
	}
}

fn (mut s RegexpState) alternative() ! {
	for s.pos < s.units.len && s.eat_term()! {
	}
}

fn (mut s RegexpState) eat_term() !bool {
	if s.eat_assertion()! {
		if s.last_assertion_is_quantifiable && s.eat_quantifier(false)! {
			if s.switch_u {
				return s.fail('Invalid quantifier')
			}
		}
		return true
	}
	eaten := if s.switch_u { s.eat_atom()! } else { s.eat_extended_atom()! }
	if eaten {
		s.eat_quantifier(false)!
		return true
	}
	return false
}

fn (mut s RegexpState) eat_assertion() !bool {
	start := s.pos
	s.last_assertion_is_quantifiable = false
	if s.eat(`^`) || s.eat(`$`) {
		return true
	}
	if s.eat(`\\`) {
		if s.eat(`B`) || s.eat(`b`) {
			return true
		}
		s.pos = start
	}
	if s.eat(`(`) && s.eat(`?`) {
		lookbehind := s.eat(`<`)
		if s.eat(`=`) || s.eat(`!`) {
			s.disjunction()!
			if !s.eat(`)`) {
				return s.fail('Unterminated group')
			}
			s.last_assertion_is_quantifiable = !lookbehind
			return true
		}
	}
	s.pos = start
	return false
}

fn (mut s RegexpState) eat_quantifier(no_error bool) !bool {
	if s.eat(`*`) || s.eat(`+`) || s.eat(`?`) || s.eat_braced_quantifier(no_error)! {
		s.eat(`?`)
		return true
	}
	return false
}

fn (mut s RegexpState) eat_braced_quantifier(no_error bool) !bool {
	start := s.pos
	if !s.eat(`{`) {
		return false
	}
	mut min := i64(0)
	mut max := i64(-1)
	if s.eat_decimal_digits() {
		min = s.last_int
		if s.eat(`,`) && s.eat_decimal_digits() {
			max = s.last_int
		}
		if s.eat(`}`) {
			if max != -1 && max < min && !no_error {
				return s.fail('numbers out of order in {} quantifier')
			}
			return true
		}
	}
	if s.switch_u && !no_error {
		return s.fail('Incomplete quantifier')
	}
	s.pos = start
	return false
}

fn (mut s RegexpState) eat_atom() !bool {
	return s.eat_pattern_characters() || s.eat(`.`) || s.eat_reverse_solidus_atom_escape()!
		|| s.eat_character_class()! || s.eat_uncapturing_group()! || s.eat_capturing_group()!
}

fn (mut s RegexpState) eat_reverse_solidus_atom_escape() !bool {
	start := s.pos
	if s.eat(`\\`) {
		if s.eat_atom_escape()! {
			return true
		}
		s.pos = start
	}
	return false
}

fn (mut s RegexpState) eat_uncapturing_group() !bool {
	start := s.pos
	if !s.eat(`(`) {
		return false
	}
	if s.eat(`?`) {
		add := s.eat_modifiers()
		has_hyphen := s.eat(`-`)
		if add != '' || has_hyphen {
			for i in 0 .. add.len {
				if add[i + 1..].contains_u8(add[i]) {
					return s.fail('Duplicate regular expression modifiers')
				}
			}
			if has_hyphen {
				remove := s.eat_modifiers()
				if add == '' && remove == '' && s.current() == int(`:`) {
					return s.fail('Invalid regular expression modifiers')
				}
				for i in 0 .. remove.len {
					if remove[i + 1..].contains_u8(remove[i]) || add.contains_u8(remove[i]) {
						return s.fail('Duplicate regular expression modifiers')
					}
				}
			}
		}
		if s.eat(`:`) {
			s.disjunction()!
			if s.eat(`)`) {
				return true
			}
			return s.fail('Unterminated group')
		}
	}
	s.pos = start
	return false
}

fn (mut s RegexpState) eat_capturing_group() !bool {
	if !s.eat(`(`) {
		return false
	}
	s.group_specifier()!
	s.disjunction()!
	if s.eat(`)`) {
		s.capturing_parens++
		return true
	}
	return s.fail('Unterminated group')
}

fn (mut s RegexpState) eat_modifiers() string {
	start := s.pos
	for s.eat(`i`) || s.eat(`m`) || s.eat(`s`) {
	}
	mut out := []u8{}
	for unit in s.units[start..s.pos] {
		out << u8(unit)
	}
	return out.bytestr()
}

fn (mut s RegexpState) eat_extended_atom() !bool {
	return s.eat(`.`) || s.eat_reverse_solidus_atom_escape()! || s.eat_character_class()!
		|| s.eat_uncapturing_group()! || s.eat_capturing_group()!
		|| s.eat_invalid_braced_quantifier()! || s.eat_extended_pattern_character()
}

fn (mut s RegexpState) eat_invalid_braced_quantifier() !bool {
	if s.eat_braced_quantifier(true)! {
		return s.fail('Nothing to repeat')
	}
	return false
}

fn is_syntax_character(ch int) bool {
	return ch == 0x24 || (ch >= 0x28 && ch <= 0x2b) || ch == 0x2e || ch == 0x3f
		|| (ch >= 0x5b && ch <= 0x5e) || (ch >= 0x7b && ch <= 0x7d)
}

fn (mut s RegexpState) eat_syntax_character() bool {
	ch := s.current()
	if is_syntax_character(ch) {
		s.last_int = ch
		s.advance()
		return true
	}
	return false
}

fn (mut s RegexpState) eat_pattern_characters() bool {
	start := s.pos
	for {
		ch := s.current()
		if ch == -1 || is_syntax_character(ch) {
			break
		}
		s.advance()
	}
	return s.pos != start
}

fn (mut s RegexpState) eat_extended_pattern_character() bool {
	ch := s.current()
	if ch != -1 && ch != 0x24 && !(ch >= 0x28 && ch <= 0x2b) && ch !in [0x2e, 0x3f, 0x5b, 0x5e,
		0x7c] {
		s.advance()
		return true
	}
	return false
}

fn (mut s RegexpState) group_specifier() ! {
	if !s.eat(`?`) {
		return
	}
	if !s.eat_group_name()! {
		return s.fail('Invalid group')
	}
	branch := s.branch or { return }
	mut known := s.group_names[s.last_string] or { []&BranchId{} }
	for alt in known {
		if !alt.separated_from(branch) {
			return s.fail('Duplicate capture group name')
		}
	}
	known << branch
	s.group_names[s.last_string] = known
}

fn (mut s RegexpState) eat_group_name() !bool {
	s.last_string = ''
	if s.eat(`<`) {
		if s.eat_identifier_name()! && s.eat(`>`) {
			return true
		}
		return s.fail('Invalid capture group name')
	}
	return false
}

fn (mut s RegexpState) eat_identifier_name() !bool {
	s.last_string = ''
	if !s.eat_identifier_character(true)! {
		return false
	}
	s.last_string += rune(int(s.last_int)).str()
	for s.eat_identifier_character(false)! {
		s.last_string += rune(int(s.last_int)).str()
	}
	return true
}

// eat_identifier_character is regexp_eatRegExpIdentifierStart (`first`) and
// regexp_eatRegExpIdentifierPart.
fn (mut s RegexpState) eat_identifier_character(first bool) !bool {
	start := s.pos
	mut ch := s.at(s.pos, true)
	s.pos = s.next_index(s.pos, true)
	if ch == 0x5c && s.eat_unicode_escape(true)! {
		ch = int(s.last_int)
	}
	if ch in [0x24, 0x5f] || (if first {
		is_identifier_start(ch)
	} else {
		is_identifier_char(ch) || ch in [0x200c, 0x200d]
	}) {
		s.last_int = ch
		return true
	}
	s.pos = start
	return false
}

fn (mut s RegexpState) eat_atom_escape() !bool {
	if s.eat_back_reference() || s.eat_character_class_escape()! != charset_none
		|| s.eat_character_escape()! || (s.switch_n && s.eat_k_group_name()!) {
		return true
	}
	if s.switch_u {
		if s.current() == int(`c`) {
			return s.fail('Invalid unicode escape')
		}
		return s.fail('Invalid escape')
	}
	return false
}

fn (mut s RegexpState) eat_back_reference() bool {
	start := s.pos
	if s.eat_decimal_escape() {
		n := s.last_int
		if s.switch_u {
			if n > s.max_back_reference {
				s.max_back_reference = n
			}
			return true
		}
		if n <= s.capturing_parens {
			return true
		}
		s.pos = start
	}
	return false
}

fn (mut s RegexpState) eat_k_group_name() !bool {
	if s.eat(`k`) {
		if s.eat_group_name()! {
			s.back_reference_names << s.last_string
			return true
		}
		return s.fail('Invalid named reference')
	}
	return false
}

fn (mut s RegexpState) eat_character_escape() !bool {
	return s.eat_control_escape() || s.eat_c_control_letter() || s.eat_zero()
		|| s.eat_hex_escape_sequence()! || s.eat_unicode_escape(false)!
		|| (!s.switch_u && s.eat_legacy_octal_escape_sequence()) || s.eat_identity_escape()
}

fn is_ascii_letter(ch int) bool {
	return (ch >= 0x41 && ch <= 0x5a) || (ch >= 0x61 && ch <= 0x7a)
}

fn is_decimal_digit(ch int) bool {
	return ch >= 0x30 && ch <= 0x39
}

fn is_octal_digit(ch int) bool {
	return ch >= 0x30 && ch <= 0x37
}

fn (mut s RegexpState) eat_c_control_letter() bool {
	start := s.pos
	if s.eat(`c`) {
		ch := s.current()
		if is_ascii_letter(ch) {
			s.last_int = ch % 0x20
			s.advance()
			return true
		}
		s.pos = start
	}
	return false
}

fn (mut s RegexpState) eat_zero() bool {
	if s.current() == 0x30 && !is_decimal_digit(s.at(s.next_index(s.pos, false), false)) {
		s.last_int = 0
		s.advance()
		return true
	}
	return false
}

fn (mut s RegexpState) eat_control_escape() bool {
	value := match s.current() {
		int(`t`) { 9 }
		int(`n`) { 10 }
		int(`v`) { 11 }
		int(`f`) { 12 }
		int(`r`) { 13 }
		else { return false }
	}
	s.last_int = value
	s.advance()
	return true
}

fn (mut s RegexpState) eat_unicode_escape(force_u bool) !bool {
	start := s.pos
	switch_u := force_u || s.switch_u
	if !s.eat(`u`) {
		return false
	}
	if s.eat_fixed_hex_digits(4) {
		lead := s.last_int
		if switch_u && lead >= 0xd800 && lead <= 0xdbff {
			lead_end := s.pos
			if s.eat(`\\`) && s.eat(`u`) && s.eat_fixed_hex_digits(4) {
				trail := s.last_int
				if trail >= 0xdc00 && trail <= 0xdfff {
					s.last_int = (lead - 0xd800) * 0x400 + (trail - 0xdc00) + 0x10000
					return true
				}
			}
			s.pos = lead_end
			s.last_int = lead
		}
		return true
	}
	if switch_u && s.eat(`{`) && s.eat_hex_digits() && s.eat(`}`) && s.last_int <= 0x10ffff {
		return true
	}
	if switch_u {
		return s.fail('Invalid unicode escape')
	}
	s.pos = start
	return false
}

fn (mut s RegexpState) eat_identity_escape() bool {
	if s.switch_u {
		if s.eat_syntax_character() {
			return true
		}
		if s.eat(`/`) {
			s.last_int = 0x2f
			return true
		}
		return false
	}
	ch := s.current()
	if ch != int(`c`) && (!s.switch_n || ch != int(`k`)) {
		s.last_int = ch
		s.advance()
		return true
	}
	return false
}

fn (mut s RegexpState) eat_decimal_escape() bool {
	s.last_int = 0
	mut ch := s.current()
	if ch < 0x31 || ch > 0x39 {
		return false
	}
	for is_decimal_digit(ch) {
		s.add_digit(10, ch - 0x30)
		s.advance()
		ch = s.current()
	}
	return true
}

// add_digit adds a digit to last_int, up to a number too big for any comparison.
fn (mut s RegexpState) add_digit(radix int, digit int) {
	if s.last_int < 1_000_000_000_000_000 {
		s.last_int = s.last_int * radix + digit
	}
}

// What a character set construct was: nothing, one without strings, one that may contain strings.
const charset_none = 0
const charset_ok = 1
const charset_string = 2

fn (mut s RegexpState) eat_character_class_escape() !int {
	ch := s.current()
	if ch in [int(`d`), int(`D`), int(`s`), int(`S`), int(`w`), int(`W`)] {
		s.last_int = -1
		s.advance()
		return charset_ok
	}
	negate := ch == int(`P`)
	if s.switch_u && (negate || ch == int(`p`)) {
		s.last_int = -1
		s.advance()
		if s.eat(`{`) {
			result := s.eat_unicode_property_value_expression()!
			if result != charset_none && s.eat(`}`) {
				if negate && result == charset_string {
					return s.fail('Invalid property name')
				}
				return result
			}
		}
		return s.fail('Invalid property name')
	}
	return charset_none
}

fn (mut s RegexpState) eat_unicode_property_value_expression() !int {
	start := s.pos
	if s.eat_property_characters(false) && s.eat(`=`) {
		name := s.last_string
		if s.eat_property_characters(true) {
			values := match name {
				'General_Category', 'gc' { regexp_general_categories }
				'Script', 'sc', 'Script_Extensions', 'scx' { regexp_scripts }
				else { return s.fail('Invalid property name') }
			}
			if s.last_string !in values {
				return s.fail('Invalid property value')
			}
			return charset_ok
		}
	}
	s.pos = start
	if s.eat_property_characters(true) {
		if s.last_string in regexp_binary_properties || s.last_string in regexp_general_categories {
			return charset_ok
		}
		if s.switch_v && s.last_string in regexp_string_properties {
			return charset_string
		}
		return s.fail('Invalid property name')
	}
	return charset_none
}

// eat_property_characters is regexp_eatUnicodePropertyName and, with digits, …PropertyValue.
fn (mut s RegexpState) eat_property_characters(digits bool) bool {
	mut out := []u8{}
	for {
		ch := s.current()
		if !(is_ascii_letter(ch) || ch == 0x5f || (digits && is_decimal_digit(ch))) {
			break
		}
		out << u8(ch)
		s.advance()
	}
	s.last_string = out.bytestr()
	return out.len > 0
}

fn (mut s RegexpState) eat_character_class() !bool {
	if !s.eat(`[`) {
		return false
	}
	negate := s.eat(`^`)
	result := s.class_contents()!
	if !s.eat(`]`) {
		return s.fail('Unterminated character class')
	}
	if negate && result == charset_string {
		return s.fail('Negated character class may contain strings')
	}
	return true
}

fn (mut s RegexpState) class_contents() !int {
	if s.current() == int(`]`) {
		return charset_ok
	}
	if s.switch_v {
		return s.class_set_expression()!
	}
	for s.eat_class_atom()! {
		left := s.last_int
		if s.eat(`-`) && s.eat_class_atom()! {
			right := s.last_int
			if s.switch_u && (left == -1 || right == -1) {
				return s.fail('Invalid character class')
			}
			if left != -1 && right != -1 && left > right {
				return s.fail('Range out of order in character class')
			}
		}
	}
	return charset_ok
}

fn (mut s RegexpState) eat_class_atom() !bool {
	start := s.pos
	if s.eat(`\\`) {
		if s.eat_class_escape()! {
			return true
		}
		if s.switch_u {
			ch := s.current()
			if ch == int(`c`) || is_octal_digit(ch) {
				return s.fail('Invalid class escape')
			}
			return s.fail('Invalid escape')
		}
		s.pos = start
	}
	ch := s.current()
	// acorn takes the end of the pattern for a character of a class here, without going on: the
	// class has no end either way.
	if ch != int(`]`) && ch != -1 {
		s.last_int = ch
		s.advance()
		return true
	}
	return false
}

fn (mut s RegexpState) eat_class_escape() !bool {
	start := s.pos
	if s.eat(`b`) {
		s.last_int = 8
		return true
	}
	if s.switch_u && s.eat(`-`) {
		s.last_int = 0x2d
		return true
	}
	if !s.switch_u && s.eat(`c`) {
		ch := s.current()
		if is_decimal_digit(ch) || ch == 0x5f {
			s.last_int = ch % 0x20
			s.advance()
			return true
		}
		s.pos = start
	}
	return s.eat_character_class_escape()! != charset_none || s.eat_character_escape()!
}

fn (mut s RegexpState) class_set_expression() !int {
	mut result := charset_ok
	if !s.eat_class_set_range()! {
		mut sub := s.eat_class_set_operand()!
		if sub == charset_none {
			return s.fail('Invalid character in character class')
		}
		if sub == charset_string {
			result = charset_string
		}
		start := s.pos
		for s.eat_chars('&&') {
			if s.current() != int(`&`) {
				sub = s.eat_class_set_operand()!
				if sub != charset_none {
					if sub != charset_string {
						result = charset_ok
					}
					continue
				}
			}
			return s.fail('Invalid character in character class')
		}
		if start != s.pos {
			return result
		}
		for s.eat_chars('--') {
			if s.eat_class_set_operand()! != charset_none {
				continue
			}
			return s.fail('Invalid character in character class')
		}
		if start != s.pos {
			return result
		}
	}
	for {
		if s.eat_class_set_range()! {
			continue
		}
		sub := s.eat_class_set_operand()!
		if sub == charset_none {
			return result
		}
		if sub == charset_string {
			result = charset_string
		}
	}
	return result
}

fn (mut s RegexpState) eat_class_set_range() !bool {
	start := s.pos
	if s.eat_class_set_character()! {
		left := s.last_int
		if s.eat(`-`) && s.eat_class_set_character()! {
			right := s.last_int
			if left != -1 && right != -1 && left > right {
				return s.fail('Range out of order in character class')
			}
			return true
		}
		s.pos = start
	}
	return false
}

fn (mut s RegexpState) eat_class_set_operand() !int {
	if s.eat_class_set_character()! {
		return charset_ok
	}
	result := s.eat_class_string_disjunction()!
	return if result != charset_none { result } else { s.eat_nested_class()! }
}

fn (mut s RegexpState) eat_nested_class() !int {
	start := s.pos
	if s.eat(`[`) {
		negate := s.eat(`^`)
		result := s.class_contents()!
		if s.eat(`]`) {
			if negate && result == charset_string {
				return s.fail('Negated character class may contain strings')
			}
			return result
		}
		s.pos = start
	}
	if s.eat(`\\`) {
		result := s.eat_character_class_escape()!
		if result != charset_none {
			return result
		}
		s.pos = start
	}
	return charset_none
}

fn (mut s RegexpState) eat_class_string_disjunction() !int {
	start := s.pos
	if s.eat_chars('\\q') {
		if !s.eat(`{`) {
			return s.fail('Invalid escape')
		}
		mut result := s.class_string()!
		for s.eat(`|`) {
			if s.class_string()! == charset_string {
				result = charset_string
			}
		}
		if s.eat(`}`) {
			return result
		}
		s.pos = start
	}
	return charset_none
}

fn (mut s RegexpState) class_string() !int {
	mut count := 0
	for s.eat_class_set_character()! {
		count++
	}
	return if count == 1 { charset_ok } else { charset_string }
}

fn (mut s RegexpState) eat_class_set_character() !bool {
	start := s.pos
	if s.eat(`\\`) {
		if s.eat_character_escape()! {
			return true
		}
		ch := s.current()
		if is_class_set_reserved_punctuator(ch) {
			s.last_int = ch
			s.advance()
			return true
		}
		if s.eat(`b`) {
			s.last_int = 8
			return true
		}
		s.pos = start
		return false
	}
	ch := s.current()
	if ch < 0 || (ch == s.at(s.next_index(s.pos, false), false) && is_class_set_double_punctuator(ch))
		|| is_class_set_syntax_character(ch) {
		return false
	}
	s.advance()
	s.last_int = ch
	return true
}

fn is_class_set_double_punctuator(ch int) bool {
	return ch == 0x21 || (ch >= 0x23 && ch <= 0x26) || (ch >= 0x2a && ch <= 0x2c) || ch == 0x2e
		|| (ch >= 0x3a && ch <= 0x40) || ch in [0x5e, 0x60, 0x7e]
}

fn is_class_set_syntax_character(ch int) bool {
	return ch in [0x28, 0x29, 0x2d, 0x2f] || (ch >= 0x5b && ch <= 0x5d) || (ch >= 0x7b && ch <= 0x7d)
}

fn is_class_set_reserved_punctuator(ch int) bool {
	return ch in [0x21, 0x23, 0x25, 0x26, 0x2c, 0x2d, 0x40, 0x60, 0x7e] || (ch >= 0x3a && ch <= 0x3e)
}

fn hex_value(ch int) int {
	return if is_decimal_digit(ch) {
		ch - 0x30
	} else if ch >= 0x41 && ch <= 0x46 {
		ch - 0x41 + 10
	} else if ch >= 0x61 && ch <= 0x66 {
		ch - 0x61 + 10
	} else {
		-1
	}
}

fn (mut s RegexpState) eat_hex_escape_sequence() !bool {
	start := s.pos
	if s.eat(`x`) {
		if s.eat_fixed_hex_digits(2) {
			return true
		}
		if s.switch_u {
			return s.fail('Invalid escape')
		}
		s.pos = start
	}
	return false
}

fn (mut s RegexpState) eat_decimal_digits() bool {
	start := s.pos
	s.last_int = 0
	for is_decimal_digit(s.current()) {
		s.add_digit(10, s.current() - 0x30)
		s.advance()
	}
	return s.pos != start
}

fn (mut s RegexpState) eat_hex_digits() bool {
	start := s.pos
	s.last_int = 0
	for hex_value(s.current()) >= 0 {
		s.add_digit(16, hex_value(s.current()))
		s.advance()
	}
	return s.pos != start
}

fn (mut s RegexpState) eat_legacy_octal_escape_sequence() bool {
	if !s.eat_octal_digit() {
		return false
	}
	n1 := s.last_int
	if s.eat_octal_digit() {
		n2 := s.last_int
		if n1 <= 3 && s.eat_octal_digit() {
			s.last_int = n1 * 64 + n2 * 8 + s.last_int
		} else {
			s.last_int = n1 * 8 + n2
		}
	} else {
		s.last_int = n1
	}
	return true
}

fn (mut s RegexpState) eat_octal_digit() bool {
	ch := s.current()
	if is_octal_digit(ch) {
		s.last_int = ch - 0x30
		s.advance()
		return true
	}
	s.last_int = 0
	return false
}

fn (mut s RegexpState) eat_fixed_hex_digits(length int) bool {
	start := s.pos
	s.last_int = 0
	for _ in 0 .. length {
		value := hex_value(s.current())
		if value < 0 {
			s.pos = start
			return false
		}
		s.last_int = 16 * s.last_int + value
		s.advance()
	}
	return true
}
