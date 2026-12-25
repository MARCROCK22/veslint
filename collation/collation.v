module collation

import packed
import sync

// The order of strings of ICU's collators as Node's `a.localeCompare(b, locales)` and
// `Intl.Collator(locales)` give it (ICU 78.3, CLDR 48, Unicode 17): at its default strength (tertiary)
// and with ICU's normalization mode on (V8 turns it on). compare is that of the default locale (en-US,
// the same as the root collation): what eslint-plugin-perfectionist's alphabetical order (and
// natural-orderby, for what is not a number) and typescript-eslint's switch-exhaustiveness-check
// compare with. collator.v has the comparison, locales.v chooses the locale and its settings and
// tailoring.v reads its order; this file has the root and how a text is read.
//
// Strings are compared as ICU compares them (RuleBasedCollator::compare, CollationCompare::
// compareUpToQuaternary): each one becomes a list of collation elements, which are compared level
// by level. The code points are read as ICU's FCDUTF16CollationIterator reads them: as they
// are where the text passes the FCD check, the segments that fail it replaced by their NFD (so
// canonically equivalent strings are equal, but for the few mappings of FractionalUCA.txt that are
// not canonically closed, such as U+FDD1 U+AC00). Their elements are found as ICU's
// CollationIterator finds them: the longest contraction at each position, extended by the
// non-starters after it that are not blocked (discontiguous contractions), the prefix contexts
// (L·), the elements of each other code point from the table (Hangul syllables: those of their
// jamo), or the implicit one (Han characters in radical-stroke order, then the unassigned code
// points, lone surrogates included, by code point). table.v (tools/gen_collation_table.mjs) holds
// the data, read from ICU's FractionalUCA.txt, with the weights of ICU, which those of the tailorings
// go between.
//
// The strings are WTF-8, as veslint keeps JavaScript strings: a lone surrogate is a code point of
// its own (3 bytes, ED A0..BF xx). Two ASCII strings take a faster way (ascii_primary), which
// gives the same as the elements: their primary weights, then, at the tertiary level, the case
// (a lowercase letter or another character before an uppercase letter); ASCII has no secondary
// differences.

const ascii_primary = [
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(1),
	u8(2),
	u8(3),
	u8(4),
	u8(5),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(0),
	u8(6),
	u8(12),
	u8(16),
	u8(28),
	u8(38),
	u8(29),
	u8(27),
	u8(15),
	u8(17),
	u8(18),
	u8(24),
	u8(32),
	u8(9),
	u8(8),
	u8(14),
	u8(25),
	u8(39),
	u8(40),
	u8(41),
	u8(42),
	u8(43),
	u8(44),
	u8(45),
	u8(46),
	u8(47),
	u8(48),
	u8(11),
	u8(10),
	u8(33),
	u8(34),
	u8(35),
	u8(13),
	u8(23),
	u8(49),
	u8(50),
	u8(51),
	u8(52),
	u8(53),
	u8(54),
	u8(55),
	u8(56),
	u8(57),
	u8(58),
	u8(59),
	u8(60),
	u8(61),
	u8(62),
	u8(63),
	u8(64),
	u8(65),
	u8(66),
	u8(67),
	u8(68),
	u8(69),
	u8(70),
	u8(71),
	u8(72),
	u8(73),
	u8(74),
	u8(19),
	u8(26),
	u8(20),
	u8(31),
	u8(7),
	u8(30),
	u8(49),
	u8(50),
	u8(51),
	u8(52),
	u8(53),
	u8(54),
	u8(55),
	u8(56),
	u8(57),
	u8(58),
	u8(59),
	u8(60),
	u8(61),
	u8(62),
	u8(63),
	u8(64),
	u8(65),
	u8(66),
	u8(67),
	u8(68),
	u8(69),
	u8(70),
	u8(71),
	u8(72),
	u8(73),
	u8(74),
	u8(21),
	u8(36),
	u8(22),
	u8(37),
	u8(0),
]!

