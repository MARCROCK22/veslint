module react_compiler

// printCodeFrame of CompilerError.ts with codeFrameColumns of @babel/code-frame 7.29.17 (no colors).

const codeframe_lines_above = 2
const codeframe_lines_below = 3
const codeframe_max_lines = 10
const codeframe_abbreviated_source_lines = 5

// split_lines splits a text at every line break of JavaScript, as code-frame does.
pub fn split_lines(src string) []string {
	mut out := []string{}
	mut start := 0
	mut i := 0
	for i < src.len {
		c := src[i]
		if c == `\n` || c == `\r` {
			out << src[start..i]
			i++
			if c == `\r` && i < src.len && src[i] == `\n` {
				i++
			}
			start = i
			continue
		}
		if c == 0xE2 && i + 2 < src.len && src[i + 1] == 0x80 && src[i + 2] in [
			u8(0xA8),
			0xA9,
		] {
			out << src[start..i]
			i += 3
			start = i
			continue
		}
		i++
	}
	out << src[start..]
	return out
}

fn utf16_len(s string) int {
	mut n := 0
	for i := 0; i < s.len; i++ {
		c := s[i]
		if c & 0xC0 != 0x80 {
			n += if c >= 0xF0 { 2 } else { 1 }
		}
	}
	return n
}

struct Marker {
	set   bool // the line has a marker
	range bool // with columns; a marker without them is only the `>`
	from  int
	count int
}

fn print_code_frame(lines []string, loc SourceLocation, message string) string {
	frame := code_frame_lines(lines, loc, message)
	if loc.end_line - loc.start_line < codeframe_max_lines {
		return frame.join('\n')
	}
	// Upstream splits the printed frame, so the message's own line breaks count too.
	printed := frame.join('\n').split('\n')
	pipe := printed[0].index('|') or { -1 }
	mut out := []string{}
	head := codeframe_lines_above + codeframe_abbreviated_source_lines
	tail := codeframe_lines_below + codeframe_abbreviated_source_lines
	out << printed[..if head < printed.len { head } else { printed.len }]
	out << ' '.repeat(if pipe > 0 { pipe } else { 0 }) + '…'
	out << printed[if printed.len > tail { printed.len - tail } else { 0 }..]
	return out.join('\n')
}

fn code_frame_lines(lines []string, loc SourceLocation, message string) []string {
	start_line := loc.start_line
	end_line := loc.end_line
	start_column := loc.start_column + 1
	end_column := loc.end_column + 1
	start := if start_line - (codeframe_lines_above + 1) > 0 {
		start_line - (codeframe_lines_above + 1)
	} else {
		0
	}
	end := if end_line + codeframe_lines_below < lines.len {
		end_line + codeframe_lines_below
	} else {
		lines.len
	}
	line_diff := end_line - start_line
	marker := fn [lines, start_line, start_column, end_column, line_diff] (number int) Marker {
		i := number - start_line
		if i < 0 || i > line_diff {
			return Marker{}
		}
		if line_diff == 0 {
			if start_column == end_column {
				return Marker{true, true, start_column, 0}
			}
			return Marker{true, true, start_column, end_column - start_column}
		}
		if i == 0 {
			return Marker{true, true, start_column, utf16_len(lines[number - 1]) - start_column + 1}
		}
		if i == line_diff {
			return Marker{true, true, 0, end_column}
		}
		// code-frame reads `source[lineNumber - i]`: the line after the first one, for every line.
		return Marker{true, true, 0, utf16_len(lines[number - i])}
	}
	width := end.str().len
	mut out := []string{}
	for index := start; index < end; index++ {
		number := index + 1
		line := lines[index]
		text := ' ${number}'
		padded := text[if text.len > width { text.len - width } else { 0 }..]
		gutter := ' ${padded} |'
		m := marker(number)
		if !m.set {
			out << ' ${gutter}' + if line.len > 0 { ' ${line}' } else { '' }
			continue
		}
		mut printed := '>${gutter}' + if line.len > 0 { ' ${line}' } else { '' }
		// The spaces before the markers: the line's own characters up to the column, tabs kept.
		mut spacing := ''
		mut unit := 0
		for k := 0; k < line.len && unit < m.from - 1; k++ {
			c := line[k]
			if c & 0xC0 == 0x80 {
				continue
			}
			if c == `\t` {
				spacing += '\t'
				unit++
			} else if c >= 0xF0 && unit + 1 < m.from - 1 {
				spacing += '  '
				unit += 2
			} else {
				spacing += ' '
				unit++
			}
		}
		mut blank := ''
		for c in gutter {
			blank += if c >= `0` && c <= `9` { ' ' } else { c.ascii_str() }
		}
		count := if m.count == 0 { 1 } else { m.count }
		printed += '\n ${blank} ${spacing}${'^'.repeat(count)}'
		if !marker(number + 1).set && message != '' {
			printed += ' ' + message
		}
		out << printed
	}
	return out
}
