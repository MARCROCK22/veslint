module rules

import svelte_compiler

// Port of the RemapContext of eslint-plugin-svelte 3.24.1's shared/svelte-compile-warns/index.ts: the
// text the Svelte compiler gets, which is the file with each <script> as TypeScript transpiles it
// (and a <style> as PostCSS gives it), and the way back from a place in it to the file, through the
// source map of the transformed text. The lines are those of LinesAndColumns (after `\n`, `\r\n` and
// `\r`) and the columns are UTF-16, as in a source map.

// SvcSegment is a segment of a source map: a column of the generated line, and the line (from 0) and
// the column of the source.
struct SvcSegment {
	column        int
	source_line   int
	source_column int
}

// SvcPart is a part of the compiled text (from `start` to `end`) and where it starts in the file. With
// `mappings` it is a transpiled script, whose text in the file ends at `source_end`.
struct SvcPart {
	start      int
	end        int
	source     int
	source_end int
	transpiled bool
	mappings   string
mut:
	// What place() needs of a transpiled part, from the first warning in it on: the segments of
	// `mappings`, and where the lines of the output and of the source start.
	segments      [][]SvcSegment
	starts        []int
	source_starts []int
}

// SvcTransform is a TransformResult: what the text from `start` to `end`, a script or a style, becomes.
struct SvcTransform {
	start    int
	end      int
	output   string
	mappings string
}

struct SvcRemap {
	text string
mut:
	code           string
	original_start int
	parts          []SvcPart
}

// append_original adds the text up to `end` as it is.
fn (mut r SvcRemap) append_original(end int) {
	code_start := r.code.len
	r.code += r.text[r.original_start..end]
	r.parts << SvcPart{
		start:  code_start
		end:    r.code.len
		source: r.original_start
	}
	r.original_start = end
}

// append_transpiled adds what a script, the text up to `end`, was transpiled to.
fn (mut r SvcRemap) append_transpiled(end int, output string, mappings string) {
	code_start := r.code.len
	r.code += output + '\n'
	r.parts << SvcPart{
		start:      code_start
		end:        r.code.len
		source:     r.original_start
		source_end: end
		transpiled: true
		mappings:   mappings
	}
	r.original_start = end
}

// warning is a warning of the compiler with the places of the file. The plugin takes the offset 0 for
// the start, or for the last character, as no place.
fn (mut r SvcRemap) warning(w SvcWarning) SvcWarning {
	mut start := svelte_compiler.no_pos
	mut end := svelte_compiler.no_pos
	if w.start != svelte_compiler.no_pos {
		if at := r.place(r.offset(w.start), false) {
			if at != 0 {
				start = at
			}
		}
	}
	if w.end != svelte_compiler.no_pos {
		if at := r.place(r.offset(w.end), true) {
			if at != 1 {
				end = at
			}
		}
	}
	return SvcWarning{
		...w
		start: start
		end:   end
	}
}

// offset is the offset the plugin takes for a place of the compiler. The compiler counts the lines by
// their `\n`, and the plugin takes the number for one of LinesAndColumns.
fn (r &SvcRemap) offset(pos int) int {
	if !r.code.contains_u8(`\r`) {
		return pos
	}
	mut line := 0
	mut line_start := 0
	for i in 0 .. pos {
		if r.code[i] == `\n` {
			line++
			line_start = i + 1
		}
	}
	starts := svc_line_starts(r.code)
	if starts[line] == line_start {
		return pos
	}
	return svc_advance(r.code, starts[line], utf16_length_of(r.code[line_start..pos]))
}