// compare is `Math.sign(a.localeCompare(b))` of Node (en-US): -1, 0 or 1.
pub fn compare(a string, b string) int {
	if a == b {
		return 0
	}
	if is_ascii(a) && is_ascii(b) {
		return compare_ascii(a, b)
	}
	return tables().root.compare_text(a, b)
}

fn is_ascii(s string) bool {
	for c in s {
		if c >= 0x80 {
			return false
		}
	}
	return true
}

fn compare_ascii(a string, b string) int {
	mut i := 0
	mut j := 0
	for {
		for i < a.len && ascii_primary[a[i]] == 0 {
			i++
		}
		for j < b.len && ascii_primary[b[j]] == 0 {
			j++
		}
		if i >= a.len || j >= b.len {
			break
		}
		pa := ascii_primary[a[i]]
		pb := ascii_primary[b[j]]
		if pa != pb {
			return if pa < pb { -1 } else { 1 }
		}
		i++
		j++
	}
	// One is a prefix of the other at the primary level: the shorter first.
	if i < a.len || j < b.len {
		return if i >= a.len { -1 } else { 1 }
	}
	// Tertiary: the case of each character with a weight, in order.
	i = 0
	j = 0
	for {
		for i < a.len && ascii_primary[a[i]] == 0 {
			i++
		}
		for j < b.len && ascii_primary[b[j]] == 0 {
			j++
		}
		if i >= a.len || j >= b.len {
			return 0
		}
		ua := a[i] >= `A` && a[i] <= `Z`
		ub := b[j] >= `A` && b[j] <= `Z`
		if ua != ub {
			return if ua { 1 } else { -1 }
		}
		i++
		j++
	}
	return 0
}

// code_points decodes a WTF-8 string into the code points of its UTF-16 string: a lone surrogate
// is one code point, and a lead surrogate followed by a trail one (each in 3 bytes) is the pair's
// code point. A byte that does not start a sequence is U+FFFD.
fn code_points(s string) []u32 {
	mut out := []u32{cap: s.len}
	mut i := 0
	for i < s.len {
		b := s[i]
		if b < 0x80 {
			out << u32(b)
			i++
			continue
		}
		mut n := 0
		mut cp := u32(0)
		if b & 0xe0 == 0xc0 {
			n = 1
			cp = b & 0x1f
		} else if b & 0xf0 == 0xe0 {
			n = 2
			cp = b & 0x0f
		} else if b & 0xf8 == 0xf0 {
			n = 3
			cp = b & 0x07
		} else {
			out << 0xfffd
			i++
			continue
		}
		if i + n >= s.len {
			out << 0xfffd
			i++
			continue
		}
		mut ok := true
		for k in 1 .. n + 1 {
			if s[i + k] & 0xc0 != 0x80 {
				ok = false
				break
			}
			cp = (cp << 6) | (s[i + k] & 0x3f)
		}
		if !ok {
			out << 0xfffd
			i++
			continue
		}
		i += n + 1
		if cp >= 0xdc00 && cp <= 0xdfff && out.len > 0 && out[out.len - 1] >= 0xd800
			&& out[out.len - 1] <= 0xdbff && i - 6 >= 0 && s[i - 6] == 0xed {
			out[out.len - 1] = 0x10000 + ((out[out.len - 1] - 0xd800) << 10) + (cp - 0xdc00)
			continue
		}
		out << cp
	}
	return out
}

// Tables is the data of table.v, decoded the first time a string that is not ASCII is compared.
struct Tables {
mut:
	palette   []u64
	primaries []u32
	// Canonical combining classes (ranks of the classes), by runs of code points.
	ccc_start []u32
	ccc_end   []u32
	ccc_rank  []u8
	// Canonical decompositions: nfd_data[nfd_index[k]..nfd_index[k + 1]] for nfd_keys[k].
	nfd_keys  []u32
	nfd_index []int
	nfd_data  []u32
	// Han characters: runs of code points that are one after the other in the radical-stroke order, and
	// the place of the first one of each.
	han_start []u32
	han_end   []u32
	han_place []int
	// Code points: runs; elements ces[run_ce[k]..run_ce[k] + run_count[k]] for each code point of
	// a run of kind 0; for kind 1, ces[run_ce[k]] has the place in primaries of the primary of the first
	// code point, and the others have those that follow.
	run_start []u32
	run_end   []u32
	run_kind  []u8
	run_ce    []int
	run_count []int
	ces       []u64
	// The code points with contexts: the ones after a prefix (the longest one first), then without one.
	contexts map[u32][]Context
	// The first UTF-16 units of the code points that are not first in a contraction, and those of the
	// non-starters that have two.
	unsafe_backward map[u32]bool
	// The order of the root.
	root Collator
}

