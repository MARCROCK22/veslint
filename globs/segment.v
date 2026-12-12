module globs

import jsregexp

// A part of a pattern between two `/`, as @isaacs/nonrecursive-glob-match 1.1.0 (the matcher of
// minimatch 11) reads it: `*`, `?`, classes and the extended groups `@(a|b)`, `?(a)`, `*(a)`,
// `+(a)` and `!(a)`.

enum ItemKind {
	literal // the character `ch`
	any     // `?`
	star    // `*`
	class   // a class: the regular expression `class` on one character
	group   // an extended group: `group` (one of `@?*+!`) and its alternatives
	// Only while the pattern is read:
	open
	bar
	close
}

struct Item {
	kind         ItemKind
	ch           rune
	class        ?jsregexp.JsRegex // none: the class of no character
	group        u8
	alternatives [][]Item
}

// Segment is the part, compiled.
struct Segment {
	items      []Item
	is_literal bool
	literal    string // the text it is equal to, when it has no wildcards
}

// new_segment compiles the text of a part.
fn new_segment(text string) !Segment {
	// A part that is only an empty group is that text; `!()` is any text but the empty one.
	groups := text !in ['?()', '*()', '+()', '@()']
	tokens := segment_tokens(text.runes(), groups)!
	mut closes := map[int]int{}
	mut opened := []int{}
	for i, token in tokens {
		if token.kind == .open {
			opened << i
		} else if token.kind == .close && opened.len > 0 {
			closes[opened.pop()] = i
		}
	}
	items := segment_alternatives(tokens, closes, 0, tokens.len, true)[0]
	is_literal := items.all(it.kind == .literal)
	return Segment{
		items:      items
		is_literal: is_literal
		literal:    if is_literal { items.map(it.ch).string() } else { '' }
	}
}

// segment_tokens ports tokenize.
fn segment_tokens(text []rune, groups bool) ![]Item {
	mut out := []Item{}
	mut i := 0
	for i < text.len {
		c := text[i]
		if c == `\\` {
			// One at the end is itself.
			out << Item{
				ch: if i + 1 < text.len { text[i + 1] } else { c }
			}
			i += 2
			continue
		}
		if c == `[` {
			class, length := parse_class(text, i)!
			if length > 0 {
				out << class
				i += length
				continue
			}
		}
		if groups && c in [`!`, `?`, `+`, `*`, `@`] && i + 1 < text.len && text[i + 1] == `(` {
			out << Item{
				kind:  .open
				group: u8(c)
			}
			i += 2
			continue
		}
		out << if groups && c == `|` {
			Item{
				kind: .bar
			}
		} else if groups && c == `)` {
			Item{
				kind: .close
			}
		} else if c == `*` {
			Item{
				kind: .star
			}
		} else if c == `?` {
			Item{
				kind: .any
			}
		} else {
			Item{
				ch: c
			}
		}
		i++
	}
	return out
}

// segment_alternatives ports build: the alternatives between two tokens. A group that is not closed is
// its text, and so are a `|` and a `)` outside every group.
fn segment_alternatives(tokens []Item, closes map[int]int, start int, end int, top bool) [][]Item {
	mut out := [][]Item{}
	mut sequence := []Item{}
	for i := start; i < end; i++ {
		token := tokens[i]
		match token.kind {
			.open {
				if close := closes[i] {
					sequence << Item{
						kind:         .group
						group:        token.group
						alternatives: segment_alternatives(tokens, closes, i + 1, close, false)
					}
					i = close
				} else {
					sequence << Item{
						ch: rune(token.group)
					}
					sequence << Item{
						ch: `(`
					}
				}
			}
			.bar {
				if top {
					sequence << Item{
						ch: `|`
					}
				} else {
					out << sequence
					sequence = []Item{}
				}
			}
			.close {
				sequence << Item{
					ch: `)`
				}
			}
			else {
				sequence << token
			}
		}
	}
	out << sequence
	return out
}

// The POSIX classes, as Unicode properties; `true` for one that is written as what it does not have.
const posix_classes = [
	PosixClass{'[:alnum:]', '\\p{L}\\p{Nl}\\p{Nd}', false},
	PosixClass{'[:alpha:]', '\\p{L}\\p{Nl}', false},
	PosixClass{'[:ascii:]', '\\x00-\\x7f', false},
	PosixClass{'[:blank:]', '\\p{Zs}\\t', false},
	PosixClass{'[:cntrl:]', '\\p{Cc}', false},
	PosixClass{'[:digit:]', '\\p{Nd}', false},
	PosixClass{'[:graph:]', '\\p{Z}\\p{C}', true},
	PosixClass{'[:lower:]', '\\p{Ll}', false},
	PosixClass{'[:print:]', '\\p{C}', true},
	PosixClass{'[:punct:]', '\\p{P}\\p{S}', false},
	PosixClass{'[:space:]', '\\p{Z}\\t\\r\\n\\v\\f', false},
	PosixClass{'[:upper:]', '\\p{Lu}', false},
	PosixClass{'[:word:]', '\\p{L}\\p{Nl}\\p{Nd}\\p{Pc}', false},
	PosixClass{'[:xdigit:]', 'A-Fa-f0-9', false},
]

