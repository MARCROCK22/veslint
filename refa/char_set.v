// Port of the parts of refa 0.12.1 that the rules of eslint-plugin-regexp 3.3.3 reach (directly, and
// through regexp-ast-analysis and scslre): character sets and the sets of strings of the `v` flag,
// its regular expression AST with JS.Parser and JS.toLiteral, the transformers, and NFA and DFA.
// The functions that throw in refa return an error here, with the same message.
module refa

// The largest character without and with Unicode mode.
pub const max_utf16 = 0xffff
pub const max_unicode = 0x10ffff

pub struct CharRange {
pub:
	min int
	max int
}

// CharSet is an immutable set of characters between 0 and `maximum`: sorted ranges that neither
// overlap nor touch.
@[heap]
pub struct CharSet {
pub:
	maximum int
	ranges  []CharRange
}

pub fn empty_set(maximum int) &CharSet {
	return &CharSet{
		maximum: maximum
	}
}

pub fn all_set(maximum int) &CharSet {
	return &CharSet{
		maximum: maximum
		ranges:  [CharRange{0, maximum}]
	}
}

// set_of_chars is CharSet.fromCharacters: the characters are sorted.
pub fn set_of_chars(maximum int, chars []int) &CharSet {
	mut ranges := []CharRange{}
	for c in chars {
		if ranges.len > 0 && c <= ranges[ranges.len - 1].max + 1 {
			ranges[ranges.len - 1] = CharRange{ranges[ranges.len - 1].min, c}
		} else {
			ranges << CharRange{c, c}
		}
	}
	return &CharSet{
		maximum: maximum
		ranges:  ranges
	}
}

pub fn set_of_range(maximum int, range CharRange) &CharSet {
	return &CharSet{
		maximum: maximum
		ranges:  [range]
	}
}

pub fn (s &CharSet) is_empty() bool {
	return s.ranges.len == 0
}

pub fn (s &CharSet) is_all() bool {
	return s.ranges.len == 1 && s.ranges[0].min == 0 && s.ranges[0].max == s.maximum
}

pub fn (s &CharSet) size() int {
	mut size := 0
	for r in s.ranges {
		size += r.max - r.min + 1
	}
	return size
}

pub fn (s &CharSet) equals(other &CharSet) bool {
	if voidptr(s) == voidptr(other) {
		return true
	}
	return s.maximum == other.maximum && same_ranges(s.ranges, other.ranges)
}

fn same_ranges(a []CharRange, b []CharRange) bool {
	if a.len != b.len {
		return false
	}
	for i, r in a {
		if r.min != b[i].min || r.max != b[i].max {
			return false
		}
	}
	return true
}

// compare orders sets as CharSet.compare.
pub fn (s &CharSet) compare(other &CharSet) int {
	if s.maximum != other.maximum {
		return s.maximum - other.maximum
	}
	if s.ranges.len == 0 {
		return if other.ranges.len == 0 { 0 } else { -1 }
	}
	if other.ranges.len == 0 {
		return 1
	}
	if s.ranges[0].min != other.ranges[0].min {
		return s.ranges[0].min - other.ranges[0].min
	}
	if s.ranges.len != other.ranges.len {
		return s.ranges.len - other.ranges.len
	}
	for i, r in s.ranges {
		o := other.ranges[i]
		if r.min != o.min {
			return r.min - o.min
		}
		if r.max != o.max {
			return r.max - o.max
		}
	}
	return 0
}

pub fn (s &CharSet) resize(maximum int) &CharSet {
	if maximum == s.maximum {
		return s
	}
	if maximum > s.maximum || s.ranges.len == 0 || s.ranges[s.ranges.len - 1].max <= maximum {
		return &CharSet{
			maximum: maximum
			ranges:  s.ranges
		}
	}
	return &CharSet{
		maximum: maximum
		ranges:  intersect_ranges(s.ranges, [CharRange{0, maximum}])
	}
}

pub fn (s &CharSet) negate() &CharSet {
	mut ranges := []CharRange{cap: s.ranges.len + 1}
	mut next := 0
	for r in s.ranges {
		if r.min > next {
			ranges << CharRange{next, r.min - 1}
		}
		next = r.max + 1
	}
	if next <= s.maximum {
		ranges << CharRange{next, s.maximum}
	}
	return &CharSet{
		maximum: s.maximum
		ranges:  ranges
	}
}

