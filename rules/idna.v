module rules

import packed
import sync

// The domain to ASCII of the URL Standard (UTS #46: not transitional, without CheckHyphens or
// VerifyDnsLength, with CheckBidi and CheckJoiners), line by line as the one of ada 4.0.0, the URL
// parser of Node 26: the mapping, the normalization, Punycode and the validity of the labels. What
// ada does and the standard does not is kept: a domain of ASCII is only put in lower case (its
// labels with `xn--` are not decoded), the bidi rule looks at each label by itself, and a label
// with a joiner that is right skips it. idna_data.v has the tables, which
// tools/gen_idna_tables.mjs takes from ada; test_idna_* of rules_test.v checks all of it against
// Node (tests/idna_cases.json).

// idna_max_domain is ada's limit for the bytes of a domain that is not ASCII.
const idna_max_domain = 16384

const idna_damp = 700
const idna_initial_bias = 72
const idna_max_int = i64(0x7fffffff)

// The kinds of the runs of idna_statuses, in the order of the generator.
enum IdnaKind as u8 {
	valid
	disallowed
	ignored
	sequence
	pairs
	text
}

// The bidirectional classes, in the order of ada.
enum IdnaDirection as u8 {
	unset
	bn
	cs
	es
	on
	en
	l
	r
	nsm
	al
	an
	et
	ws
	rlo
	lro
	pdf
	rle
	rli
	fsi
	pdi
	lri
	b
	s
	lre
}

// IdnaTables is the data of idna_data.v, decoded for the first domain that needs it.
struct IdnaTables {
mut:
	// Runs of code points of a kind: `run_text` is the first code point a sequence maps to, or
	// where the mapping of a text starts in `texts` (its length, then its code points).
	run_start []u32
	run_kind  []IdnaKind
	run_text  []u32
	texts     []u32

	directions      packed.Ranges
	combining_marks packed.Ranges
	inert           packed.Ranges
	viramas         packed.Ranges
	joining_right   packed.Ranges
	joining_left    packed.Ranges
	joining_dual    packed.Ranges
}

const idna_tables_data = &IdnaTables{}
const idna_tables_once = sync.new_once()

fn idna_tables() &IdnaTables {
	mut once := idna_tables_once
	once.do(idna_load_tables)
	return idna_tables_data
}

fn idna_load_tables() {
	unsafe {
		mut t := idna_tables_data
		t.load()
	}
}

fn (mut t IdnaTables) load() {
	mut r := packed.reader(idna_statuses)
	mut start := u32(0)
	mut last := i64(0)
	for _ in 0 .. r.int() {
		header := r.int()
		kind := unsafe { IdnaKind(u8(header % 6)) }
		n := u32(header / 6 + 1)
		t.run_start << start
		t.run_kind << kind
		if kind == .text {
			t.run_text << u32(t.texts.len)
			count := r.int()
			t.texts << u32(count)
			for _ in 0 .. count {
				last += r.signed()
				t.texts << u32(last)
			}
		} else if kind == .sequence {
			last += r.signed()
			t.run_text << u32(last)
		} else {
			t.run_text << 0
		}
		start += if kind == .pairs { 2 * n } else { n }
	}
	t.directions = packed.ranges(idna_directions, true)
	t.combining_marks = packed.ranges(idna_combining_marks, false)
	t.inert = packed.ranges(idna_inert, false)
	t.viramas = packed.ranges(idna_viramas, false)
	t.joining_right = packed.ranges(idna_joining_right, false)
	t.joining_left = packed.ranges(idna_joining_left, false)
	t.joining_dual = packed.ranges(idna_joining_dual, false)
}

fn (t &IdnaTables) direction(cp u32) IdnaDirection {
	i := t.directions.index(cp)
	return if i < 0 {
		IdnaDirection.unset
	} else {
		unsafe { IdnaDirection(t.directions.values[i]) }
	}
}

