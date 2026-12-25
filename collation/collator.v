module collation

// The comparison of ICU's collators, with the order of a locale (tailoring.v) and its settings.

// A collation element is a u64, as in ICU: 32 bits of the primary weight, 16 of the secondary one and
// 16 of the tertiary one, whose two highest bits are those of the case.
const primary_shift = 32

const tertiary_mask = u64(0x3f3f)
const case_and_tertiary_mask = u64(0xff3f)

// The end of a string (Collation::NO_CE): below any weight and above the lack of one at each level.
const no_element = u64(0x0000000101000100)
const no_primary = u64(1)
const no_weight = u64(0x0100)

const merge_separator_primary = u64(0x02000000)
// The highest primary of what `alternate=shifted` ignores: the punctuation.
const variable_top = u64(0x0bffffff)
const numeric_primary = u64(0x10000000)

enum CaseFirst {
	off
	lower
	upper
}

// Collator compares strings as Intl.Collator of one locale does.
@[heap]
pub struct Collator {
	// The order of the locale, nil for the one of the root.
	tailoring          &Tailoring = unsafe { nil }
	numeric            bool
	case_first         CaseFirst
	backward_secondary bool
	shifted            bool
	// Two ASCII strings compare as in the root.
	plain_ascii bool = true
	// The order of the root with no setting: `compare`.
	is_root bool
	// The element of each code point below latin_limit that has one alone, max_u64 for the others.
	latin []u64
pub:
	// The message of the RangeError that V8 throws instead, when a locale is not a language tag.
	range_error string
}

// compare is `Math.sign(a.localeCompare(b, locales))`, or that of Intl.Collator's compare: -1, 0 or 1.
pub fn (c &Collator) compare(a string, b string) int {
	if c.is_root {
		return compare(a, b)
	}
	if a == b {
		return 0
	}
	if c.plain_ascii && is_ascii(a) && is_ascii(b) {
		return compare_ascii(a, b)
	}
	return c.compare_text(a, b)
}

fn (c &Collator) compare_text(a string, b string) int {
	t := tables()
	left := code_points(a)
	right := code_points(b)
	// ICU compares from where the strings differ on, which shows in some orders: with the weights of the
	// accents from the end, with the digits that are not of the prefix, and where what is ignored after a
	// variable character starts there.
	from := c.equal_prefix(left, right)
	if c.hides_a_mark(left, from) || c.hides_a_mark(right, from) {
		if result := c.compare_fast_latin(left, right, from) {
			return result
		}
	}
	mut ca := left[..from].clone()
	ca << t.fcd(left[from..])
	mut cb := right[..from].clone()
	cb << t.fcd(right[from..])
	return c.compare_elements(c.elements(mut ca, from), c.elements(mut cb, from))
}

// equal_prefix is how many code points the strings have equal before the first one that is compared
// (RuleBasedCollator::doCompare): up to the start of a contraction or of a sequence that is put in order.
// ICU counts UTF-16 units: the second one of a pair is always unsafe, so it never starts there.
fn (c &Collator) equal_prefix(a []u32, b []u32) int {
	mut n := 0
	for n < a.len && n < b.len && a[n] == b[n] {
		n++
	}
	if n > 0 && ((n < a.len && c.is_unsafe_backward(a[n]))
		|| (n < b.len && c.is_unsafe_backward(b[n]))) {
		n--
		for n > 0 && c.is_unsafe_backward(a[n]) {
			n--
		}
	}
	return n
}

// is_unsafe_backward ports CollationData::isUnsafeBackward for the first UTF-16 unit of a code point: its
// elements may depend on the ones before it.
fn (c &Collator) is_unsafe_backward(cp u32) bool {
	t := tables()
	unit := first_unit(cp)
	if (unit >= 0xdc00 && unit <= 0xdfff) || unit in t.unsafe_backward
		|| (!isnil(c.tailoring) && unit in c.tailoring.unsafe_backward) {
		return true
	}
	if cp >= 0x10000 {
		return false
	}
	if t.lccc(cp) != 0 {
		return true
	}
	if !c.numeric {
		return false
	}
	if cp < 0x660 {
		return cp >= `0` && cp <= `9`
	}
	// The digits that a locale does not map are not digits for ICU here.
	return if isnil(c.tailoring) || c.tailoring.cps.len == 0 {
		digit_value(cp) >= 0
	} else {
		c.tailoring.digits.any(cp >= it && cp < it + 10)
	}
}