struct PosixClass {
	name       string
	properties string
	negated    bool
}

// starts_at tells whether `text` has `part` at `at`.
fn starts_at(text []rune, part string, at int) bool {
	runes := part.runes()
	return at + runes.len <= text.len && text[at..at + runes.len] == runes
}

// class_escape escapes a character for a class of a regular expression.
fn class_escape(c rune) string {
	return if c in [`[`, `]`, `\\`, `-`] { '\\' + c.str() } else { c.str() }
}

// parse_class ports parseClass: the class that starts at `at`, and its length; 0 when it is not
// closed, and its `[` is a character. One without characters (`[b-a]`) takes the rest of the part,
// which matches nothing.
fn parse_class(text []rune, at int) !(Item, int) {
	mut ranges := ''
	mut negations := ''
	mut i := at + 1
	mut saw_start := false
	mut escaping := false
	mut negated := false
	mut end := at
	mut range_start := rune(0)
	mut in_range := false
	nothing := Item{
		kind: .class
	}
	scan: for i < text.len {
		c := text[i]
		if c in [`!`, `^`] && i == at + 1 {
			negated = true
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
			for class in posix_classes {
				if starts_at(text, class.name, i) {
					if in_range {
						return nothing, text.len - at
					}
					i += class.name.len
					if class.negated {
						negations += class.properties
					} else {
						ranges += class.properties
					}
					continue scan
				}
			}
		}
		escaping = false
		if in_range {
			if c > range_start {
				ranges += class_escape(range_start) + '-' + class_escape(c)
			} else if c == range_start {
				ranges += class_escape(c)
			}
			in_range = false
			i++
			continue
		}
		if starts_at(text, '-]', i + 1) {
			ranges += class_escape(c) + '\\-'
			i += 2
			continue
		}
		if i + 1 < text.len && text[i + 1] == `-` {
			range_start = c
			in_range = true
			i += 2
			continue
		}
		ranges += class_escape(c)
		i++
	}
	if end < i {
		return nothing, 0
	}
	if ranges == '' && negations == '' {
		return nothing, text.len - at
	}
	has := '[' + if negated { '^' } else { '' } + ranges + ']'
	has_not := '[' + if negated { '' } else { '^' } + negations + ']'
	source := '^' + if ranges != '' && negations != '' {
		'(${has}|${has_not})'
	} else if ranges != '' {
		has
	} else {
		has_not
	}
	return Item{
		kind:  .class
		class: jsregexp.js_regex_new(source, 'u')!
	}, end - at
}

// matches tells whether the part matches a whole name of a path, which is not empty.
fn (s &Segment) matches(name string) bool {
	if s.is_literal {
		return name == s.literal
	}
	text := name.runes()
	mut at := []bool{len: text.len + 1}
	at[0] = true
	return ends_of(s.items, text, at)[text.len]
}

// ends_of gives where the items can end in `text` when they start at one of the places of `starts`.
fn ends_of(items []Item, text []rune, starts []bool) []bool {
	mut at := starts.clone()
	for item in items {
		if true !in at {
			break
		}
		at = item_ends(item, text, at)
	}
	return at
}

// any_ends is ends_of with one of the alternatives.
fn any_ends(alternatives [][]Item, text []rune, starts []bool) []bool {
	mut out := []bool{len: starts.len}
	for items in alternatives {
		for i, reached in ends_of(items, text, starts) {
			if reached {
				out[i] = true
			}
		}
	}
	return out
}

fn item_ends(item Item, text []rune, starts []bool) []bool {
	mut out := []bool{len: starts.len}
	match item.kind {
		.literal {
			for i, c in text {
				out[i + 1] = starts[i] && c == item.ch
			}
		}
		.any {
			for i in 0 .. text.len {
				out[i + 1] = starts[i]
			}
		}
		.class {
			for i, c in text {
				if starts[i] {
					out[i + 1] = item.has(c)
				}
			}
		}
		.star {
			mut reached := false
			for i, start in starts {
				reached = reached || start
				out[i] = reached
			}
		}
		else {
			match item.group {
				`@` {
					return any_ends(item.alternatives, text, starts)
				}
				`?` {
					out = any_ends(item.alternatives, text, starts)
					for i, start in starts {
						out[i] = out[i] || start
					}
				}
				`!` {
					// What no alternative matches.
					for i, start in starts {
						if !start {
							continue
						}
						mut from := []bool{len: starts.len}
						from[i] = true
						matched := any_ends(item.alternatives, text, from)
						for j in i .. starts.len {
							if !matched[j] {
								out[j] = true
							}
						}
					}
				}
				else {
					// `*` and `+`: again from where each time ends.
					mut from := starts.clone()
					for true in from {
						ends := any_ends(item.alternatives, text, from)
						for i, reached in ends {
							from[i] = reached && !out[i]
							out[i] = out[i] || reached
						}
					}
					if item.group == `*` {
						for i, start in starts {
							out[i] = out[i] || start
						}
					}
				}
			}
		}
	}
	return out
}

// has tells whether the class has the character.
fn (item &Item) has(c rune) bool {
	class := item.class or { return false }
	mut units := []u16{}
	jsregexp.append_utf16(mut units, u32(c))
	return class.test(units) or { false }
}