pub fn (s &CharSet) union_with(other &CharSet) &CharSet {
	if other.ranges.len == 0 {
		return s
	}
	if s.ranges.len == 0 {
		return other.resize(s.maximum)
	}
	mut ranges := []CharRange{cap: s.ranges.len + other.ranges.len}
	mut i := 0
	mut j := 0
	for i < s.ranges.len || j < other.ranges.len {
		if j >= other.ranges.len || (i < s.ranges.len && s.ranges[i].min <= other.ranges[j].min) {
			push_range(mut ranges, s.ranges[i])
			i++
		} else {
			push_range(mut ranges, other.ranges[j])
			j++
		}
	}
	return &CharSet{
		maximum: s.maximum
		ranges:  ranges
	}
}

// push_range adds a range that starts at or after the last one.
fn push_range(mut ranges []CharRange, r CharRange) {
	if ranges.len > 0 {
		last := ranges[ranges.len - 1]
		if r.min <= last.max + 1 {
			if r.max > last.max {
				ranges[ranges.len - 1] = CharRange{last.min, r.max}
			}
			return
		}
	}
	ranges << r
}

// union_ranges is the union with ranges in any order.
pub fn (s &CharSet) union_ranges(more []CharRange) &CharSet {
	mut all := []CharRange{cap: s.ranges.len + more.len}
	all << s.ranges
	all << more
	all.sort(a.min < b.min)
	mut ranges := []CharRange{cap: all.len}
	for r in all {
		push_range(mut ranges, r)
	}
	return &CharSet{
		maximum: s.maximum
		ranges:  ranges
	}
}

pub fn (s &CharSet) union_all(others []&CharSet) &CharSet {
	if others.len == 0 {
		return s
	}
	if others.len == 1 {
		return s.union_with(others[0])
	}
	mut more := []CharRange{}
	for o in others {
		more << o.ranges
	}
	return s.union_ranges(more)
}

fn intersect_ranges(a []CharRange, b []CharRange) []CharRange {
	mut out := []CharRange{}
	mut i := 0
	mut j := 0
	for i < a.len && j < b.len {
		x, y := a[i], b[j]
		if x.max < y.min {
			i++
			continue
		}
		if y.max < x.min {
			j++
			continue
		}
		out << CharRange{if x.min > y.min { x.min } else { y.min }, if x.max < y.max {
			x.max
		} else {
			y.max
		}}
		if x.max < y.max {
			i++
		} else if y.max < x.max {
			j++
		} else {
			i++
			j++
		}
	}
	return out
}

pub fn (s &CharSet) intersect(other &CharSet) &CharSet {
	return &CharSet{
		maximum: s.maximum
		ranges:  intersect_ranges(s.ranges, other.ranges)
	}
}

pub fn (s &CharSet) intersect_range(range CharRange) &CharSet {
	return &CharSet{
		maximum: s.maximum
		ranges:  intersect_ranges(s.ranges, [range])
	}
}

pub fn (s &CharSet) without(other &CharSet) &CharSet {
	if other.ranges.len == 0 {
		return s
	}
	return &CharSet{
		maximum: s.maximum
		ranges:  intersect_ranges(s.ranges, other.negate().ranges)
	}
}

pub fn (s &CharSet) without_range(range CharRange) &CharSet {
	return s.without(set_of_range(s.maximum, range))
}

pub fn (s &CharSet) has(c int) bool {
	mut low := 0
	mut high := s.ranges.len
	for low < high {
		m := low + ((high - low) >> 1)
		r := s.ranges[m]
		if c < r.min {
			high = m
		} else if c > r.max {
			low = m + 1
		} else {
			return true
		}
	}
	return false
}

pub fn (s &CharSet) is_superset_of(other &CharSet) bool {
	mut i := 0
	mut j := 0
	for i < s.ranges.len && j < other.ranges.len {
		x, y := s.ranges[i], other.ranges[j]
		if x.min <= y.min && x.max >= y.max {
			j++
		} else if x.max < y.min {
			i++
		} else {
			return false
		}
	}
	return j >= other.ranges.len
}

