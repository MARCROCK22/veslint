module packed

// Ranges are ranges of numbers (code points), sorted and apart, with a value for each one when the
// stream has them.
pub struct Ranges {
pub mut:
	starts []u32
	ends   []u32
	values []u8
}

// ranges reads the stream of writeRanges of tools/packed.mjs.
pub fn ranges(data string, with_values bool) Ranges {
	mut out := Ranges{}
	mut r := reader(data)
	mut at := u32(0)
	for _ in 0 .. r.int() {
		start := at + u32(r.num())
		end := start + u32(r.num())
		out.starts << start
		out.ends << end
		if with_values {
			out.values << u8(r.num())
		}
		at = end + 1
	}
	return out
}

// index is the range that has a number, -1 when none has it.
pub fn (r &Ranges) index(n u32) int {
	mut low := 0
	mut high := r.starts.len - 1
	for low <= high {
		mid := (low + high) / 2
		if n < r.starts[mid] {
			high = mid - 1
		} else if n > r.ends[mid] {
			low = mid + 1
		} else {
			return mid
		}
	}
	return -1
}

pub fn (r &Ranges) has(n u32) bool {
	return r.index(n) >= 0
}
