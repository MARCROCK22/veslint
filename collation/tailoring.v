module collation

import compress.deflate
import encoding.base64
import sync

// The orders of the locales: what each tailoring of ICU maps in another way than the root, from
// locales_data.v (tools/gen_collation_locales.mjs says how it is written). Each one is read the first
// time a collator needs it.

// Bytes reads numbers in LEB128.
struct Bytes {
	data []u8
mut:
	at      int
	primary i64 // the last one that `element` read
}

fn (mut b Bytes) num() u64 {
	mut n := u64(0)
	mut shift := 0
	for {
		v := b.data[b.at]
		b.at++
		n |= u64(v & 0x7f) << shift
		shift += 7
		if v < 0x80 {
			return n
		}
	}
	return n
}

fn (mut b Bytes) int() int {
	return int(b.num())
}

fn (mut b Bytes) signed() i64 {
	n := b.num()
	return if n & 1 == 0 { i64(n >> 1) } else { -i64(n >> 1) - 1 }
}

// points reads a list of code points, each one as a difference from `cp`.
fn (mut b Bytes) points(cp u32) []u32 {
	count := b.int()
	mut points := []u32{cap: count}
	for _ in 0 .. count {
		points << u32(i64(cp) + b.signed())
	}
	return points
}

// element reads an element: its primary as a difference from the last one, then its other weights, as they
// are or as their place in a palette.
fn (mut b Bytes) element(palette []u32) u64 {
	b.primary += b.signed()
	rest := b.num()
	return (u64(b.primary) << primary_shift) | if palette.len > 0 {
		u64(palette[int(rest)])
	} else {
		rest
	}
}

// unpack reads a part of locales_data.v.
fn unpack(data string, size int) []u8 {
	return deflate.decompress_raw_bounded(base64.decode(data.replace('\n', '')), size) or {
		panic('collation: ${err}')
	}.decoded
}

// Tailoring is the order of a locale.
@[heap]
struct Tailoring {
mut:
	options u32
	// The order of the scripts: from which first two bytes of the primaries on, how much is added to the
	// first one.
	reorder_from       []u32
	reorder_difference []i64
	// The code points it maps, sorted. at[k] is the place in `elements` of the one of cps[k], or
	// -1 - the place in `contexts` of its contexts.
	cps      []u32
	at       []int
	elements []u64
	contexts [][]Context
	latin    []u64
	// The digits it maps that are not ASCII: the zero of each ten.
	digits []u32
	// As Tables.unsafe_backward, for its own contractions.
	unsafe_backward map[u32]bool
	// Two ASCII strings compare as in the root.
	plain_ascii bool
}

fn (t &Tailoring) find(cp u32) int {
	mut low := 0
	mut high := t.cps.len - 1
	for low <= high {
		mid := (low + high) / 2
		if t.cps[mid] < cp {
			low = mid + 1
		} else if t.cps[mid] > cp {
			high = mid - 1
		} else {
			return mid
		}
	}
	return -1
}

fn (t &Tailoring) reorder(primary u64) u64 {
	mut k := t.reorder_from.len - 1
	for k >= 0 && primary >> 16 < t.reorder_from[k] {
		k--
	}
	return if k < 0 { primary } else { u64(i64(primary) + (t.reorder_difference[k] << 24)) }
}

// Tailorings is the data of all of them, and the ones that were read.
struct Tailorings {
mut:
	palette      []u32
	digit_starts []u32
	data         []u8
	start        []int // where each one starts in data
	mutex        &sync.Mutex = sync.new_mutex()
	read         map[int]&Tailoring
}

const tailorings_value = &Tailorings{}
const tailorings_once = sync.new_once()

fn tailorings() &Tailorings {
	mut once := tailorings_once
	once.do(load_tailorings)
	return tailorings_value
}

fn load_tailorings() {
	unsafe {
		mut t := tailorings_value
		t.load()
	}
}

fn (mut t Tailorings) load() {
	mut b := Bytes{
		data: unpack(tailorings_data, tailorings_size)
	}
	for _ in 0 .. b.int() {
		t.palette << u32(b.num())
	}
	mut digit := u32(0)
	for _ in 0 .. b.int() {
		digit += u32(b.num())
		t.digit_starts << digit
	}
	mut sizes := []int{}
	for _ in 0 .. b.int() {
		sizes << b.int()
	}
	mut at := b.at
	for size in sizes {
		t.start << at
		at += size
	}
	t.data = b.data
}

// tailoring is the one of a number of locales_data.v (1 or more).
fn tailoring(number int) &Tailoring {
	mut all := unsafe { tailorings() }
	all.mutex.lock()
	defer {
		all.mutex.unlock()
	}
	if found := all.read[number] {
		return found
	}
	loaded := all.load_tailoring(number)
	unsafe {
		all.read[number] = loaded
	}
	return loaded
}

