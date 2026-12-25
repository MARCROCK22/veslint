module css

// Place is a position as css-tree and ESLint give it: line and column from 1, the column in UTF-16
// units.
pub struct Place {
pub:
	line   int
	column int
}

// Locator gives the places of the byte offsets of a text, as css-tree's OffsetToLocation and
// @eslint/css's CSSSourceCode: a line ends at \r\n, \n, \r or \f.
pub struct Locator {
pub:
	source string
	starts []int // the offset where each line starts
	// units are the UTF-16 offsets of the bytes 0, 256, 512…; none when the text is ASCII.
	units []int
}

const units_step = 256

pub fn new_locator(source string) Locator {
	mut starts := [bom_length(source)]
	mut i := starts[0]
	mut ascii := i == 0
	for i < source.len {
		c := source[i]
		i++
		if c > `\r` {
			ascii = ascii && c < 0x80
			continue
		}
		if c == `\r` && i < source.len && source[i] == `\n` {
			i++
			starts << i
		} else if is_newline(c) {
			starts << i
		}
	}
	mut units := []int{}
	if !ascii {
		mut unit := 0
		for at := 0; at <= source.len; at += units_step {
			units << unit
			unit += utf16_length(source, at, if at + units_step < source.len {
				at + units_step
			} else {
				source.len
			})
		}
	}
	return Locator{
		source: source
		starts: starts
		units:  units
	}
}

// utf16_offset is the offset in UTF-16 units of a byte offset.
pub fn (l &Locator) utf16_offset(offset int) int {
	if l.units.len == 0 {
		return offset
	}
	step := offset / units_step
	return l.units[step] + utf16_length(l.source, step * units_step, offset)
}

// line_index is the index in `starts` of the line of an offset.
pub fn (l &Locator) line_index(offset int) int {
	mut low := 0
	mut high := l.starts.len - 1
	for low < high {
		middle := (low + high + 1) / 2
		if l.starts[middle] <= offset {
			low = middle
		} else {
			high = middle - 1
		}
	}
	return low
}

pub fn (l &Locator) place(offset int) Place {
	index := l.line_index(offset)
	if offset <= l.starts[0] {
		return Place{1, 1}
	}
	return Place{
		line:   index + 1
		column: l.utf16_offset(offset) - l.utf16_offset(l.starts[index]) + 1
	}
}

// line_end is the offset where the text of a line ends, without its line break.
pub fn (l &Locator) line_end(index int) int {
	if index + 1 >= l.starts.len {
		return l.source.len
	}
	mut end := l.starts[index + 1] - 1
	if end > 0 && l.source[end] == `\n` && l.source[end - 1] == `\r` && end - 1 >= l.starts[index] {
		end--
	}
	return end
}

// offset_at is the byte offset of a line and a column, both from 1.
pub fn (l &Locator) offset_at(line int, column int) int {
	if line < 1 {
		return 0
	}
	if line > l.starts.len {
		return l.source.len
	}
	mut offset := l.starts[line - 1]
	mut left := column - 1
	for left > 0 && offset < l.source.len {
		c := l.source[offset]
		size := utf8_size(c)
		left -= if size == 4 { 2 } else { 1 }
		offset += size
	}
	return offset
}

@[inline]
fn utf8_size(c u8) int {
	return if c < 0x80 {
		1
	} else if c >= 0xF0 {
		4
	} else if c >= 0xE0 {
		3
	} else if c >= 0xC0 {
		2
	} else {
		1
	}
}

// utf16_length is the number of UTF-16 units of a part of a text. A character of four bytes has one
// unit at its first byte and one at its third, so that an offset inside it stands between the two
// (last_unit).
pub fn utf16_length(source string, start int, end int) int {
	mut length := 0
	for i in start .. end {
		c := source[i]
		if c < 0x80 || c >= 0xC0 || (i >= 2 && source[i - 2] >= 0xF0) {
			length++
		}
	}
	return length
}

// last_unit is the offset of the last UTF-16 unit before `end`: of the character that ends there, or
// the middle of one of two units.
fn last_unit(source string, end int) int {
	mut at := end - 1
	for at > 0 && source[at] >= 0x80 && source[at] < 0xC0 {
		at--
	}
	return if source[at] >= 0xF0 { at + 2 } else { at }
}
