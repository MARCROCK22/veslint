module jsregexp

// The classes of the `v` mode (unicode sets): nested classes, `--`, `&&` and `\q{…}`. A class is a
// set of code points and of strings that are not one code point; ignoring case, every operand gets
// the code points of the case classes of its members before the operations, which gives the same as
// MaybeSimpleCaseFolding of the specification. V8, which this follows, does not do it for `\p{ASCII}`
// nor for the strings of one character of `\q{…}`, which it only folds.

struct RxClassSet {
mut:
	ranges  []u32   // sorted, disjoint pairs
	strings [][]u32 // the strings of no or several code points
}

// RxClassOperand is an operand of a class: a ClassSetCharacter (which can start a range) or a set.
struct RxClassOperand {
	character bool
	value     u32
	set       RxClassSet
}

// class_v reads a class of the `v` mode after its `[`.
fn (mut p RxParser) class_v() !RxClassSet {
	negated := p.eat(`^`)
	mut set := RxClassSet{}
	for p.peek(0) != `]` {
		op := p.peek(0)
		if op in [u32(`&`), `-`] && p.peek(1) == op {
			p.pos += 2
			other := p.class_v_operand()!.set
			set = if op == `&` { p.intersect(set, other) } else { p.subtract(set, other) }
			continue
		}
		operand := p.class_v_operand()!
		if operand.character && p.peek(0) == `-` && p.peek(1) != `-` {
			p.pos++
			high := p.class_v_operand()!
			set.ranges << p.closed([operand.value, high.value])
			continue
		}
		set.ranges << operand.set.ranges
		set.strings << operand.set.strings
	}
	p.pos++
	set.ranges = rx_normalize(set.ranges)
	if negated {
		// V8 rejects the complement of a class that may have strings.
		return RxClassSet{
			ranges: rx_complement(set.ranges)
		}
	}
	return set
}

// closed adds to the ranges their case classes, if the case is ignored.
fn (p &RxParser) closed(ranges []u32) []u32 {
	return if p.icase { rx_case_closure(ranges) } else { rx_normalize(ranges) }
}

fn (mut p RxParser) class_v_operand() !RxClassOperand {
	c := p.peek(0)
	p.pos++
	if c == `[` {
		return RxClassOperand{
			set: p.class_v()!
		}
	}
	if c != `\\` {
		return p.class_v_character(c)
	}
	e := p.peek(0)
	p.pos++
	if e == `p` {
		if set := p.string_property() {
			return RxClassOperand{
				set: set
			}
		}
	}
	is_set, ranges := p.class_escape(e)!
	if is_set {
		return RxClassOperand{
			set: RxClassSet{
				ranges: rx_normalize(ranges)
			}
		}
	}
	if e == `q` {
		return RxClassOperand{
			set: p.class_v_strings()
		}
	}
	p.pos--
	return p.class_v_character(p.class_v_escape())
}

fn (p &RxParser) class_v_character(c u32) RxClassOperand {
	return RxClassOperand{
		character: true
		value:     c
		set:       RxClassSet{
			ranges: p.closed([c, c])
		}
	}
}

// class_v_escape reads, after the `\`, an escape that stands for one code point in a class.
fn (mut p RxParser) class_v_escape() u32 {
	return if p.eat(`b`) { u32(0x08) } else { p.character_escape() }
}

// class_v_strings reads the `{a|bc|}` of `\q{a|bc|}`.
fn (mut p RxParser) class_v_strings() RxClassSet {
	mut set := RxClassSet{}
	mut text := []u32{}
	p.pos++ // `{`
	for {
		c := p.peek(0)
		p.pos++
		if c == `|` || c == `}` {
			if text.len == 1 {
				// V8 folds a string of one character and does not add its case class.
				c1 := if p.icase { rx_simple_fold(text[0]) } else { text[0] }
				set.ranges << [c1, c1]
			} else {
				set.strings << text
			}
			if c == `}` {
				break
			}
			text = []u32{}
			continue
		}
		text << if c == `\\` { p.class_v_escape() } else { c }
	}
	set.ranges = rx_normalize(set.ranges)
	return set
}

// string_property reads the `{…}` of `\p{…}` when the property is one of strings, which only the `v`
// mode has (`\p{RGI_Emoji}`).
fn (mut p RxParser) string_property() ?RxClassSet {
	mut end := p.pos + 1
	for end < p.src.len && p.src[end] != `}` {
		end++
	}
	if !p.sets || end >= p.src.len {
		return none
	}
	name := rx_text(p.src[p.pos + 1..end])
	if name !in regexp_string_properties {
		return none
	}
	p.pos = end + 1
	mut set := RxClassSet{}
	for line in regexp_emoji_data.split('\n') {
		fields := line.split('|')
		if name != 'RGI_Emoji' && name != fields[0] {
			continue
		}
		for point in fields[1].fields() {
			set.ranges << u32(point.parse_uint(16, 32) or { 0 })
		}
		for text in fields[2].fields() {
			set.strings << text.runes().map(u32(it))
		}
	}
	set.ranges = p.closed(set.ranges)
	return set
}

fn (p &RxParser) has_string(set RxClassSet, text []u32) bool {
	if !p.icase {
		return set.strings.any(it == text)
	}
	folded := text.map(rx_fold(it))
	return set.strings.any(it.map(rx_fold(it)) == folded)
}

fn (p &RxParser) intersect(a RxClassSet, b RxClassSet) RxClassSet {
	mut outside := rx_complement(rx_normalize(a.ranges))
	outside << rx_complement(b.ranges)
	return RxClassSet{
		ranges:  rx_complement(rx_normalize(outside))
		strings: a.strings.filter(p.has_string(b, it))
	}
}

fn (p &RxParser) subtract(a RxClassSet, b RxClassSet) RxClassSet {
	mut outside := rx_complement(rx_normalize(a.ranges))
	outside << b.ranges
	return RxClassSet{
		ranges:  rx_complement(rx_normalize(outside))
		strings: a.strings.filter(!p.has_string(b, it))
	}
}

// class_v_node is the atom of a class of the `v` mode: its longest strings first, then its code
// points, then the empty string.
fn (p &RxParser) class_v_node(set RxClassSet) RxNode {
	points := rx_set(set.ranges, false)
	if set.strings.len == 0 {
		return points
	}
	texts := set.strings.filter(it.len > 0)
	mut alternatives := p.strings_nodes(texts, 0)
	alternatives << points
	if texts.len < set.strings.len {
		alternatives << RxNode{
			kind: .empty
		}
	}
	return RxNode{
		kind:     .alt_
		children: alternatives
	}
}

// strings_nodes are the alternatives for strings that are the same one before `at`: one for each
// character that is next, and then the end of a string.
fn (p &RxParser) strings_nodes(texts [][]u32, at int) []RxNode {
	mut next := map[u32][][]u32{}
	for text in texts {
		if at < text.len {
			next[text[at]] << text
		}
	}
	mut out := []RxNode{}
	for c, group in next {
		rest := p.strings_nodes(group, at + 1)
		out << RxNode{
			kind:     .seq_
			children: [p.char_node(c), RxNode{
				kind:     .alt_
				children: rest
			}]
		}
	}
	if texts.any(it.len == at) {
		out << RxNode{
			kind: .empty
		}
	}
	return out
}