// first_unit is the first UTF-16 unit of a code point.
@[inline]
fn first_unit(cp u32) u32 {
	return if cp >= 0x10000 { 0xd800 + ((cp - 0x10000) >> 10) } else { cp }
}

// The characters of ICU's table for Latin (CollationFastLatin): up to latin_limit, and these ones.
const fast_punctuation_start = u32(0x2000)
const fast_punctuation_end = u32(0x203f)

// hides_a_mark tells whether a precomposed Latin letter has a mark after it: put in order, the mark may go
// before the one of the letter and make a letter of the locale with its base (`ć` and a cedilla, in Turkish).
fn (c &Collator) hides_a_mark(cps []u32, from int) bool {
	for i in from + 1 .. cps.len {
		if cps[i] >= 0x300 && cps[i - 1] >= 0xc0 && cps[i - 1] < latin_limit
			&& tables().lccc(cps[i]) != 0 && tables().tccc(cps[i - 1]) != 0 {
			return true
		}
	}
	return false
}

// compare_fast_latin ports the primary level of CollationFastLatin::compareUTF16, which ICU tries first when
// both texts go on with a Latin letter: the first primary that is not the same decides, before the marks that
// follow are seen. None when it gets to a character that is not in its table, a mark among them: the texts
// are compared with all their elements.
fn (c &Collator) compare_fast_latin(a []u32, b []u32, from int) ?int {
	if (from < a.len && a[from] >= latin_limit) || (from < b.len && b[from] >= latin_limit) {
		return none
	}
	mut i := from
	mut j := from
	mut left := []u64{}
	mut right := []u64{}
	for {
		for left.len == 0 && i < a.len {
			left, i = c.fast_primaries(a, i)?
		}
		for right.len == 0 && j < b.len {
			right, j = c.fast_primaries(b, j)?
		}
		if left.len == 0 && right.len == 0 {
			return none
		}
		first := if left.len > 0 { left[0] } else { 0 }
		second := if right.len > 0 { right[0] } else { 0 }
		if first != second {
			return if first < second { -1 } else { 1 }
		}
		left.delete(0)
		right.delete(0)
	}
	return none
}

// fast_primaries is the primaries of what a text has at a place that ICU's table for Latin holds, and where
// the text goes on (CollationFastLatin::nextPair).
fn (c &Collator) fast_primaries(cps []u32, at int) ?([]u64, int) {
	cp := cps[at]
	next := at + 1
	if cp == 0xfffe {
		return [merge_separator_primary], next
	}
	if cp == 0xffff {
		return [max_u64], next
	}
	if !is_fast_latin(cp) || (c.numeric && cp >= `0` && cp <= `9`) {
		return none
	}
	t := tables()
	k := if isnil(c.tailoring) { -1 } else { c.tailoring.find(cp) }
	if k >= 0 && c.tailoring.at[k] >= 0 {
		return c.fast_mapping([c.tailoring.elements[c.tailoring.at[k]]])?, next
	}
	if k < 0 && cp !in t.contexts {
		return c.fast_mapping(t.single(cp))?, next
	}
	contexts := if k >= 0 { c.tailoring.contexts[-c.tailoring.at[k] - 1] } else { t.contexts[cp] }
	if contexts.len != 1 || contexts[0].prefix.len > 0 {
		return none
	}
	if next < cps.len && contexts[0].suffixes.len > 0 && cps[next] !in [u32(0xfffe), 0xffff] {
		if !is_fast_latin(cps[next]) {
			return none
		}
		suffixes := contexts[0].suffixes.filter(it.points[0] == cps[next])
		if suffixes.len > 0 {
			if suffixes.len > 1 || suffixes[0].points.len > 1 {
				return none
			}
			return c.fast_mapping(suffixes[0].elements)?, next + 1
		}
	}
	return c.fast_mapping(contexts[0].alone)?, next
}

@[inline]
fn is_fast_latin(cp u32) bool {
	return cp < latin_limit || (cp >= fast_punctuation_start && cp <= fast_punctuation_end)
}

