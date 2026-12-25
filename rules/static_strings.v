module rules

import math

// The strings of static_value.v. One of up to js_rope_min units is its UTF-16 units; a longer one
// that concatenates, repeats or cuts others keeps them as they are (a rope, as V8 does), so that
// `'a'.padEnd(2 ** 28).length` takes neither the time nor the memory of its 268 million units. The
// functions here are what the rest reads of a string without asking which of the two it is; js_units
// writes a rope out, once.

// js_max_string is V8's String::kMaxLength on 64 bits: a longer string is a RangeError.
const js_max_string = 536870888

const js_rope_min = 1 << 16

enum JsTextKind as u8 {
	flat
	concat
	repeat
	slice
}

@[heap]
struct JsText {
	length int
	start  int // slice
	depth  int
	left   &JsText = unsafe { nil } // concat: the first part; repeat and slice: what they read
	right  &JsText = unsafe { nil }
mut:
	kind  JsTextKind
	units []u16 // flat
}

// js_text_value is a string made of others, written out unless it is long.
fn js_text_value(t &JsText) JsAny {
	if t.length <= js_rope_min {
		mut units := []u16{cap: t.length}
		t.read(0, t.length, mut units)
		return js_any_string(units)
	}
	if t.depth > 200 {
		t.write_out()
		return JsAny{
			kind: .string_
			text: &JsText{
				length: t.length
				units:  t.units
			}
		}
	}
	return JsAny{
		kind: .string_
		text: t
	}
}

// write_out makes a rope its units.
fn (t &JsText) write_out() {
	if t.kind != .flat {
		mut units := []u16{cap: t.length}
		t.read(0, t.length, mut units)
		mut text := unsafe { t }
		text.units = units
		text.kind = .flat
	}
}

// read appends the units from..to.
fn (r &JsText) read(from int, to int, mut out []u16) {
	if from >= to {
		return
	}
	match r.kind {
		.flat {
			out << r.units[from..to]
		}
		.concat {
			middle := r.left.length
			if from < middle {
				r.left.read(from, math.min(to, middle), mut out)
			}
			if to > middle {
				r.right.read(math.max(from, middle) - middle, to - middle, mut out)
			}
		}
		.repeat {
			part := r.left.length
			mut at := from
			for at < to {
				start := at % part
				end := math.min(part, start + (to - at))
				r.left.read(start, end, mut out)
				at += end - start
			}
		}
		.slice {
			r.left.read(r.start + from, r.start + to, mut out)
		}
	}
}

fn (r &JsText) at(i int) u16 {
	mut rope := unsafe { r }
	mut at := i
	for {
		match rope.kind {
			.flat {
				return rope.units[at]
			}
			.concat {
				if at < rope.left.length {
					rope = rope.left
				} else {
					at -= rope.left.length
					rope = rope.right
				}
			}
			.repeat {
				at %= rope.left.length
				rope = rope.left
			}
			.slice {
				at += rope.start
				rope = rope.left
			}
		}
	}
	return 0
}

// js_string_length is the `length` of a string.
fn js_string_length(v JsAny) int {
	return v.text.length
}

// js_string_at is a unit of a string.
fn js_string_at(v JsAny, i int) u16 {
	return v.text.at(i)
}

// js_units gives the units of a string.
fn js_units(v JsAny) []u16 {
	v.text.write_out()
	return v.text.units
}

// js_string_text is a string as a V string (a lone surrogate becomes U+FFFD).
fn js_string_text(v JsAny) string {
	return stv_units_string(js_units(v))
}

// js_concat is `a + b` of two strings; none for the RangeError of a string too long.
fn js_concat(a JsAny, b JsAny) ?JsAny {
	left := js_string_length(a)
	right := js_string_length(b)
	if left == 0 {
		return b
	}
	if right == 0 {
		return a
	}
	if i64(left) + right > js_max_string {
		return none
	}
	return js_text_value(&JsText{
		kind:   .concat
		length: left + right
		left:   a.text
		right:  b.text
		depth:  math.max(a.text.depth, b.text.depth) + 1
	})
}

// js_repeat is a string `count` times; none for the RangeError of a string too long.
fn js_repeat(v JsAny, count int) ?JsAny {
	length := js_string_length(v)
	if length == 0 || count == 0 {
		return js_any_string([])
	}
	if i64(length) * count > js_max_string {
		return none
	}
	if count == 1 {
		return v
	}
	return js_text_value(&JsText{
		kind:   .repeat
		length: length * count
		left:   v.text
		depth:  v.text.depth + 1
	})
}

// js_slice is the units from..to of a string.
fn js_slice(v JsAny, from int, to int) JsAny {
	if from >= to {
		return js_any_string([])
	}
	if from == 0 && to == js_string_length(v) {
		return v
	}
	if v.text.kind == .flat && to - from <= js_rope_min {
		return js_any_string(v.text.units[from..to])
	}
	return js_text_value(&JsText{
		kind:   .slice
		length: to - from
		start:  from
		left:   v.text
		depth:  v.text.depth + 1
	})
}

const js_chunk = 1 << 16

