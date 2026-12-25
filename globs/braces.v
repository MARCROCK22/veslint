module globs

// The brace expansion of minimatch 11.0.22: brace-expansion 5.1.6 (`a{b,c}` gives `ab` and `ac`).

// The most patterns a pattern gives, the most characters they have together and how deep the sets
// nest (EXPANSION_MAX, EXPANSION_MAX_LENGTH and EXPANSION_MAX_DEPTH). Its limit of steps, which
// only a pattern made to be slow reaches, is not here.
const expansion_max = 100_000
const expansion_max_length = 4_000_000
const expansion_max_depth = 1_000
const expansion_max_rewrites = 1_000

// What an escaped character is while the braces are expanded: one that is not a brace, a comma nor a
// period.
const escaped_slash = '\x00S\x00'
const escaped_open = '\x00O\x00'
const escaped_close = '\x00C\x00'
const escaped_comma = '\x00M\x00'
const escaped_period = '\x00P\x00'
// The `}` of `{a},b}` that is not the end of the set.
const rewritten_close = '\x00R\x00'

// brace_expand ports braceExpand of minimatch: the patterns without braces a pattern stands for,
// each one once.
pub fn brace_expand(pattern string) []string {
	if !has_closed_brace(pattern) {
		return [pattern]
	}
	// An escaped backslash comes back escaped.
	mut text := pattern.replace('\\\\', '\\\\\\\\')
	if text.starts_with('{}') {
		text = '\\{\\}' + text[2..]
	}
	text = text.replace('\\\\', escaped_slash).replace('\\{', escaped_open).replace('\\}',
		escaped_close).replace('\\,', escaped_comma).replace('\\.', escaped_period)
	mut out := []string{}
	mut seen := map[string]bool{}
	for expanded in expand_braces(text, 0, true) {
		plain := expanded.replace(escaped_slash, '\\').replace(escaped_open, '{').replace(escaped_close,
			'}').replace(rewritten_close, '}').replace(escaped_comma, ',').replace(escaped_period, '.')
		if plain !in seen {
			seen[plain] = true
			out << plain
		}
	}
	return out
}

// has_closed_brace is `/\{(?:(?!\{).)*\}/.test(pattern)`: a `{` and, on its line, a `}` with no
// other `{` between them.
fn has_closed_brace(pattern string) bool {
	mut open := false
	for c in pattern {
		match c {
			`{` {
				open = true
			}
			`}` {
				if open {
					return true
				}
			}
			`\n`, `\r` {
				open = false
			}
			else {}
		}
	}
	return false
}

// balanced_braces ports balanced-match: where the first set of `text` opens and closes (the outer
// one, or the widest of those that close when some `{` does not); none when no set closes.
fn balanced_braces(text string) ?(int, int) {
	mut ai := text.index('{') or { return none }
	mut bi := text.index_after('}', ai + 1) or { -1 }
	if bi <= 0 {
		return none
	}
	mut i := ai
	mut opened := []int{}
	mut left := text.len
	mut right := -1
	for i >= 0 {
		if i == ai {
			opened << i
			ai = text.index_after('{', i + 1) or { -1 }
		} else if opened.len == 1 {
			return opened[0], bi
		} else {
			if opened.len > 0 {
				start := opened.pop()
				if start < left {
					left = start
					right = bi
				}
			}
			bi = text.index_after('}', i + 1) or { -1 }
		}
		i = if ai < bi && ai >= 0 { ai } else { bi }
	}
	if opened.len > 0 && right >= 0 {
		return left, right
	}
	return none
}

// comma_set_follows is `/,(?!,).*\}/.test(text)`.
fn comma_set_follows(text string) bool {
	mut close := false
	for i := text.len - 1; i >= 0; i-- {
		match text[i] {
			`}` {
				close = true
			}
			`\n`, `\r` {
				close = false
			}
			`,` {
				if close && (i + 1 == text.len || text[i + 1] != `,`) {
					return true
				}
			}
			else {}
		}
	}
	return false
}

// comma_parts ports parseCommaParts: the members of a set, with the sets inside them whole.
fn comma_parts(body string) []string {
	mut parts := []string{}
	mut carry := ''
	mut rest := body
	for {
		open, close := balanced_braces(rest) or {
			mut tail := rest.split(',')
			tail[0] = carry + tail[0]
			parts << tail
			return parts
		}
		mut before := rest[..open].split(',')
		before[0] = carry + before[0]
		before[before.len - 1] += rest[open..close + 1]
		rest = rest[close + 1..]
		if rest == '' {
			parts << before
			return parts
		}
		carry = before.pop()
		parts << before
	}
	return parts
}