// fast_mapping is the primaries of the elements that ICU's table for Latin can have
// (CollationFastLatinBuilder::getCEsFromCE32), without those that `alternate=shifted` ignores.
fn (c &Collator) fast_mapping(elements []u64) ?[]u64 {
	used := elements.filter(it != 0)
	if used.len == 0 {
		return []u64{}
	}
	if used.len > 2 || used[0] >> primary_shift == 0 {
		return none
	}
	mut primaries := []u64{cap: 2}
	for element in used {
		primary := element >> primary_shift
		if primary == 0 {
			// The accent of a letter.
			if primaries[0] < numeric_primary || (element >> 16) & 0xffff == 0 {
				return none
			}
			continue
		}
		// The table ends with the Latin letters.
		if primary >= tables().single(0x3b1)[0] >> primary_shift {
			return none
		}
		if primary < numeric_primary && (element & 0xffffc000) != (common_st & 0xffffc000) {
			return none
		}
		primaries << primary
	}
	if primaries.len == 2 && (primaries[0] < numeric_primary) != (primaries[1] < numeric_primary) {
		return none
	}
	return if c.shifted && primaries[0] <= variable_top { []u64{} } else { primaries }
}

// elements are the collation elements of the code points of a string (fcd) from one on, as ICU's
// CollationIterator gives them, and no_element: at each position the longest contraction (UCA S2.1),
// extended by each non-starter after it that is not blocked and makes a longer contraction
// (S2.1.1–S2.1.3: such a mark is removed, the marks skipped stay, in order, after the contraction).
fn (c &Collator) elements(mut cps []u32, from int) []u64 {
	mut out := []u64{cap: cps.len + 4}
	mut i := from
	for i < cps.len {
		if cps[i] < latin_limit && c.latin[cps[i]] != max_u64 {
			out << c.latin[cps[i]]
			i++
			continue
		}
		i = c.append_point(mut cps, i, i + 1, cps[i], mut out)
	}
	out << no_element
	return out
}

// append_point appends the elements of `cp`, what the text has from `start` to `after`, and gives where the
// text goes on: farther than `after` when a contraction starts there.
fn (c &Collator) append_point(mut cps []u32, start int, after int, cp u32, mut out []u64) int {
	if c.numeric {
		value := digit_value(cp)
		if value >= 0 {
			return append_number(cps, after, value, mut out)
		}
	}
	if !isnil(c.tailoring) {
		k := c.tailoring.find(cp)
		if k >= 0 {
			at := c.tailoring.at[k]
			if at >= 0 {
				out << c.tailoring.elements[at]
				return after
			}
			return append_contexts(c.tailoring.contexts[-at - 1], mut cps, start, after, mut out)
		}
	}
	t := tables()
	if cp >= hangul_s_base && cp < hangul_s_base + hangul_s_count {
		// A Hangul syllable: the elements of its jamo (Collation::HANGUL_TAG).
		mut end := after
		for jamo in t.nfd([cp]) {
			end = c.append_point(mut cps, start, end, jamo, mut out)
		}
		return end
	}
	if cp in t.contexts {
		return append_contexts(t.contexts[cp], mut cps, start, after, mut out)
	}
	out << t.single(cp)
	return after
}

// append_contexts appends the elements of a code point with contexts, what the text has from `start` to
// `after`, and gives where the text goes on.
fn append_contexts(contexts []Context, mut cps []u32, start int, after int, mut out []u64) int {
	mut k := 0
	for contexts[k].prefix.len > start || cps[start - contexts[k].prefix.len..start] != contexts[k].prefix {
		k++
	}
	context := contexts[k]
	// The longest contiguous match S.
	mut suffix := []u32{}
	mut best := -1
	mut best_len := 0
	if context.suffixes.len > 0 {
		for j in after .. cps.len {
			suffix << cps[j]
			found, longer := context.find(suffix)
			if found >= 0 {
				best = found
				best_len = suffix.len
			}
			if !longer {
				break
			}
		}
	}
	end := after + best_len
	// Discontiguous: the non-starters after S, from the one after the first that follows S
	// (which did not match), while they are not starters; a code point is a non-starter by
	// its leading class, and blocks those after it by its trailing class (FCD16, as ICU).
	mut matched := []int{}
	if context.trailing && end + 1 < cps.len {
		t := tables()
		if t.lccc(cps[end]) != 0 && t.lccc(cps[end + 1]) != 0 {
			mut s := cps[after..end].clone()
			mut prev_cc := t.tccc(cps[end])
			for m in end + 1 .. cps.len {
				cc := t.lccc(cps[m])
				if cc == 0 {
					break
				}
				if prev_cc < cc {
					s << cps[m]
					found, longer := context.find(s)
					if found >= 0 {
						best = found
						matched << m
						if !longer {
							break
						}
						continue
					}
					s.delete_last()
				}
				prev_cc = t.tccc(cps[m])
			}
		}
	}
	if best >= 0 {
		out << context.suffixes[best].elements
	} else {
		out << context.alone
	}
	for m := matched.len - 1; m >= 0; m-- {
		cps.delete(matched[m])
	}
	return end
}

