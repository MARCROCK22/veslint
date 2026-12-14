module refa

import math
import strings

// Printer is JS.toLiteral with the flags given: the characters of the AST are those of the flags'
// mode (the library can also choose flags and turn Unicode characters into UTF-16 ones).
@[heap]
struct Printer {
	flags Flags
	env   &CharEnv
	// The characters without the `i` flag.
	plain &CharEnv
}

// to_source is `JS.toLiteral(node, { flags }).source`.
pub fn to_source(node &Node, flags Flags, mut tables Tables) !string {
	p := new_printer(flags, mut tables)
	p.check(node)!
	mut out := strings.new_builder(64)
	p.write(mut out, node)
	return out.str()
}

// set_to_source is the same for an element that matches a set of characters.
pub fn set_to_source(set &CharSet, flags Flags, mut tables Tables) !string {
	return to_source(new_character_class(set), flags, mut tables)!
}

fn new_printer(flags Flags, mut tables Tables) &Printer {
	return &Printer{
		flags: flags
		env:   tables.env(flags)
		plain: tables.env(Flags{
			unicode: flags.is_unicode()
		})
	}
}

// check tells if the AST cannot be written with the flags.
fn (p &Printer) check(node &Node) ! {
	mut sets := []&CharSet{}
	collect_sets(node, mut sets)
	for set in sets {
		if set.maximum != p.env.max_character {
			return error('All characters were expected to have a maximum of ${p.env.max_character}.')
		}
	}
	if !p.flags.ignore_case {
		return
	}
	if ignore_case_flag(sets, p.env) == .forbidden {
		return error('Incompatible flags: The i flag is forbidden to create a literal but required by the flags options.')
	}
}

// IgnoreCaseFlag is GetIgnoreCaseFlagResult.
enum IgnoreCaseFlag {
	dont_care
	beneficial
	forbidden
}

// ignore_case_flag is getIgnoreCaseFlag: what the `i` flag does to the literal of the sets, `env` with
// that flag.
fn ignore_case_flag(sets []&CharSet, env &CharEnv) IgnoreCaseFlag {
	varying := env.case_varying()
	ascii := env.empty().union_ranges([CharRange{0x41, 0x5a}, CharRange{0x61, 0x7a}])
	non_ascii := varying.without(ascii)
	mut beneficial := false
	for set in sets {
		if set.is_disjoint_with(varying) || set.is_superset_of(varying) {
			continue
		}
		if !env.unicode && (((set.is_disjoint_with(env.word) || set.is_superset_of(env.word))
			&& set.is_disjoint_with(non_ascii)) || set.is_superset_of(non_ascii)) {
			continue
		}
		beneficial = true
		if !set.equals(env.with_case_varying_characters(set)) {
			return .forbidden
		}
	}
	return if beneficial { .beneficial } else { .dont_care }
}

// to_source_without_flags is `JS.toLiteral(node).source`: the library chooses the flags. The node has
// no assertions.
pub fn to_source_without_flags(node &Node, mut tables Tables) !string {
	mut sets := []&CharSet{}
	collect_sets(node, mut sets)
	unicode := sets.len > 0 && sets[0].maximum == max_unicode
	env := tables.env(Flags{ unicode: unicode, ignore_case: true })
	return to_source(node, Flags{
		unicode:     unicode
		ignore_case: sets.len > 0 && ignore_case_flag(sets, env) == .beneficial
	}, mut tables)!
}

fn collect_sets(node &Node, mut sets []&CharSet) {
	if node.kind == .character_class {
		sets << node.characters
	}
	for child in node.children() {
		collect_sets(child, mut sets)
	}
}

fn (p &Printer) write_alternatives(mut out strings.Builder, alternatives []&Node) {
	if alternatives.len == 0 {
		out.write_string('[]')
	}
	for i, alternative in alternatives {
		if i > 0 {
			out.write_string('|')
		}
		p.write(mut out, alternative)
	}
}

