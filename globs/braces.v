module globs

// The brace expansion of minimatch 11.0.8: brace-expansion 5.0.13 (`a{b,c}` gives `ab` and `ac`).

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
			'}').replace(escaped_comma, ',').replace(escaped_period, '.')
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
			if out.len >= expansion_max || length + expanded.len > expansion_max_length {
				return out
			}
			out << expanded
			length += expanded.len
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

// is_integer is `/^-?\d+$/`.
fn is_integer(text string) bool {
	digits := text.trim_string_left('-')
	return digits != '' && digits.bytes().all(it.is_digit())
}

// is_padded is `/^-?0\d/`.
fn is_padded(text string) bool {
	digits := text.trim_string_left('-')
	return digits.len > 1 && digits[0] == `0`
}

// sequence_values ports expandSequence.
fn sequence_values(parts []string, numeric bool) []string {
	first := if numeric { parts[0].i64() } else { i64(parts[0][0]) }
	last := if numeric { parts[1].i64() } else { i64(parts[1][0]) }
	mut step := if parts.len == 3 { parts[2].i64() } else { i64(1) }
	if step < 0 {
		step = -step
	}
	if step == 0 {
		step = 1
	}
	padded := parts.any(is_padded(it))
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
	mut rewrites := 0
	mut drop_empties := false
	mut first_group := true
	for {
		open, close := balanced_braces(rest) or { return combine(done, rest, [''], drop_empties) }
		before := rest[..open]
		body := rest[open + 1..close]
		after := rest[close + 1..]
		if before.ends_with('$') {
			done = combine(done, rest[..close + 1], [''], drop_empties && after == '')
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
			if rewrites < expansion_max_rewrites && comma_set_follows(after) {
				// `{a},b}`: the first `}` is a character of the set.
				rewrites++
				rest = rest[..close] + escaped_close + after
				top = true
				continue
			}
			return combine(done, rest, [''], drop_empties)
		}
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
			mut length := 0
			members: for member in members {
				for value in expand_braces(member, depth + 1, false) {
					if values.len >= expansion_max || length + value.len > expansion_max_length {
						break members
					}
					values << value
					length += value.len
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