// digit_value is the value of a digit of any script, or -1.
fn digit_value(cp u32) int {
	if cp < 0x80 {
		return if cp >= `0` && cp <= `9` { int(cp - `0`) } else { -1 }
	}
	starts := tailorings().digit_starts
	mut low := 0
	mut high := starts.len - 1
	for low <= high {
		mid := (low + high) / 2
		if cp < starts[mid] {
			high = mid - 1
		} else if cp > starts[mid] + 9 {
			low = mid + 1
		} else {
			return int(cp - starts[mid])
		}
	}
	return -1
}

// append_number ports CollationIterator::appendNumericCEs: the elements of the number that starts with the
// digit `first`, which the text before `after` has. It gives where the number ends.
fn append_number(cps []u32, after int, first int, mut out []u64) int {
	mut digits := [first]
	mut end := after
	for end < cps.len {
		value := digit_value(cps[end])
		if value < 0 {
			break
		}
		digits << value
		end++
	}
	mut pos := 0
	for {
		// Leading zeros do not count.
		for pos < digits.len - 1 && digits[pos] == 0 {
			pos++
		}
		// The elements of at most 254 digits at a time.
		segment := if digits.len - pos > 254 { 254 } else { digits.len - pos }
		append_number_segment(digits[pos..pos + segment], mut out)
		pos += segment
		if pos >= digits.len {
			break
		}
	}
	return end
}

// append_number_segment ports CollationIterator::appendNumericSegmentCEs.
fn append_number_segment(digits []int, mut out []u64) {
	if digits.len <= 7 {
		mut value := u64(0)
		for digit in digits {
			value = value * 10 + u64(digit)
		}
		// The second byte of the primary: 2 to 75 for the numbers of two bytes, 76 to 115 for those of
		// three and 116 to 131 for those of four.
		if value < 74 {
			out << number_element(numeric_primary | ((2 + value) << 16))
			return
		}
		value -= 74
		if value < 40 * 254 {
			out << number_element(numeric_primary | ((76 + value / 254) << 16) | ((2 + value % 254) << 8))
			return
		}
		value -= 40 * 254
		if value < 16 * 254 * 254 {
			out << number_element(numeric_primary | ((116 + value / (254 * 254)) << 16) | ((2 +
				value / 254 % 254) << 8) | (2 + value % 254))
			return
		}
	}
	// The second byte says how many pairs of digits there are, 132 for four; then a byte for each pair, but
	// for the last ones that are 00, one less in the last one.
	mut length := digits.len
	mut primary := numeric_primary | (u64(132 - 4 + (length + 1) / 2) << 16)
	for digits[length - 1] == 0 && digits[length - 2] == 0 {
		length -= 2
	}
	mut pos := 1
	mut pair := u64(digits[0])
	if length % 2 == 0 {
		pair = pair * 10 + u64(digits[1])
		pos = 2
	}
	pair = 11 + 2 * pair
	mut shift := 8
	for pos < length {
		if shift == 0 {
			// Every three pairs, another element that starts with the lead byte of the numbers.
			out << number_element(primary | pair)
			primary = numeric_primary
			shift = 16
		} else {
			primary |= pair << shift
			shift -= 8
		}
		pair = u64(11 + 2 * (digits[pos] * 10 + digits[pos + 1]))
		pos += 2
	}
	out << number_element(primary | ((pair - 1) << shift))
}

@[inline]
fn number_element(primary u64) u64 {
	return (primary << primary_shift) | common_st
}

