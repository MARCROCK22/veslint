module refa

import regexpp

// Flags are the flags of a regular expression, as JS.Flags.
pub struct Flags {
pub:
	dot_all      bool
	global       bool
	has_indices  bool
	ignore_case  bool
	multiline    bool
	sticky       bool
	unicode      bool
	unicode_sets bool
}

// check is the check of isFlags: `u` and `v` are not together.
pub fn (f Flags) check() ! {
	if f.unicode && f.unicode_sets {
		return error('Invalid flags.')
	}
}

pub fn (f Flags) is_unicode() bool {
	return f.unicode || f.unicode_sets
}

const space_ranges = [CharRange{0x09, 0x0d}, CharRange{0x20, 0x20}, CharRange{0xa0, 0xa0},
	CharRange{0x1680, 0x1680}, CharRange{0x2000, 0x200a}, CharRange{0x2028, 0x2029},
	CharRange{0x202f, 0x202f}, CharRange{0x205f, 0x205f}, CharRange{0x3000, 0x3000},
	CharRange{0xfeff, 0xfeff}]
const word_ranges = [CharRange{0x30, 0x39}, CharRange{0x41, 0x5a}, CharRange{0x5f, 0x5f},
	CharRange{0x61, 0x7a}]
const line_terminator_ranges = [CharRange{0x0a, 0x0a}, CharRange{0x0d, 0x0d},
	CharRange{0x2028, 0x2029}]

// CaseFolding is the table of the `i` flag: the characters that are the same as each one (itself
// included), and the set of the characters that have others.
@[heap]
struct CaseFolding {
	classes map[int][]int
	varying &CharSet
}

// CharEnv are the character sets of the escapes with some flags (refa's CharEnv), `folding` nil
// without the `i` flag.
@[heap]
pub struct CharEnv {
	folding      &CaseFolding = unsafe { nil }
	properties   &PropertyCache
	unicode      bool
	unicode_sets bool
pub:
	ignore_case   bool
	max_character int
	line_term     &CharSet
	non_line_term &CharSet
	space         &CharSet
	non_space     &CharSet
	digit         &CharSet
	non_digit     &CharSet
	word          &CharSet
	non_word      &CharSet
}

// PropertyCache keeps the sets of the properties already used by one CharEnv.
@[heap]
struct PropertyCache {
mut:
	chars   map[string]&CharSet
	negated map[string]&CharSet
	strings map[string]&UnicodeSet
}

// Tables are the tables of one thread, made when they are first used.
@[heap]
pub struct Tables {
mut:
	envs     map[int]&CharEnv
	foldings map[int]&CaseFolding
}

pub fn new_tables() &Tables {
	return &Tables{}
}

// folding_of decodes the case folding table.
fn (mut t Tables) folding_of(unicode bool) &CaseFolding {
	key := int(unicode)
	if f := t.foldings[key] {
		return f
	}
	mut classes := map[int][]int{}
	mut all := []int{}
	for class in decode_words(if unicode { unicode_case_folding } else { utf16_case_folding }) {
		for c in class {
			classes[c] = class
		}
		all << class
	}
	all.sort()
	f := &CaseFolding{
		classes: classes
		varying: set_of_chars(if unicode { max_unicode } else { max_utf16 }, all)
	}
	t.foldings[key] = f
	return f
}

// env is getCharEnv.
pub fn (mut t Tables) env(flags Flags) &CharEnv {
	unicode := flags.is_unicode()
	key := int(unicode) | (int(flags.ignore_case) << 1) | (int(flags.unicode_sets) << 2)
	if e := t.envs[key] {
		return e
	}
	maximum := if unicode { max_unicode } else { max_utf16 }
	empty := empty_set(maximum)
	mut word := empty.union_ranges(word_ranges)
	mut folding := unsafe { &CaseFolding(nil) }
	if flags.ignore_case {
		folding = t.folding_of(unicode)
		if unicode {
			word = with_case_varying(word, folding)
		}
	}
	line := empty.union_ranges(line_terminator_ranges)
	space := empty.union_ranges(space_ranges)
	digit := set_of_range(maximum, CharRange{0x30, 0x39})
	e := &CharEnv{
		folding:       folding
		properties:    &PropertyCache{}
		unicode:       unicode
		unicode_sets:  flags.unicode_sets
		ignore_case:   flags.ignore_case
		max_character: maximum
		line_term:     line
		non_line_term: line.negate()
		space:         space
		non_space:     space.negate()
		digit:         digit
		non_digit:     digit.negate()
		word:          word
		non_word:      word.negate()
	}
	t.envs[key] = e
	return e
}