fn (p &Printer) write(mut out strings.Builder, node &Node) {
	match node.kind {
		.alternation {
			if escape := p.boundary_escape(node) {
				out.write_string(escape)
				return
			}
			out.write_string('(?:')
			p.write_alternatives(mut out, node.alternatives)
			out.write_string(')')
		}
		.assertion {
			p.write_assertion(mut out, node)
		}
		.character_class {
			out.write_string(p.characters(node.characters))
		}
		.concatenation {
			for e in node.elements {
				p.write(mut out, e)
			}
		}
		.expression {
			p.write_alternatives(mut out, node.alternatives)
		}
		.quantifier {
			if node.alternatives.len == 1 && node.alternatives[0].elements.len == 1
				&& node.alternatives[0].elements[0].kind in [.alternation, .character_class] {
				p.write(mut out, node.alternatives[0])
			} else {
				out.write_string('(?:')
				p.write_alternatives(mut out, node.alternatives)
				out.write_string(')')
			}
			min, infinite := i64(node.min), math.is_inf(node.max, 1)
			out.write_string(if min == 0 && infinite {
				'*'
			} else if min == 1 && infinite {
				'+'
			} else if min == 0 && node.max == 1 {
				'?'
			} else if infinite {
				'{${min},}'
			} else if node.min == node.max {
				'{${min}}'
			} else {
				'{${min},${i64(node.max)}}'
			})
			if node.lazy {
				out.write_string('?')
			}
		}
		.unknown {
			// The rules do not write the nodes they could not parse.
			out.write_string('[]Unknown:[]')
		}
	}
}

fn (p &Printer) write_assertion(mut out strings.Builder, node &Node) {
	if node.negate {
		if set := single_set(node) {
			is_edge := if p.flags.multiline {
				p.plain.non_line_term.equals(set)
			} else {
				set.is_all()
			}
			if is_edge {
				out.write_string(if node.ahead { '$' } else { '^' })
				return
			}
		}
	}
	out.write_string(if node.ahead { '(?' } else { '(?<' })
	out.write_string(if node.negate { '!' } else { '=' })
	p.write_alternatives(mut out, node.alternatives)
	out.write_string(')')
}

// single_set is the set of characters of an assertion of one character.
fn single_set(assertion &Node) ?&CharSet {
	if assertion.alternatives.len == 1 && assertion.alternatives[0].elements.len == 1 {
		e := assertion.alternatives[0].elements[0]
		if e.kind == .character_class {
			return e.characters
		}
	}
	return none
}

// boundary_escape is isBoundaryAssertion: `\b` or `\B` when the alternation is one of them.
fn (p &Printer) boundary_escape(node &Node) ?string {
	if node.alternatives.len != 2 || node.alternatives.any(it.elements.len != 2) {
		return none
	}
	mut sides := []&Node{}
	for alternative in node.alternatives {
		sides << alternative.elements
	}
	for side in sides {
		if side.kind != .assertion {
			return none
		}
		set := single_set(side)?
		if !set.equals(p.env.word.resize(set.maximum)) {
			return none
		}
	}
	if sides[0].ahead == sides[1].ahead || sides[2].ahead == sides[3].ahead {
		return none
	}
	same0 := sides[0].negate == sides[1].negate
	same1 := sides[2].negate == sides[3].negate
	if same0 && same1 && sides[0].negate != sides[2].negate {
		return '\\B'
	}
	if !same0 && !same1 && (sides[0].ahead == sides[2].ahead) != (sides[0].negate == sides[2].negate) {
		return '\\b'
	}
	return none
}

// characters is printCharacters.
fn (p &Printer) characters(set &CharSet) string {
	if set.is_all() {
		return if p.flags.dot_all { '.' } else { '[^]' }
	}
	if set.is_empty() {
		return '[]'
	}
	first := set.ranges[0].min
	if set.ranges.len == 1 && first == set.ranges[0].max {
		return char_outside_class(first)
	}
	if p.env.ignore_case && first in p.env.folding.classes && p.env.char_to_set(first).equals(set) {
		return char_outside_class(first)
	}
	if first != 0 {
		if set.equals(p.env.digit) {
			return '\\d'
		}
		if set.equals(p.env.space) {
			return '\\s'
		}
		if set.equals(p.env.word) {
			return '\\w'
		}
	} else {
		if set.equals(p.env.non_digit) {
			return '\\D'
		}
		if set.equals(p.env.non_space) {
			return '\\S'
		}
		if set.equals(p.env.non_word) {
			return '\\W'
		}
		if !p.flags.dot_all && set.equals(p.env.non_line_term) {
			return '.'
		}
	}
	source := p.class_content(set)
	negated := p.class_content(set.negate())
	return if source.len <= negated.len { '[${source}]' } else { '[^${negated}]' }
}