// compare_elements ports CollationCompare::compareUpToQuaternary at the tertiary strength: the primary
// weights that are not 0, then the secondary ones, then the tertiary ones.
fn (c &Collator) compare_elements(a_elements []u64, b_elements []u64) int {
	mut a := unsafe { a_elements }
	mut b := unsafe { b_elements }
	if c.shifted {
		a = without_variable(a_elements)
		b = without_variable(b_elements)
	}
	mut i := 0
	mut j := 0
	for {
		for a[i] >> primary_shift == 0 {
			i++
		}
		for b[j] >> primary_shift == 0 {
			j++
		}
		pa := a[i] >> primary_shift
		pb := b[j] >> primary_shift
		if pa != pb {
			return if c.reorder(pa) < c.reorder(pb) { -1 } else { 1 }
		}
		if pa == no_primary {
			break
		}
		i++
		j++
	}
	if c.backward_secondary {
		order := compare_backward_secondary(a, b)
		if order != 0 {
			return order
		}
	} else {
		i = 0
		j = 0
		for {
			for (a[i] >> 16) & 0xffff == 0 {
				i++
			}
			for (b[j] >> 16) & 0xffff == 0 {
				j++
			}
			sa := (a[i] >> 16) & 0xffff
			sb := (b[j] >> 16) & 0xffff
			if sa != sb {
				return if sa < sb { -1 } else { 1 }
			}
			if sa == no_weight {
				break
			}
			i++
			j++
		}
	}
	mask := if c.case_first == .off { tertiary_mask } else { case_and_tertiary_mask }
	i = 0
	j = 0
	for {
		for a[i] & mask == 0 {
			i++
		}
		for b[j] & mask == 0 {
			j++
		}
		mut ta := a[i] & mask
		mut tb := b[j] & mask
		if ta != tb {
			if c.case_first == .upper {
				ta = upper_first(ta, a[i])
				tb = upper_first(tb, b[j])
			}
			return if ta < tb { -1 } else { 1 }
		}
		if ta == no_weight {
			return 0
		}
		i++
		j++
	}
	return 0
}

// upper_first is a tertiary weight for an order with the uppercase letters first.
fn upper_first(weight u64, element u64) u64 {
	if weight <= no_weight {
		return weight
	}
	// The one of an element of the tertiary level alone stays above those of the others.
	return if element & 0xffffffff > 0xffff { weight ^ 0xc000 } else { weight + 0x4000 }
}

// without_variable leaves out what `alternate=shifted` ignores: the elements of the punctuation, and those
// without a primary after them.
fn without_variable(elements []u64) []u64 {
	mut out := []u64{cap: elements.len}
	mut after_variable := false
	for element in elements {
		primary := element >> primary_shift
		if primary > merge_separator_primary && primary <= variable_top {
			after_variable = true
		} else if primary != 0 || !after_variable {
			after_variable = false
			out << element
		}
	}
	return out
}

// compare_backward_secondary compares the secondary weights from the end to the start, in each segment
// between merge separators.
fn compare_backward_secondary(a []u64, b []u64) int {
	mut a_start := 0
	mut b_start := 0
	for {
		a_limit := segment_end(a, a_start)
		b_limit := segment_end(b, b_start)
		mut i := a_limit
		mut j := b_limit
		for {
			mut sa := u64(0)
			for sa == 0 && i > a_start {
				i--
				sa = (a[i] >> 16) & 0xffff
			}
			mut sb := u64(0)
			for sb == 0 && j > b_start {
				j--
				sb = (b[j] >> 16) & 0xffff
			}
			if sa != sb {
				return if sa < sb { -1 } else { 1 }
			}
			if sa == 0 {
				break
			}
		}
		if a[a_limit] >> primary_shift == no_primary {
			return 0
		}
		a_start = a_limit + 1
		b_start = b_limit + 1
	}
	return 0
}

// segment_end is the place of the merge separator or of the end after `start`.
fn segment_end(elements []u64, start int) int {
	mut i := start
	for {
		primary := elements[i] >> primary_shift
		if primary != 0 && primary <= merge_separator_primary {
			return i
		}
		i++
	}
	return i
}

// reorder is a primary in the order of the scripts of the locale.
@[inline]
fn (c &Collator) reorder(primary u64) u64 {
	return if isnil(c.tailoring) { primary } else { c.tailoring.reorder(primary) }
}