// Context is what a code point has after a prefix: its elements alone, and those of the contractions
// that start with it.
struct Context {
	prefix []u32
	alone  []u64
	// The rest of the contractions, and whether one ends with a non-starter: discontiguous contractions
	// are possible.
	suffixes []Suffix
	trailing bool
}

struct Suffix {
	points   []u32
	elements []u64
}

const latin_limit = u32(0x180)

const tables_data = &Tables{}
const tables_once = sync.new_once()

fn tables() &Tables {
	mut once := tables_once
	once.do(load_tables)
	return tables_data
}

fn load_tables() {
	unsafe {
		mut t := tables_data
		t.load()
	}
}

// ElementReader reads a stream with collation elements.
struct ElementReader {
	packed.Reader
mut:
	place u64 // of the last primary read, in primaries
}

fn element_reader(data string) ElementReader {
	return ElementReader{
		Reader: packed.reader(data)
	}
}

// element reads a collation element (see writeElements of the generator), with the place of its primary
// when `place`.
fn (t &Tables) element(mut r ElementReader, place bool) u64 {
	a := r.num()
	mut primary := u64(0)
	if a & 1 == 1 {
		primary = t.han_primary(u32(a >> 1))
	} else {
		z := a >> 1
		if z & 1 == 0 {
			primary = r.place + (z >> 1)
		} else {
			primary = r.place - (z >> 1) - 1
		}
		r.place = primary
		if !place {
			primary = t.primaries[int(primary)]
		}
	}
	return (primary << primary_shift) | t.palette[r.int()]
}