// What is written is ASCII: the length in bytes is the one of the library.
fn shortest(a string, b string) string {
	return if a.len <= b.len { a } else { b }
}

// class_content is printCharClassContent: the shortest of several ways to write the set.
fn (p &Printer) class_content(set &CharSet) string {
	if set.ranges.len > 1 && set.has(`^`) && !set.has(`]`) {
		without := set.without_range(CharRange{`^`, `^`})
		return shortest(p.content_with_dash(set), p.content_with_dash(without) + '^')
	}
	return p.content_with_dash(set)
}

fn (p &Printer) content_with_dash(set &CharSet) string {
	if set.has(`-`) && !set.has(`.`) {
		without := set.without_range(CharRange{`-`, `-`})
		return shortest(p.content_with_escapes(set), '-' + p.content_with_escapes(without))
	}
	return p.content_with_escapes(set)
}

fn (p &Printer) content_with_escapes(set &CharSet) string {
	mut reduced := unsafe { set }
	mut prefix := ''
	if reduced.is_superset_of(p.env.space) {
		prefix += '\\s'
		reduced = reduced.without(p.env.space)
	}
	if reduced.is_superset_of(p.env.word) {
		prefix += '\\w'
		reduced = reduced.without(p.env.word)
	}
	if reduced.is_superset_of(p.env.digit) {
		prefix += '\\d'
		reduced = reduced.without(p.env.digit)
	}
	if prefix == '' || reduced.ranges.len > set.ranges.len * 2 + 2 {
		return p.simple_content(set)
	}
	return shortest(p.simple_content(set), prefix + p.simple_content(reduced))
}

fn (p &Printer) simple_content(set &CharSet) string {
	mut s := ''
	for r in set.ranges {
		s += range_in_class(r)
	}
	if !p.env.ignore_case {
		return s
	}
	mut already := p.env.empty()
	mut folded := ''
	for r in set.ranges {
		if !already.is_superset_of_range(r) {
			folded += range_in_class(r)
			already = already.union_with(p.env.with_case_varying_characters(set_of_range(p.env.max_character,
				r)))
		}
	}
	return shortest(s, folded)
}

fn range_in_class(r CharRange) string {
	if r.min == r.max {
		return char_in_class(r.min)
	}
	if r.min == r.max - 1 {
		return char_in_class(r.min) + char_in_class(r.max)
	}
	printable := (r.min >= `0` && r.max <= `9`) || (r.min >= `A` && r.max <= `Z`)
		|| (r.min >= `a` && r.max <= `z`)
	range := if printable {
		'${u8(r.min).ascii_str()}-${u8(r.max).ascii_str()}'
	} else {
		'${char_as_hex(r.min)}-${char_as_hex(r.max)}'
	}
	if r.max - r.min + 1 > 6 {
		return range
	}
	mut s := ''
	for c in r.min .. r.max + 1 {
		s += char_in_class(c)
	}
	return shortest(s, range)
}

fn char_as_hex(c int) string {
	if c == 0 {
		return '\\0'
	}
	hex := u32(c).hex()
	return if c < 16 {
		'\\x0${hex}'
	} else if c < 256 {
		'\\x${hex}'
	} else if c < 4096 {
		'\\u0${hex}'
	} else if c < 65536 {
		'\\u${hex}'
	} else {
		'\\u{${hex}}'
	}
}

fn char_in_class(c int) string {
	return printed_char(c, '\\]-^')
}

fn char_outside_class(c int) string {
	return printed_char(c, '()[]{}*+?|\\.^$/')
}

fn printed_char(c int, special string) string {
	return match c {
		`\n` {
			'\\n'
		}
		`\f` {
			'\\f'
		}
		`\t` {
			'\\t'
		}
		`\r` {
			'\\r'
		}
		else {
			if c >= 32 && c < 127 {
				s := u8(c).ascii_str()
				if special.contains(s) { '\\' + s } else { s }
			} else {
				char_as_hex(c)
			}
		}
	}
}