// js_string_compare is the order of two strings by their units: negative, 0 or positive.
fn js_string_compare(a JsAny, b JsAny) int {
	x := js_string_length(a)
	y := js_string_length(b)
	length := math.min(x, y)
	if a.text.kind == .flat && b.text.kind == .flat {
		return js_units_compare(a.text.units, b.text.units)
	}
	if a.text != b.text {
		p := a.text
		q := b.text
		for from := 0; from < length; from += js_chunk {
			to := math.min(length, from + js_chunk)
			mut left := []u16{cap: to - from}
			mut right := []u16{cap: to - from}
			p.read(from, to, mut left)
			q.read(from, to, mut right)
			order := js_units_compare(left, right)
			if order != 0 {
				return order
			}
		}
	}
	return x - y
}

fn js_units_compare(a []u16, b []u16) int {
	for i in 0 .. math.min(a.len, b.len) {
		if a[i] != b[i] {
			return int(a[i]) - int(b[i])
		}
	}
	return a.len - b.len
}

fn js_string_equal(a JsAny, b JsAny) bool {
	return js_string_length(a) == js_string_length(b) && js_string_compare(a, b) == 0
}

// js_string_index_of is where `search` starts in `s` from an index on, or -1.
fn js_string_index_of(s JsAny, search JsAny, from int) int {
	length := js_string_length(s)
	size := js_string_length(search)
	if size == 0 {
		return if from <= length { from } else { -1 }
	}
	if from + size > length {
		return -1
	}
	if s.text.kind == .flat {
		return stv_index_of(s.text.units, js_units(search), from)
	}
	wanted := js_units(search)
	step := math.max(js_chunk, size)
	for at := from; at + size <= length; at += step {
		to := math.min(length, at + step + size - 1)
		mut units := []u16{cap: to - at}
		s.text.read(at, to, mut units)
		found := stv_index_of(units, wanted, 0)
		if found >= 0 {
			return at + found
		}
	}
	return -1
}

// js_string_last_index_of is the last place at or before `from` where `search` is, or -1.
fn js_string_last_index_of(s JsAny, search JsAny, from int) int {
	size := js_string_length(search)
	start := math.min(from, js_string_length(s) - size)
	if start < 0 {
		return -1
	}
	if size == 0 {
		return start
	}
	units := js_units(s)
	wanted := js_units(search)
	for i := start; i >= 0; i-- {
		if units[i] == wanted[0] && units[i..i + size] == wanted {
			return i
		}
	}
	return -1
}

// js_string_has_at: `search` is in `s` at an index.
fn js_string_has_at(s JsAny, search JsAny, at int) bool {
	size := js_string_length(search)
	return at >= 0 && at + size <= js_string_length(s)
		&& js_string_equal(js_slice(s, at, at + size), search)
}

// stv_index_of is where `search` starts in the units from an index on, or -1 (Knuth, Morris and
// Pratt's search).
fn stv_index_of(s []u16, search []u16, from int) int {
	if search.len == 0 {
		return if from <= s.len { from } else { -1 }
	}
	if from + search.len > s.len {
		return -1
	}
	if search.len == 1 {
		for i in from .. s.len {
			if s[i] == search[0] {
				return i
			}
		}
		return -1
	}
	mut back := []int{len: search.len}
	mut k := 0
	for i in 1 .. search.len {
		for k > 0 && search[i] != search[k] {
			k = back[k - 1]
		}
		if search[i] == search[k] {
			k++
		}
		back[i] = k
	}
	k = 0
	for i in from .. s.len {
		for k > 0 && s[i] != search[k] {
			k = back[k - 1]
		}
		if s[i] == search[k] {
			k++
		}
		if k == search.len {
			return i + 1 - k
		}
	}
	return -1
}

// js_trim_string is a string without the white space at its ends.
fn js_trim_string(s JsAny, start bool, end bool) JsAny {
	mut a := 0
	mut b := js_string_length(s)
	if start {
		for a < b && is_js_space(rune(js_string_at(s, a))) {
			a++
		}
	}
	if end {
		for b > a && is_js_space(rune(js_string_at(s, b - 1))) {
			b--
		}
	}
	return js_slice(s, a, b)
}

// js_code_point_size is how many units the code point at an index of a string takes.
fn js_code_point_size(s []u16, i int) int {
	return if s[i] >= 0xd800 && s[i] <= 0xdbff && i + 1 < s.len && s[i + 1] >= 0xdc00
		&& s[i + 1] <= 0xdfff {
		2
	} else {
		1
	}
}

// js_code_points gives the code points of a string, each as a string (its iterator).
fn js_code_points(s []u16) []JsAny {
	mut out := []JsAny{cap: s.len}
	mut i := 0
	for i < s.len {
		size := js_code_point_size(s, i)
		out << js_any_string(s[i..i + size].clone())
		i += size
	}
	return out
}

// JsTextBuilder writes a string from its parts.
struct JsTextBuilder {
mut:
	units []u16
	text  JsAny = js_any_string([])
}

// add appends a string; none for the RangeError of a string too long.
fn (mut b JsTextBuilder) add(v JsAny) ? {
	length := js_string_length(v)
	if length > js_rope_min {
		b.flush()?
		b.text = js_concat(b.text, v)?
		return
	}
	v.text.read(0, length, mut b.units)
	if b.units.len > js_rope_min {
		b.flush()?
	}
}

fn (mut b JsTextBuilder) flush() ? {
	if b.units.len > 0 {
		b.text = js_concat(b.text, js_any_string(b.units))?
		b.units = []u16{}
	}
}

fn (mut b JsTextBuilder) finish() ?JsAny {
	b.flush()?
	return b.text
}
