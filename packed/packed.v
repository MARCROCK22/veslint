module packed

// The streams of numbers the generated tables are written with: each number in groups of five bits,
// the lowest first, one character of a 64-character alphabet for each group, with the sixth bit set
// on every one but the last. The writer is tools/packed.mjs.

// Reader reads the numbers of a stream, one after the other.
pub struct Reader {
	s string
mut:
	i int
}

// reader starts to read a stream.
pub fn reader(s string) Reader {
	return Reader{
		s: s
	}
}

// num is the next number.
pub fn (mut r Reader) num() u64 {
	mut n := u64(0)
	mut shift := u64(0)
	for {
		v := digit(r.s[r.i])
		r.i++
		if v < 0 {
			continue
		}
		n |= u64(v & 31) << shift
		shift += 5
		if v < 32 {
			return n
		}
	}
	return n
}

// int is the next number, as an int.
pub fn (mut r Reader) int() int {
	return int(r.num())
}

// signed is the next number, one written with its sign.
pub fn (mut r Reader) signed() i64 {
	n := r.num()
	return if n & 1 == 0 { i64(n >> 1) } else { -i64(n >> 1) - 1 }
}

// digit is the value of a character of the alphabet (-1 for a line break).
fn digit(c u8) int {
	return match true {
		c >= `A` && c <= `Z` { int(c - `A`) }
		c >= `a` && c <= `z` { int(c - `a`) + 26 }
		c >= `0` && c <= `9` { int(c - `0`) + 52 }
		c == `+` { 62 }
		c == `/` { 63 }
		else { -1 }
	}
}