fn (mut t Tables) load() {
	mut r := packed.reader(data_palette)
	for _ in 0 .. r.int() {
		t.palette << r.num()
	}
	r = packed.reader(data_primaries)
	mut weight := u32(0)
	t.primaries << weight
	for _ in 0 .. r.int() {
		difference := u32(r.num())
		for _ in 0 .. r.int() {
			weight += difference
			t.primaries << weight
		}
	}
	r = packed.reader(data_ccc)
	mut end := i64(-1)
	for _ in 0 .. r.int() {
		start := u32(end + 1 + i64(r.num()))
		last := start + u32(r.num())
		t.ccc_start << start
		t.ccc_end << last
		t.ccc_rank << u8(r.num())
		end = last
	}
	r = packed.reader(data_nfd)
	mut previous := i64(-1)
	for _ in 0 .. r.int() {
		cp := u32(previous + 1 + i64(r.num()))
		t.nfd_keys << cp
		t.nfd_index << t.nfd_data.len
		for _ in 0 .. r.int() {
			t.nfd_data << u32(r.num())
		}
		previous = cp
	}
	t.nfd_index << t.nfd_data.len
	r = packed.reader(data_han)
	end = -1
	mut group := i64(0)
	han_runs := r.int()
	t.han_start = []u32{cap: han_runs}
	t.han_end = []u32{cap: han_runs}
	mut groups := []int{cap: han_runs}
	mut sizes := []int{}
	for _ in 0 .. han_runs {
		start := u32(end + 1 + i64(r.num()))
		last := start + u32(r.num())
		group += r.signed()
		t.han_start << start
		t.han_end << last
		groups << int(group)
		for sizes.len <= int(group) {
			sizes << 0
		}
		sizes[int(group)] += int(last - start) + 1
		end = last
	}
	t.place_han(groups, sizes)
	mut e := element_reader(data_singles)
	end = -1
	runs := e.int()
	t.run_start = []u32{cap: runs}
	t.run_end = []u32{cap: runs}
	t.run_kind = []u8{cap: runs}
	t.run_ce = []int{cap: runs}
	t.run_count = []int{cap: runs}
	t.ces = []u64{cap: runs * 5 / 4}
	for _ in 0 .. runs {
		start := u32(end + 1 + i64(e.num()))
		h := e.num()
		last := start + u32(h >> 1)
		kind := u8(h & 1)
		count := if kind == 0 { e.int() } else { 1 }
		t.run_start << start
		t.run_end << last
		t.run_kind << kind
		t.run_ce << t.ces.len
		t.run_count << count
		for _ in 0 .. count {
			t.ces << t.element(mut e, kind == 1)
		}
		end = last
	}
	// The contractions, sorted: those of a code point are together.
	e = element_reader(data_contractions)
	mut first := u32(0)
	mut suffixes := []Suffix{}
	for _ in 0 .. e.int() {
		n := e.int()
		cp := u32(e.num())
		if cp != first {
			t.add_contractions(first, suffixes)
			first = cp
			suffixes = []
		}
		suffixes << Suffix{
			points:   read_points(mut e.Reader, n - 1)
			elements: t.read_elements(mut e)
		}
	}
	t.add_contractions(first, suffixes)
	e = element_reader(data_prefixes)
	mut prefixed := map[u32][]Context{}
	for _ in 0 .. e.int() {
		n := e.int()
		prefix := read_points(mut e.Reader, n)
		cp := u32(e.num())
		prefixed[cp] << Context{
			prefix: prefix
			alone:  t.read_elements(mut e)
		}
	}
	for cp, mut contexts in prefixed {
		contexts.sort(a.prefix.len > b.prefix.len)
		if cp in t.contexts {
			contexts << t.contexts[cp]
		} else {
			contexts << Context{
				alone: t.single(cp)
			}
		}
		t.contexts[cp] = contexts
	}
	for _, contexts in t.contexts {
		for context in contexts {
			for suffix in context.suffixes {
				for cp in suffix.points {
					t.unsafe_backward[first_unit(cp)] = true
				}
			}
		}
	}
	for k, start in t.ccc_start {
		for unit in first_unit(start) .. first_unit(t.ccc_end[k]) + 1 {
			if unit >= 0xd800 && unit <= 0xdbff {
				t.unsafe_backward[unit] = true
			}
		}
	}
	mut latin := []u64{cap: int(latin_limit)}
	for cp in u32(0) .. latin_limit {
		elements := t.single(cp)
		latin << if cp in t.contexts || elements.len > 1 {
			max_u64
		} else if elements.len == 1 {
			elements[0]
		} else {
			0
		}
	}
	t.root = Collator{
		latin: latin
	}
}

fn read_points(mut r packed.Reader, count int) []u32 {
	mut points := []u32{cap: count}
	for _ in 0 .. count {
		points << u32(r.num())
	}
	return points
}

// read_elements reads a number of elements, then each one.
fn (t &Tables) read_elements(mut r ElementReader) []u64 {
	count := r.int()
	mut elements := []u64{cap: count}
	for _ in 0 .. count {
		elements << t.element(mut r, false)
	}
	return elements
}

fn (mut t Tables) add_contractions(first u32, suffixes []Suffix) {
	if suffixes.len > 0 {
		t.contexts[first] = [t.with_suffixes([], t.single(first), suffixes)]
	}
}

// with_suffixes is the context of a prefix.
fn (t &Tables) with_suffixes(prefix []u32, alone []u64, suffixes []Suffix) Context {
	return Context{
		prefix:   prefix
		alone:    alone
		suffixes: suffixes
		trailing: suffixes.any(t.lccc(it.points.last()) != 0)
	}
}

// find_run is the index of the run of starts/ends that holds cp, or -1.
fn find_run(starts []u32, ends []u32, cp u32) int {
	mut low := 0
	mut high := starts.len - 1
	for low <= high {
		mid := (low + high) / 2
		if cp < starts[mid] {
			high = mid - 1
		} else if cp > ends[mid] {
			low = mid + 1
		} else {
			return mid
		}
	}
	return -1
}

