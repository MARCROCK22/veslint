module rules

import offsets

// Whether a rule veslint does not run could have used a directive. A problem of a rule, wherever it is,
// uses the last `disable` before it for the rule or for every rule, when no `eslint-disable` suppresses it
// already in the case of a directive of one line. So the directive has the places from its own to the one
// of the next directive for that rule, without the suppressed ones: when there are none in the file, no
// rule uses it.

// DirectivePlace is a place as ESLint compares it: line and column from 1.
struct DirectivePlace {
	line   int
	column int
}

fn (a DirectivePlace) < (b DirectivePlace) bool {
	return a.line < b.line || (a.line == b.line && a.column < b.column)
}

fn (e &DirectiveEntry) place() DirectivePlace {
	return DirectivePlace{
		line:   e.line
		column: e.column
	}
}

fn (e &DirectiveEntry) is_for(rule string) bool {
	return !e.has_rule || e.rule == rule
}

// directive_line_width is the length in UTF-16 units of a line from 1, or -1 when the file does not have it.
fn directive_line_width(src string, lines offsets.LineStarts, line int) int {
	start := lines.start_of(line - 1)
	if start < 0 {
		return -1
	}
	next := lines.start_of(line)
	limit := if next < 0 { src.len } else { next }
	mut units := 0
	for pos := start; pos < limit; pos++ {
		if next >= 0 && pos + offsets.line_break_len(src, pos) == next {
			break
		}
		if (src[pos] & 0xC0) != 0x80 {
			units += if src[pos] >= 0xF0 { 2 } else { 1 }
		}
	}
	return units
}

// first_place is the first place of the file from another one on, none after its end. A problem may be at
// the end of a line.
fn first_place(src string, lines offsets.LineStarts, from DirectivePlace) ?DirectivePlace {
	width := directive_line_width(src, lines, from.line)
	if width < 0 {
		return none
	}
	if from.column > width + 1 {
		return first_place(src, lines, DirectivePlace{from.line + 1, 1})
	}
	return DirectivePlace{from.line, if from.column < 1 { 1 } else { from.column }}
}

// may_be_used tells whether one of `names`, rules which are on and veslint does not run, could use the directive
// `index` of `entries`. `block` are the directives applied before them, none for the `eslint-disable` ones
// themselves.
fn may_be_used(src string, lines offsets.LineStarts, entries []DirectiveEntry, index int, block []DirectiveEntry, names []string) bool {
	entry := entries[index]
	mut generic := false
	for rule in names {
		if !entry.is_for(rule) {
			continue
		}
		// The rules no directive names have the same answer.
		if !entries.any(it.has_rule && it.rule == rule) && !block.any(it.has_rule && it.rule == rule) {
			if generic {
				continue
			}
			generic = true
		}
		if rule_may_use(src, lines, entries, index, block, rule) {
			return true
		}
	}
	return false
}

fn rule_may_use(src string, lines offsets.LineStarts, entries []DirectiveEntry, index int, block []DirectiveEntry, rule string) bool {
	mut end := DirectivePlace{max_int, 0}
	for next in entries[index + 1..] {
		if next.is_for(rule) {
			end = next.place()
			break
		}
	}
	mut at := first_place(src, lines, entries[index].place()) or { return false }
	mut disabled := false
	for item in block {
		if !item.is_for(rule) {
			continue
		}
		place := item.place()
		if disabled && at < place {
			// Up to here it was suppressed.
			at = first_place(src, lines, place) or { return false }
		}
		if !disabled && at < place {
			// Nothing suppresses the places from `at` to this directive.
			break
		}
		disabled = item.disable
	}
	return !disabled && at < end
}