// LiteralBody is what the text of a group that is neither a set nor a sequence has.
enum LiteralBody {
	plain           // nothing to expand
	sequence        // `..` outside its own groups: the group closes at its `}` and is only text
	nested_sequence // a sequence in one of its groups
}

struct LiteralGroup {
	start  int
	dollar bool // it comes after a `$`
mut:
	has_child bool
	has_dots  bool // `..`, not before its end
	expands   bool // a sequence in it does
}

// literal_body ports scanLiteralBody; `levels` is how deep a sequence may be.
fn literal_body(body string, levels int) LiteralBody {
	if !body.contains('..') {
		return .plain
	}
	mut groups := []LiteralGroup{}
	mut nested := false
	for i := 0; i < body.len; i++ {
		c := body[i]
		if c == `{` {
			if groups.len > 0 {
				groups[groups.len - 1].has_child = true
			}
			groups << LiteralGroup{
				start:  i
				dollar: i > 0 && body[i - 1] == `$`
			}
		} else if c == `}` {
			if groups.len == 0 {
				continue
			}
			group := groups.pop()
			expands := if group.dollar {
				false
			} else if group.has_child {
				!group.has_dots && group.expands
			} else {
				group.has_dots && groups.len + 1 <= levels
					&& is_sequence(body[group.start + 1..i])
			}
			if expands {
				if groups.len > 0 {
					groups[groups.len - 1].expands = true
				} else {
					nested = true
				}
			}
		} else if separates(body, i) {
			if groups.len > 0 {
				groups[groups.len - 1].has_dots = true
			} else if i + 2 < body.len {
				return .sequence
			}
		}
	}
	return if nested { .nested_sequence } else { .plain }
}

// separates tells whether the `..` of a sequence is at `at`: not one before the end of its group.
fn separates(text string, at int) bool {
	rest := text[at..]
	return rest.starts_with('..') && !rest.starts_with('..}') && !rest[2..].starts_with(rewritten_close)
}

// later_close ports runsPast: where the group before `text` ends for Bash, when it is not at its own `}`
// but at a later one, with a `,` or a `..` before it.
fn later_close(text string) ?int {
	mut depth := 0
	mut separated := false
	for i, c in text {
		if c == `{` {
			depth++
		} else if c == `}` {
			if depth > 0 {
				depth--
			} else if separated {
				return i
			}
		} else if depth == 0 && (c == `,` || separates(text, i)) {
			separated = true
		}
	}
	return none
}

// plain_length is how long the text is with its escaped characters as they were.
fn plain_length(text string) int {
	// Each one is three long, two of them these.
	return text.len - text.count('\x00')
}

// combine is each of `prefixes`, `middle` and each of `values`, up to the limits.
fn combine(prefixes []string, middle string, values []string, drop_empties bool) []string {
	mut out := []string{}
	mut length := 0
	for prefix in prefixes {
		start := prefix + middle
		for value in values {
			if drop_empties && start == '' && value == '' {
				continue
			}
			expanded := start + value
			length += plain_length(expanded)
			if out.len >= expansion_max || length > expansion_max_length {
				return out
			}
			out << expanded
		}
	}
	return out
}

// sequence_parts are the two or three parts of `1..5`, `5..1..2` or `a..e`; none for another text.
// `numeric` tells the first two from the last one.
fn sequence_parts(body string) ?([]string, bool) {
	parts := body.split('..')
	if parts.len !in [2, 3] {
		return none
	}
	if parts.len == 3 && !is_integer(parts[2]) {
		return none
	}
	if is_integer(parts[0]) && is_integer(parts[1]) {
		return parts, true
	}
	if parts[0].len == 1 && parts[0][0].is_letter() && parts[1].len == 1 && parts[1][0].is_letter() {
		return parts, false
	}
	return none
}

fn is_sequence(body string) bool {
	if parts, _ := sequence_parts(body) {
		return parts.len > 0
	}
	return false
}

// is_integer is `/^[-+]?\d+$/`.
fn is_integer(text string) bool {
	digits := if text != '' && text[0] in [`-`, `+`] { text[1..] } else { text }
	return digits != '' && digits.bytes().all(it.is_digit())
}

// is_padded is `/^-?0\d/`.
fn is_padded(text string) bool {
	digits := text.trim_string_left('-')
	return digits.len > 1 && digits[0] == `0`
}