// ccc is the rank of the canonical combining class of a code point (0 for a starter).
fn (t &Tables) ccc(cp u32) u8 {
	if cp < 0x300 {
		return 0
	}
	k := find_run(t.ccc_start, t.ccc_end, cp)
	return if k >= 0 { t.ccc_rank[k] } else { 0 }
}

// place_han sets the place of each run of Han characters: the groups of the radical-stroke order (of
// the sizes given), and in each group the UCA's implicit order (the core ideographs, then the others, by
// code point).
fn (mut t Tables) place_han(groups []int, sizes []int) {
	mut next := []int{len: sizes.len}
	for i in 1 .. sizes.len {
		next[i] = next[i - 1] + sizes[i - 1]
	}
	t.han_place = []int{len: groups.len}
	for core in [true, false] {
		for k, group in groups {
			start := t.han_start[k]
			if core == ((start >= 0x4e00 && start <= 0x9fff) || (start >= 0xf900 && start <= 0xfaff)) {
				t.han_place[k] = next[group]
				next[group] += int(t.han_end[k] - start) + 1
			}
		}
	}
}

// han_primary is the primary of a Han character (Collation::incThreeBytePrimaryByOffset): every second
// weight of three bytes, by its place.
fn (t &Tables) han_primary(cp u32) u64 {
	k := find_run(t.han_start, t.han_end, cp)
	offset := (u32(t.han_place[k]) + cp - t.han_start[k]) * 2
	third := offset / 254
	return u64(((han_lead_byte + third / 254) << 24) | ((third % 254 + 2) << 16) | ((offset % 254 + 2) << 8))
}

// unassigned_primary is Collation::unassignedPrimaryFromCodePoint, of the code points without a mapping
// (lone surrogates too): by code point, after the first unassigned primary.
fn unassigned_primary(cp u32) u64 {
	c := cp + 1
	third := c / 18
	return u64((u32(0xfe) << 24) | ((third / 254 % 251 + 4) << 16) | ((third % 254 + 2) << 8) | (c % 18 * 14 +
		2))
}

// run_element is the element of a code point of a run of kind 1.
fn (t &Tables) run_element(k int, cp u32) u64 {
	first := t.ces[t.run_ce[k]]
	place := int(first >> primary_shift) + int(cp - t.run_start[k])
	return (u64(t.primaries[place]) << primary_shift) | (first & 0xffffffff)
}

const hangul_s_base = u32(0xac00)
const hangul_l_base = u32(0x1100)
const hangul_v_base = u32(0x1161)
const hangul_t_base = u32(0x11a7)
const hangul_t_count = u32(28)
const hangul_n_count = u32(21 * 28)
const hangul_s_count = u32(19 * 21 * 28)

// decomposition is the index of the canonical decomposition of a code point in nfd_keys, or -1.
fn (t &Tables) decomposition(cp u32) int {
	mut low := 0
	mut high := t.nfd_keys.len - 1
	for low <= high {
		mid := (low + high) / 2
		if t.nfd_keys[mid] < cp {
			low = mid + 1
		} else if t.nfd_keys[mid] > cp {
			high = mid - 1
		} else {
			return mid
		}
	}
	return -1
}

// nfd is the canonical decomposition of a string (UAX #15): each code point decomposed, then the
// marks of each run put in the order of their classes (a stable sort).
fn (t &Tables) nfd(cps []u32) []u32 {
	mut out := []u32{cap: cps.len + 4}
	for cp in cps {
		if cp >= hangul_s_base && cp < hangul_s_base + hangul_s_count {
			index := cp - hangul_s_base
			out << hangul_l_base + index / hangul_n_count
			out << hangul_v_base + (index % hangul_n_count) / hangul_t_count
			if index % hangul_t_count != 0 {
				out << hangul_t_base + index % hangul_t_count
			}
			continue
		}
		if cp >= 0xc0 {
			k := t.decomposition(cp)
			if k >= 0 {
				out << t.nfd_data[t.nfd_index[k]..t.nfd_index[k + 1]]
				continue
			}
		}
		out << cp
	}
	for i in 1 .. out.len {
		c := t.ccc(out[i])
		if c == 0 {
			continue
		}
		mut j := i
		for j > 0 && t.ccc(out[j - 1]) > c {
			out[j - 1], out[j] = out[j], out[j - 1]
			j--
		}
	}
	return out
}