// place is the offset in the file of an offset of the compiled text; for the end of a warning, the one
// after that of the character before it.
fn (mut r SvcRemap) place(offset int, end bool) ?int {
	index := if end { offset - 1 } else { offset }
	for mut part in r.parts {
		if part.start > index || index >= part.end {
			continue
		}
		if !part.transpiled {
			return offset - part.start + part.source
		}
		output := r.code[part.start..part.end]
		if part.starts.len == 0 {
			part.segments = svc_decode_mappings(part.mappings)
			part.starts = svc_line_starts(output)
			part.source_starts = svc_line_starts(r.text[part.source..part.source_end])
		}
		mut line := part.starts.len - 1
		for part.starts[line] > index - part.start {
			line--
		}
		mut column := utf16_length_of(output[part.starts[line]..offset - part.start])
		if end {
			column--
		}
		source_line, source_column := svc_source_position(part.segments, line, column)?
		if source_line >= part.source_starts.len {
			return none
		}
		units := if end { source_column + 1 } else { source_column }
		return svc_advance(r.text, part.source + part.source_starts[source_line], units)
	}
	return none
}

// svc_source_position ports remapPosition, with the lines from 0.
fn svc_source_position(lines [][]SvcSegment, line int, column int) ?(int, int) {
	if line >= lines.len || lines[line].len == 0 {
		mut k := if line < lines.len { line } else { lines.len - 1 }
		for k >= 0 {
			if lines[k].len > 0 {
				last := lines[k].last()
				return last.source_line, last.source_column
			}
			k--
		}
		return none
	}
	segments := lines[line]
	mut found := segments.last()
	for i in 0 .. segments.len - 1 {
		if segments[i].column <= column && column < segments[i + 1].column {
			found = segments[i]
			break
		}
	}
	return found.source_line, found.source_column + (column - found.column)
}

// svc_line_starts is lineStartIndices of LinesAndColumns.
fn svc_line_starts(text string) []int {
	mut starts := [0]
	for i := 0; i < text.len; i++ {
		if text[i] == `\r` {
			if i + 1 < text.len && text[i + 1] == `\n` {
				i++
			}
			starts << i + 1
		} else if text[i] == `\n` {
			starts << i + 1
		}
	}
	return starts
}

// svc_advance is the offset `units` UTF-16 units after `start` (before it, with less than 0).
fn svc_advance(text string, start int, units int) int {
	mut left := units
	mut i := start
	for left > 0 && i < text.len {
		size := utf8_char_len(text[i])
		left -= if size == 4 { 2 } else { 1 }
		i += size
	}
	for left < 0 && i > 0 {
		i--
		for i > 0 && text[i] & 0xc0 == 0x80 {
			i--
		}
		left += if utf8_char_len(text[i]) == 4 { 2 } else { 1 }
	}
	return if i > text.len { text.len } else { i }
}

// svc_decode_mappings reads the `mappings` of a source map: the segments of each generated line.
fn svc_decode_mappings(mappings string) [][]SvcSegment {
	mut lines := [][]SvcSegment{}
	mut line := []SvcSegment{}
	mut source_line := 0
	mut source_column := 0
	mut column := 0
	mut fields := []int{cap: 5}
	mut value := 0
	mut shift := 0
	for i in 0 .. mappings.len + 1 {
		c := if i < mappings.len { mappings[i] } else { `;` }
		if c != `,` && c != `;` {
			digit := match c {
				`A`...`Z` { int(c - `A`) }
				`a`...`z` { int(c - `a`) + 26 }
				`0`...`9` { int(c - `0`) + 52 }
				`+` { 62 }
				else { 63 }
			}
			value |= (digit & 31) << shift
			shift += 5
			if digit & 32 == 0 {
				fields << if value & 1 == 1 { -(value >> 1) } else { value >> 1 }
				value = 0
				shift = 0
			}
			continue
		}
		if fields.len > 0 {
			column += fields[0]
			if fields.len > 3 {
				source_line += fields[2]
				source_column += fields[3]
				line << SvcSegment{
					column:        column
					source_line:   source_line
					source_column: source_column
				}
			}
			fields.clear()
		}
		if c == `;` {
			lines << line
			line = []SvcSegment{}
			column = 0
		}
	}
	return lines
}