// is_superset_of_range is isSupersetOf with a range.
pub fn (s &CharSet) is_superset_of_range(range CharRange) bool {
	for r in s.ranges {
		if r.min <= range.min && range.max <= r.max {
			return true
		}
	}
	return false
}

pub fn (s &CharSet) is_subset_of(other &CharSet) bool {
	return other.is_superset_of(s)
}

pub fn (s &CharSet) is_proper_superset_of(other &CharSet) bool {
	return s.is_superset_of(other) && !s.equals(other)
}

pub fn (s &CharSet) is_proper_subset_of(other &CharSet) bool {
	return s.is_subset_of(other) && !s.equals(other)
}

pub fn (s &CharSet) is_disjoint_with(other &CharSet) bool {
	return s.common_character(other) == none
}

pub fn (s &CharSet) is_disjoint_with_range(range CharRange) bool {
	return s.common_character_of_range(range) == none
}

// common_character is commonCharacter of two sets: the first character of both.
pub fn (s &CharSet) common_character(other &CharSet) ?int {
	mut i := 0
	mut j := 0
	for i < s.ranges.len && j < other.ranges.len {
		x, y := s.ranges[i], other.ranges[j]
		if y.max < x.min {
			j++
		} else if x.max < y.min {
			i++
		} else {
			return if x.min > y.min { x.min } else { y.min }
		}
	}
	return none
}

// common_character_of_range is commonCharacter with a range: a character of both, the one that
// refa's binary search finds, not always the first.
pub fn (s &CharSet) common_character_of_range(range CharRange) ?int {
	if s.ranges.len == 0 || range.max < s.ranges[0].min
		|| range.min > s.ranges[s.ranges.len - 1].max {
		return none
	}
	mut low := 0
	mut high := s.ranges.len
	for low < high {
		m := low + ((high - low) >> 1)
		r := s.ranges[m]
		if r.min == range.min {
			return range.min
		} else if r.min < range.min {
			if range.min <= r.max {
				return range.min
			}
			low = m + 1
		} else {
			if r.min <= range.max {
				return r.min
			}
			high = m
		}
	}
	return none
}

// characters lists the first `limit` characters of the set.
pub fn (s &CharSet) characters(limit int) []int {
	mut out := []int{}
	for r in s.ranges {
		for c := r.min; c <= r.max; c++ {
			if out.len >= limit {
				return out
			}
			out << c
		}
	}
	return out
}

// CharBase is refa's class: the smallest list of disjoint sets that the sets given are unions of.
pub struct CharBase {
pub:
	sets []&CharSet
}

pub fn new_char_base(char_sets []&CharSet) CharBase {
	mut sorted := char_sets.filter(!it.is_empty())
	sorted.sort_with_compare(fn (a &&CharSet, b &&CharSet) int {
		return (*a).compare(*b)
	})
	mut sets := []&CharSet{}
	for s in sorted {
		if sets.len == 0 || !s.equals(sets[sets.len - 1]) {
			sets << s
		}
	}
	if sets.len < 2 {
		return CharBase{
			sets: sets
		}
	}
	maximum := sets[0].maximum
	// The points where some set starts, or where it ended, sorted.
	mut cuts := []int{}
	for s in sets {
		for r in s.ranges {
			cuts << r.min
			cuts << r.max + 1
		}
	}
	cuts.sort()
	mut order := []string{}
	mut ranges := map[string][]CharRange{}
	// The range of each set that the cuts have reached.
	mut at := []int{len: sets.len}
	for i := 1; i < cuts.len; i++ {
		min := cuts[i - 1]
		if cuts[i] == min {
			continue
		}
		mut key := ''
		for k, s in sets {
			for at[k] < s.ranges.len && s.ranges[at[k]].max < min {
				at[k]++
			}
			if at[k] < s.ranges.len && s.ranges[at[k]].min <= min {
				key += '${k} '
			}
		}
		if key == '' {
			continue
		}
		if key !in ranges {
			order << key
		}
		ranges[key] << CharRange{min, cuts[i] - 1}
	}
	return CharBase{
		sets: order.map(empty_set(maximum).union_ranges(ranges[it]))
	}
}

// split gives the indexes of the sets of the base the set is made of.
pub fn (b CharBase) split(set &CharSet) []int {
	mut out := []int{}
	for i, s in b.sets {
		if set.has(s.ranges[0].min) {
			out << i
		}
	}
	return out
}