// mapping ports ada::idna::map: the mapping of each code point, none when one is not allowed.
fn (t &IdnaTables) mapping(input []u32) ?[]u32 {
	mut out := []u32{cap: input.len}
	for cp in input {
		if cp >= idna_limit {
			if cp >= 0xe0100 && cp <= 0xe01ef {
				continue
			}
			return none
		}
		// The last run that starts at the code point or before it.
		mut low := 0
		mut high := t.run_start.len - 1
		for low < high {
			mid := (low + high + 1) / 2
			if t.run_start[mid] <= cp {
				low = mid
			} else {
				high = mid - 1
			}
		}
		offset := cp - t.run_start[low]
		match t.run_kind[low] {
			.valid {
				out << cp
			}
			.disallowed {
				return none
			}
			.ignored {}
			.sequence {
				out << t.run_text[low] + offset
			}
			.pairs {
				out << if offset % 2 == 0 { cp + 1 } else { cp }
			}
			.text {
				at := int(t.run_text[low])
				out << t.texts[at + 1..at + 1 + int(t.texts[at])]
			}
		}
	}
	return out
}

// nfc is the normalization of ada, whose Unicode is older than the one of js_normalize: the code
// points that it does not know stay where they are, and nothing goes over them or composes with them.
fn (t &IdnaTables) nfc(points []u32) []u32 {
	mut out := []u32{cap: points.len}
	mut start := 0
	for i := 0; i <= points.len; i++ {
		if i < points.len && !t.inert.has(points[i]) {
			continue
		}
		if i > start {
			out << unicode_compose(unicode_decompose(points[start..i], false))
		}
		if i < points.len {
			out << points[i]
		}
		start = i + 1
	}
	return out
}

fn idna_is_ascii(points []u32) bool {
	return points.all(it < 0x80)
}

// idna_adapt is the bias adaptation of Punycode (RFC 3492, section 6.1).
fn idna_adapt(delta i64, count i64, first bool) i64 {
	mut d := if first { delta / idna_damp } else { delta / 2 }
	d += d / count
	mut k := i64(0)
	for d > (35 * 26) / 2 {
		d /= 35
		k += 36
	}
	return k + (36 * d) / (d + 38)
}

fn idna_threshold(k i64, bias i64) i64 {
	return if k <= bias {
		i64(1)
	} else if k >= bias + 26 {
		i64(26)
	} else {
		k - bias
	}
}

// idna_punycode_decode ports ada::idna::punycode_to_utf32, for the text of a label after `xn--`.
fn idna_punycode_decode(text string) ?[]u32 {
	mut out := []u32{cap: text.len}
	mut at := 0
	if hyphen := text.last_index('-') {
		for c in text[..hyphen] {
			out << u32(c)
		}
		at = hyphen + 1
	}
	mut n := i64(128)
	mut i := i64(0)
	mut bias := i64(idna_initial_bias)
	for at < text.len {
		old := i
		mut w := i64(1)
		for k := i64(36); true; k += 36 {
			if at >= text.len {
				return none
			}
			c := text[at]
			at++
			digit := if c >= `a` && c <= `z` {
				i64(c - `a`)
			} else if c >= `0` && c <= `9` {
				i64(c - `0`) + 26
			} else {
				return none
			}
			if digit > (idna_max_int - i) / w {
				return none
			}
			i += digit * w
			threshold := idna_threshold(k, bias)
			if digit < threshold {
				break
			}
			if w > idna_max_int / (36 - threshold) {
				return none
			}
			w *= 36 - threshold
		}
		count := i64(out.len + 1)
		bias = idna_adapt(i - old, count, old == 0)
		if i / count > idna_max_int - n {
			return none
		}
		n += i / count
		i %= count
		if n < 0x80 {
			return none
		}
		out.insert(int(i), u32(n))
		i++
	}
	// A label encoded twice (https://github.com/whatwg/url/issues/803).
	return if idna_has_ace_prefix(out) { none } else { out }
}

// idna_punycode_encode ports ada::idna::utf32_to_punycode, without the `xn--`.
fn idna_punycode_encode(label []u32) ?string {
	mut out := []u8{cap: label.len + 8}
	for cp in label {
		if cp < 0x80 {
			out << u8(cp)
		}
		if cp > 0x10ffff || (cp >= 0xd800 && cp < 0xe000) {
			return none
		}
	}
	basic := out.len
	mut handled := basic
	if basic > 0 {
		out << `-`
	}
	mut n := i64(128)
	mut d := i64(0)
	mut bias := i64(idna_initial_bias)
	for handled < label.len {
		mut m := i64(0x10ffff)
		for cp in label {
			if cp >= n && cp < m {
				m = cp
			}
		}
		if m - n > (idna_max_int - d) / (handled + 1) {
			return none
		}
		d += (m - n) * (handled + 1)
		n = m
		for cp in label {
			if cp < n {
				if d == idna_max_int {
					return none
				}
				d++
			}
			if cp == n {
				mut q := d
				for k := i64(36); true; k += 36 {
					threshold := idna_threshold(k, bias)
					if q < threshold {
						break
					}
					out << idna_punycode_digit(threshold + (q - threshold) % (36 - threshold))
					q = (q - threshold) / (36 - threshold)
				}
				out << idna_punycode_digit(q)
				bias = idna_adapt(d, i64(handled + 1), handled == basic)
				d = 0
				handled++
			}
		}
		d++
		n++
	}
	return out.bytestr()
}