pub fn (e &CharEnv) empty() &CharSet {
	return empty_set(e.max_character)
}

pub fn (e &CharEnv) all() &CharSet {
	return all_set(e.max_character)
}

// case_varying are the characters that have others that are the same with the `i` flag.
pub fn (e &CharEnv) case_varying() &CharSet {
	return e.folding.varying
}

fn with_case_varying(cs &CharSet, folding &CaseFolding) &CharSet {
	if cs.is_superset_of(folding.varying) {
		return cs
	}
	varying := cs.intersect(folding.varying)
	if varying.is_empty() {
		return cs
	}
	mut more := []CharRange{}
	for r in varying.ranges {
		for c in r.min .. r.max + 1 {
			for v in folding.classes[c] {
				if v != c && !cs.has(v) {
					more << CharRange{v, v}
				}
			}
		}
	}
	return if more.len == 0 { cs } else { cs.union_ranges(more) }
}

// with_case_varying_characters adds to the set the characters that are the same as its own with
// the `i` flag (which the CharEnv has).
pub fn (e &CharEnv) with_case_varying_characters(cs &CharSet) &CharSet {
	return with_case_varying(cs, e.folding)
}

// char_to_set is the toCharSet of refa's CharCaseFolding: the characters that are the same as `c`.
pub fn (e &CharEnv) char_to_set(c int) &CharSet {
	if e.ignore_case {
		if class := e.folding.classes[c] {
			return set_of_chars(e.max_character, class)
		}
	}
	return set_of_range(e.max_character, CharRange{c, c})
}

// canonicalize gives the first of the characters that are the same as `c`.
fn (e &CharEnv) canonicalize(c int) int {
	if e.ignore_case {
		if class := e.folding.classes[c] {
			return class[0]
		}
	}
	return c
}

// ClassItem is a member of a character class: a range of characters, or an escape.
struct ClassItem {
	range  CharRange
	escape int = -1 // the CharacterSet node
}

// create_char_set is createCharSet, with the escapes as the CharacterSet nodes of `ast`.
fn (e &CharEnv) create_char_set(ast &regexpp.Ast, items []ClassItem, flags Flags) !&CharSet {
	mut ranges := []CharRange{}
	mut full_case_check := false
	for item in items {
		if item.escape >= 0 {
			set := e.predefined_set(ast, item.escape, flags)!
			if set.is_all() {
				return set
			}
			ranges << set.ranges
			continue
		}
		r := item.range
		if r.min == r.max {
			if e.ignore_case && !full_case_check {
				if class := e.folding.classes[r.min] {
					for c in class {
						ranges << CharRange{c, c}
					}
					continue
				}
			}
			ranges << r
			continue
		}
		if e.ignore_case && !full_case_check && !e.folding.varying.is_disjoint_with_range(r) {
			full_case_check = true
		}
		ranges << r
	}
	cs := e.empty().union_ranges(ranges)
	if !e.ignore_case || !full_case_check {
		return cs
	}
	return e.with_case_varying_characters(cs)
}

// char_set_of is JS.createCharSet of characters and ranges.
pub fn (e &CharEnv) char_set_of(ranges []CharRange) &CharSet {
	ast := regexpp.Ast{}
	return e.create_char_set(&ast, ranges.map(ClassItem{ range: it }), Flags{}) or { e.empty() }
}

fn (e &CharEnv) predefined_set(ast &regexpp.Ast, node int, flags Flags) !&CharSet {
	n := &ast.nodes[node]
	return match n.set_kind {
		.any {
			if flags.dot_all { e.all() } else { e.non_line_term }
		}
		.digit {
			if n.negate { e.non_digit } else { e.digit }
		}
		.space {
			if n.negate { e.non_space } else { e.space }
		}
		.word {
			if n.negate { e.non_word } else { e.word }
		}
		.property {
			e.character_property(n.key, if n.has_value { ?string(n.value_str) } else { none },
				n.negate)!
		}
	}
}