// SortedPoint is a code point of a tailoring with its place (Tailoring.at).
struct SortedPoint {
	cp u32
	at int
}

fn (all &Tailorings) load_tailoring(number int) &Tailoring {
	root := tables()
	mut b := Bytes{
		data: all.data
		at:   all.start[number - 1]
	}
	mut t := &Tailoring{
		options: u32(b.num())
	}
	mut digit := u32(0)
	for _ in 0 .. b.int() {
		digit += u32(b.num())
		t.digits << digit
	}
	mut from := u32(0)
	for _ in 0 .. b.int() {
		from += u32(b.num())
		t.reorder_from << from
		t.reorder_difference << b.signed()
	}
	mut points := []SortedPoint{}
	list := b.int()
	if list > 0 {
		t.load_han_order(list - 1, mut points)
	}
	mut previous := i64(-1)
	for _ in 0 .. b.int() {
		cp := u32(previous + 1 + i64(b.num()))
		previous = cp
		prefixes := b.int()
		if prefixes == 0 {
			points << SortedPoint{cp, t.elements.len}
			t.elements << b.element(all.palette)
			continue
		}
		mut contexts := []Context{cap: prefixes}
		for _ in 0 .. prefixes {
			prefix := b.points(cp)
			count := b.int()
			mut alone := []u64{}
			mut suffixes := []Suffix{cap: count - 1}
			for k in 0 .. count {
				suffix := b.points(cp)
				size := b.int()
				mut elements := []u64{cap: size}
				for _ in 0 .. size {
					elements << b.element(all.palette)
				}
				if k == 0 {
					alone = elements.clone()
				} else {
					suffixes << Suffix{
						points:   suffix
						elements: elements
					}
					for point in suffix {
						t.unsafe_backward[first_unit(point)] = true
					}
				}
			}
			contexts << root.with_suffixes(prefix, alone, suffixes)
		}
		contexts.sort(a.prefix.len > b.prefix.len)
		points << SortedPoint{cp, -1 - t.contexts.len}
		t.contexts << contexts
	}
	if list > 0 {
		points.sort(a.cp < b.cp)
	}
	t.cps = points.map(it.cp)
	t.at = points.map(it.at)
	t.latin = root.root.latin.clone()
	for k, cp in t.cps {
		if cp >= latin_limit {
			break
		}
		t.latin[cp] = if t.at[k] >= 0 { t.elements[t.at[k]] } else { max_u64 }
	}
	t.plain_ascii = t.has_plain_ascii(root)
	return t
}

// load_han_order reads a list of Han characters: the segments with the elements of their first one and the
// step from one to the next, then the characters.
fn (mut t Tailoring) load_han_order(list int, mut points []SortedPoint) {
	mut b := Bytes{
		data: unpack(han_order_data[list], han_order_sizes[list])
	}
	mut counts := []int{}
	mut steps := []u64{}
	mut firsts := [][]u64{}
	mut total := 0
	for _ in 0 .. b.int() {
		counts << b.int()
		total += counts.last()
		primary_step := b.num()
		steps << (primary_step << primary_shift) + b.num()
		size := b.int()
		mut elements := []u64{cap: size}
		for _ in 0 .. size {
			elements << b.element([])
		}
		firsts << elements
	}
	points.ensure_cap(total)
	mut cp := i64(0)
	for k, first in firsts {
		for i in 0 .. counts[k] {
			cp += b.signed()
			last := first.last() + steps[k] * u64(i)
			if first.len == 1 {
				points << SortedPoint{u32(cp), t.elements.len}
				t.elements << last
				continue
			}
			mut elements := first[..first.len - 1].clone()
			elements << last
			points << SortedPoint{u32(cp), -1 - t.contexts.len}
			t.contexts << [Context{
				alone: elements
			}]
		}
	}
}

// has_plain_ascii: no ASCII string has other elements than in the root, and the order of the scripts leaves
// its characters as they are.
fn (t &Tailoring) has_plain_ascii(root &Tables) bool {
	for k, cp in t.cps {
		if cp >= 0x80 {
			break
		}
		if t.at[k] >= 0 || t.contexts[-1 - t.at[k]].len > 1 {
			return false
		}
		context := t.contexts[-1 - t.at[k]][0]
		if context.alone != root.single(cp) || context.suffixes.any(it.points.all(it < 0x80)) {
			return false
		}
	}
	mut primaries := []u64{}
	for cp in u32(0) .. 0x80 {
		for element in root.single(cp) {
			primaries << element >> primary_shift
		}
	}
	primaries.sort()
	for i in 1 .. primaries.len {
		if primaries[i] != primaries[i - 1] && t.reorder(primaries[i - 1]) >= t.reorder(primaries[i]) {
			return false
		}
	}
	return true
}