fn idna_punycode_digit(digit i64) u8 {
	return if digit < 26 { u8(digit + 97) } else { u8(digit + 22) }
}

fn idna_has_ace_prefix(label []u32) bool {
	return label.len >= 4 && label[0] == `x` && label[1] == `n` && label[2] == `-`
		&& label[3] == `-`
}

// is_label_valid ports ada::idna::is_label_valid, for a label that is mapped and in NFC.
fn (t &IdnaTables) is_label_valid(label []u32) bool {
	if label.len == 0 {
		return true
	}
	if t.combining_marks.has(label[0]) {
		return false
	}
	// The ContextJ rules: the first joiner decides.
	for i, cp in label {
		if cp != 0x200c && cp != 0x200d {
			continue
		}
		if i > 0 && t.viramas.has(label[i - 1]) {
			return true
		}
		if cp == 0x200d || i == 0 || i + 1 >= label.len {
			return false
		}
		return label[..i].any(t.joining_left.has(it) || t.joining_dual.has(it))
			&& label[i + 1..].any(t.joining_right.has(it) || t.joining_dual.has(it))
	}
	// The bidi rule (RFC 5893, section 2), for a label with a character of the classes R, AL or AN.
	directions := label.map(t.direction(it))
	mut last := directions.len - 1
	for last >= 0 && directions[last] == .nsm {
		last--
	}
	if last < 0 {
		return false
	}
	if !directions.any(it in [.r, .al, .an]) {
		return true
	}
	if directions[0] == .l {
		return directions[..last + 1].all(it in [.l, .en, .es, .cs, .et, .on, .bn, .nsm])
			&& directions[last] in [.l, .en]
	}
	if directions[0] !in [.r, .al] {
		return false
	}
	used := directions[..last + 1]
	return !(used.contains(.en) && used.contains(.an))
		&& used.all(it in [.r, .al, .an, .en, .es, .cs, .et, .on, .bn, .nsm])
		&& directions[last] in [.r, .al, .an, .en]
}

// idna_to_ascii ports ada::idna::to_ascii: the domain in ASCII, none when it is not a valid one.
// A byte that is not UTF-8 is U+FFFD, which is not allowed.
fn idna_to_ascii(domain string) ?string {
	if domain.is_pure_ascii() {
		return domain.to_lower_ascii()
	}
	if domain.len > idna_max_domain {
		return none
	}
	t := idna_tables()
	mapped := t.nfc(t.mapping(wu_code_points(domain).map(u32(it)))?)
	mut out := []u8{cap: mapped.len + 8}
	mut start := 0
	for i := 0; i <= mapped.len; i++ {
		if i < mapped.len && mapped[i] != `.` {
			continue
		}
		label := mapped[start..i]
		start = i + 1
		if idna_has_ace_prefix(label) {
			if !idna_is_ascii(label) {
				return none
			}
			ascii := label.map(u8(it)).bytestr()
			decoded := idna_punycode_decode(ascii[4..])?
			again := t.mapping(decoded)?
			if idna_is_ascii(decoded) || again != decoded || t.nfc(decoded) != decoded
				|| !t.is_label_valid(decoded) {
				return none
			}
			out << ascii.bytes()
		} else if idna_is_ascii(label) {
			for cp in label {
				out << u8(cp)
			}
		} else {
			if !t.is_label_valid(label) {
				return none
			}
			out << 'xn--'.bytes()
			out << idna_punycode_encode(label)?.bytes()
		}
		if i < mapped.len {
			out << `.`
		}
	}
	return out.bytestr()
}