// sequence_values ports expandSequence.
fn sequence_values(parts []string, numeric bool) []string {
	numbers := parts.map(it.trim_string_left('+').i64())
	first := if numeric { numbers[0] } else { i64(parts[0][0]) }
	last := if numeric { numbers[1] } else { i64(parts[1][0]) }
	mut step := if parts.len == 3 { numbers[2] } else { i64(1) }
	if step < 0 {
		step = -step
	}
	if step == 0 {
		step = 1
	}
	// `{1..10..02}` is `1 3 5 7 9`: the step does not say how wide they are.
	padded := is_padded(parts[0]) || is_padded(parts[1])
	width := if parts[0].len > parts[1].len { parts[0].len } else { parts[1].len }
	mut out := []string{}
	mut length := 0
	for i := first; (if last < first { i >= last } else { i <= last }) && out.len < expansion_max; i += if last < first {
		-step
	} else {
		step
	} {
		mut value := ''
		if numeric {
			value = i.str()
			if padded && value.len < width {
				zeros := '0'.repeat(width - value.len)
				value = if i < 0 { '-' + zeros + value[1..] } else { zeros + value }
			}
		} else if i != i64(`\\`) {
			value = u8(i).ascii_str()
		}
		if length + value.len > expansion_max_length {
			break
		}
		out << value
		length += value.len
	}
	return out
}

// expand_braces ports expand_ of brace-expansion.
fn expand_braces(text string, depth int, is_top bool) []string {
	if depth > expansion_max_depth {
		return [text]
	}
	mut top := is_top
	mut rest := text
	mut done := ['']
	// Text for before the next set: a group with nothing to expand, as in `{a}{1..3}`.
	mut pending := ''
	mut rewrites := 0
	mut drop_empties := false
	mut first_group := true
	for {
		open, close := balanced_braces(rest) or {
			return combine(done, pending + rest, [''], drop_empties)
		}
		before := pending + rest[..open]
		body := rest[open + 1..close]
		group := rest[open..close + 1]
		after := rest[close + 1..]
		drops := drop_empties && after == ''
		if open > 0 && rest[open - 1] == `$` {
			done = combine(done, before + group, [''], drops)
			pending = ''
			first_group = false
			if after == '' {
				break
			}
			rest = after
			continue
		}
		mut sequence := []string{}
		mut numeric := false
		if parts, is_numeric := sequence_parts(body) {
			sequence = parts.clone()
			numeric = is_numeric
		}
		if sequence.len == 0 && !body.contains(',') {
			kind := literal_body(body, expansion_max_depth - depth)
			if after != '' && kind != .sequence {
				if rewrites < expansion_max_rewrites && comma_set_follows(after) {
					// `{a},b}`: the first `}` is a character of the set.
					rewrites++
					rest = rest[..close] + rewritten_close + after
					top = true
					continue
				}
				if past := later_close(after) {
					// `{a}..{1..2}}`: the group ends there, and nothing in it expands.
					pending = before + group + after[..past + 1]
					rest = after[past + 1..]
					first_group = false
					continue
				}
			}
			first_group = false
			if kind == .nested_sequence {
				// `{a{1..2}}` is `{a1} {a2}`.
				inner := expand_braces(body, depth + 1, false).map('{' + it + '}')
				done = combine(done, before, inner, drops)
				pending = ''
				if after == '' {
					break
				}
			} else {
				pending = before + group
			}
			rest = after
			continue
		}
		pending = ''
		if first_group {
			drop_empties = top && sequence.len == 0
			first_group = false
		}
		mut values := []string{}
		if sequence.len > 0 {
			values = sequence_values(sequence, numeric)
		} else {
			mut members := comma_parts(body)
			if members.len == 1 {
				// `x{{a,b}}y` is `x{a}y x{b}y`.
				members = expand_braces(members[0], depth + 1, false).map('{' + it + '}')
				if members.len == 1 {
					done = combine(done, before + members[0], [''], drop_empties && after == '')
					if after == '' {
						break
					}
					rest = after
					continue
				}
			}
			// The empty ones that are not going to be there do not count for the limit.
			skips := drop_empties && after == '' && before == '' && done.all(it == '')
			mut length := 0
			members: for member in members {
				for value in expand_braces(member, depth + 1, false) {
					if skips && value == '' {
						continue
					}
					length += plain_length(value)
					if values.len >= expansion_max || length > expansion_max_length {
						break members
					}
					values << value
				}
			}
		}
		done = combine(done, before, values, drop_empties && after == '')
		if after == '' {
			break
		}
		rest = after
	}
	return done
}