// character_property is getCharacterProperty.
pub fn (e &CharEnv) character_property(key string, value ?string, negate bool) !&CharSet {
	if !e.unicode {
		return error('Unicode property escapes cannot be used without the u flag.')
	}
	cache_key := if v := value { '${key}=${v}' } else { key }
	mut cache := unsafe { e.properties }
	if negate {
		if set := cache.negated[cache_key] {
			return set
		}
	} else if set := cache.chars[cache_key] {
		return set
	}
	data := property_data(key, value)!
	set, negated := if e.ignore_case {
		varying := e.with_case_varying_characters(data)
		if e.unicode_sets {
			varying, varying.negate()
		} else {
			varying, e.with_case_varying_characters(data.negate())
		}
	} else {
		data, data.negate()
	}
	cache.chars[cache_key] = set
	cache.negated[cache_key] = negated
	return if negate { negated } else { set }
}

// string_property is getStringProperty.
fn (e &CharEnv) string_property(key string) !&UnicodeSet {
	mut cache := unsafe { e.properties }
	if set := cache.strings[key] {
		return set
	}
	at := string_property_names.index(key)
	set := if at < 0 {
		unicode_set_of(property_data(key, none)!)
	} else {
		mut chars := &CharSet{
			maximum: max_unicode
			ranges:  decode_ranges(string_property_chars[at])
		}
		if e.ignore_case {
			chars = e.with_case_varying_characters(chars)
		}
		unicode_set_from(chars, e.string_set(decode_words(string_property_words[at])))
	}
	cache.strings[key] = set
	return set
}

// property_data are the characters of a property, `gc=Lu`, `Script=Latin` or a name alone: a
// binary property or a value of General_Category.
fn property_data(key string, value ?string) !&CharSet {
	mut name := key
	if v := value {
		prefix := match key {
			'General_Category', 'gc' { 'gc' }
			'Script', 'sc' { 'sc' }
			'Script_Extensions', 'scx' { 'scx' }
			else { return error('Unknown Unicode property name ${key}.') }
		}

		name = '${prefix}=${v}'
	}
	mut at := property_index(name)
	if at < 0 && value == none {
		at = property_index('gc=${name}')
	}
	if at < 0 {
		if v := value {
			return error('Unknown Unicode property value ${v} for the name ${key}.')
		}
		return error('Unknown lone Unicode property name or value ${key}.')
	}
	return &CharSet{
		maximum: max_unicode
		ranges:  decode_ranges(property_sets[at])
	}
}

fn property_index(name string) int {
	for i, names in property_names {
		if names.contains(name) && name in names.split(' ') {
			return i
		}
	}
	return -1
}

// Decoder reads the numbers of refa/unicode_tables.v.
struct Decoder {
	text string
mut:
	at int
}

fn (mut d Decoder) number() int {
	mut value := 0
	mut shift := 0
	for {
		c := d.text[d.at]
		d.at++
		digit := match c {
			`A`...`Z` { int(c - `A`) }
			`a`...`z` { int(c - `a`) + 26 }
			`0`...`9` { int(c - `0`) + 52 }
			`+` { 62 }
			else { 63 }
		}

		value |= (digit & 31) << shift
		shift += 5
		if digit < 32 {
			break
		}
	}
	return value
}

fn (mut d Decoder) signed() int {
	n := d.number()
	return if n & 1 == 1 { -((n + 1) / 2) } else { n / 2 }
}

fn decode_ranges(text string) []CharRange {
	mut d := Decoder{
		text: text
	}
	mut out := []CharRange{}
	mut last := 0
	for d.at < text.len {
		min := last + d.number()
		last = min + d.number()
		out << CharRange{min, last}
	}
	return out
}

fn decode_words(text string) [][]int {
	mut d := Decoder{
		text: text
	}
	count := d.number()
	mut out := [][]int{cap: count}
	mut last := []int{}
	for _ in 0 .. count {
		mut word := []int{len: d.number()}
		for i in 0 .. word.len {
			word[i] = d.signed() + if i < last.len { last[i] } else { 0 }
		}
		out << word
		last = word.clone()
	}
	return out
}