// lccc and tccc are the canonical combining classes (ranks) of the first and of the last code
// point of the canonical decomposition of a code point (its FCD16 value).
fn (t &Tables) lccc(cp u32) u8 {
	// Below U+0300, the decompositions start with a letter.
	if cp < 0x300 || (cp >= hangul_s_base && cp < hangul_s_base + hangul_s_count) {
		return 0
	}
	k := t.decomposition(cp)
	return t.ccc(if k >= 0 { t.nfd_data[t.nfd_index[k]] } else { cp })
}

fn (t &Tables) tccc(cp u32) u8 {
	if cp < 0xc0 || (cp >= hangul_s_base && cp < hangul_s_base + hangul_s_count) {
		return 0
	}
	k := t.decomposition(cp)
	return t.ccc(if k >= 0 { t.nfd_data[t.nfd_index[k + 1] - 1] } else { cp })
}

// is_tibetan_composite_vowel: U+0F73, U+0F75 and U+0F81, which always fail ICU's FCD check.
@[inline]
fn is_tibetan_composite_vowel(cp u32) bool {
	return cp == 0xf73 || cp == 0xf75 || cp == 0xf81
}

// fcd gives the code points of a string as FCDUTF16CollationIterator reads them forward: where a
// code point with a trailing class is followed by one with a leading class (or is a Tibetan
// composite vowel), the segment from it (nextSegment) is read as it is if it passes the FCD check
// (each leading class not below the trailing class before it) up to the next FCD boundary;
// otherwise the segment up to the end of the run of code points with a leading class after the
// one that failed is replaced by its NFD.
fn (t &Tables) fcd(cps []u32) []u32 {
	mut out := []u32{cap: cps.len + 4}
	mut i := 0
	for i < cps.len {
		c := cps[i]
		if (!is_tibetan_composite_vowel(c) && (i + 1 >= cps.len || t.lccc(cps[i + 1]) == 0))
			|| t.tccc(c) == 0 {
			out << c
			i++
			continue
		}
		mut prev_cc := u8(0)
		mut j := i
		for {
			lead := t.lccc(cps[j])
			if lead == 0 && j != i {
				out << cps[i..j]
				i = j
				break
			}
			if lead != 0 && (prev_cc > lead || is_tibetan_composite_vowel(cps[j])) {
				mut q := j + 1
				for q < cps.len && t.lccc(cps[q]) != 0 {
					q++
				}
				out << t.nfd(cps[i..q])
				i = q
				break
			}
			prev_cc = t.tccc(cps[j])
			j++
			if j == cps.len || prev_cc == 0 {
				out << cps[i..j]
				i = j
				break
			}
		}
	}
	return out
}

// single is the elements of a code point alone, without its contexts.
fn (t &Tables) single(cp u32) []u64 {
	k := find_run(t.run_start, t.run_end, cp)
	if k >= 0 {
		return if t.run_kind[k] == 1 {
			[t.run_element(k, cp)]
		} else {
			t.ces[t.run_ce[k]..t.run_ce[k] + t.run_count[k]]
		}
	}
	primary := if find_run(t.han_start, t.han_end, cp) >= 0 {
		t.han_primary(cp)
	} else {
		unassigned_primary(cp)
	}
	return [(primary << primary_shift) | common_st]
}

// find is the suffix of a contraction that is `points` (its index or -1), and whether a longer one
// starts with them.
fn (c &Context) find(points []u32) (int, bool) {
	mut found := -1
	mut longer := false
	for i, suffix in c.suffixes {
		if suffix.points.len < points.len || suffix.points[..points.len] != points {
			continue
		}
		if suffix.points.len == points.len {
			found = i
		} else {
			longer = true
		}
	}
	return found, longer
}
