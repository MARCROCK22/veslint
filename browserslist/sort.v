module browserslist

import math

// The order of the result of browserslist: a port of V8's Array.prototype.sort (TimSort,
// third_party/v8/builtins/array-sort.tq) with its comparator, which gives no order: a version that
// is no number (`safari TP`) is equal to every other one of its browser, so that its place depends on
// which versions are compared.

struct SortKey {
	browser string
	major   f64
	minor   f64
	patch   f64
}

// sort_key ports the keys of the function browserslist.
fn sort_key(name string) SortKey {
	browser := name.all_before(' ')
	mut rest := name.all_after_first(' ').all_before(' ')
	rest = rest.all_before('-')
	parts := rest.split('.')
	return SortKey{
		browser: browser
		major:   parse_int(parts[0])
		minor:   if parts.len > 1 && parts[1] != '' { parse_int(parts[1]) } else { 0 }
		patch:   if parts.len > 2 && parts[2] != '' { parse_int(parts[2]) } else { 0 }
	}
}

// compare_numbers ports compare: 0 when one of them is NaN.
fn compare_numbers(a f64, b f64) int {
	if math.is_nan(a) || math.is_nan(b) {
		return 0
	}
	return if a < b {
		-1
	} else if a > b {
		1
	} else {
		0
	}
}

fn compare_keys(a SortKey, b SortKey) int {
	if a.browser != b.browser {
		return if a.browser < b.browser { -1 } else { 1 }
	}
	major := compare_numbers(b.major, a.major)
	if major != 0 {
		return major
	}
	minor := compare_numbers(b.minor, a.minor)
	return if minor != 0 { minor } else { compare_numbers(b.patch, a.patch) }
}

// sort_result sorts the versions as browserslist does.
fn sort_result(names []string) []string {
	mut sorter := TimSort{
		keys: names.map(sort_key(it))
		work: []int{len: names.len, init: index}
	}
	sorter.sort()
	return sorter.work.map(names[it])
}

const min_gallop_wins = 7

struct TimSort {
	keys []SortKey
mut:
	work       []int // indexes of keys
	runs       [][]int
	min_gallop int = min_gallop_wins
}

fn (s &TimSort) order(a int, b int) int {
	return compare_keys(s.keys[a], s.keys[b])
}

fn (mut s TimSort) sort() {
	if s.work.len < 2 {
		return
	}
	mut min_run := s.work.len
	mut odd := 0
	for min_run >= 64 {
		odd |= min_run & 1
		min_run >>= 1
	}
	min_run += odd
	mut low := 0
	mut remaining := s.work.len
	for remaining != 0 {
		mut run := s.count_and_make_run(low, low + remaining)
		if run < min_run {
			forced := if min_run < remaining { min_run } else { remaining }
			s.binary_insertion(low, low + run, low + forced)
			run = forced
		}
		s.runs << [low, run]
		s.merge_collapse()
		low += run
		remaining -= run
	}
	for s.runs.len > 1 {
		mut n := s.runs.len - 2
		if n > 0 && s.runs[n - 1][1] < s.runs[n + 1][1] {
			n--
		}
		s.merge_at(n)
	}
}

fn (mut s TimSort) count_and_make_run(start int, high int) int {
	low := start + 1
	if low == high {
		return 1
	}
	mut length := 2
	descending := s.order(s.work[low], s.work[low - 1]) < 0
	mut previous := s.work[low]
	for i in low + 1 .. high {
		if (s.order(s.work[i], previous) < 0) != descending {
			break
		}
		previous = s.work[i]
		length++
	}
	if descending {
		mut a := start
		mut b := start + length - 1
		for a < b {
			s.work[a], s.work[b] = s.work[b], s.work[a]
			a++
			b--
		}
	}
	return length
}

fn (mut s TimSort) binary_insertion(low int, from int, high int) {
	first := if low == from { from + 1 } else { from }
	for start in first .. high {
		mut left := low
		mut right := start
		pivot := s.work[start]
		for left < right {
			mid := left + ((right - left) >> 1)
			if s.order(pivot, s.work[mid]) < 0 {
				right = mid
			} else {
				left = mid + 1
			}
		}
		for p := start; p > left; p-- {
			s.work[p] = s.work[p - 1]
		}
		s.work[left] = pivot
	}
}

fn (s &TimSort) invariant(n int) bool {
	return n < 2 || s.runs[n - 2][1] > s.runs[n - 1][1] + s.runs[n][1]
}

fn (mut s TimSort) merge_collapse() {
	for s.runs.len > 1 {
		mut n := s.runs.len - 2
		if !s.invariant(n + 1) || !s.invariant(n) {
			if s.runs[n - 1][1] < s.runs[n + 1][1] {
				n--
			}
			s.merge_at(n)
		} else if s.runs[n][1] <= s.runs[n + 1][1] {
			s.merge_at(n)
		} else {
			break
		}
	}
}

fn (mut s TimSort) merge_at(i int) {
	mut base_a := s.runs[i][0]
	mut length_a := s.runs[i][1]
	base_b := s.runs[i + 1][0]
	mut length_b := s.runs[i + 1][1]
	s.runs[i] = [base_a, length_a + length_b]
	s.runs.delete(i + 1)
	k := s.gallop_right(s.work, s.work[base_b], base_a, length_a, 0)
	base_a += k
	length_a -= k
	if length_a == 0 {
		return
	}
	length_b = s.gallop_left(s.work, s.work[base_a + length_a - 1], base_b, length_b, length_b - 1)
	if length_b == 0 {
		return
	}
	if length_a <= length_b {
		s.merge_low(base_a, length_a, base_b, length_b)
	} else {
		s.merge_high(base_a, length_a, base_b, length_b)
	}
}

fn (s &TimSort) gallop_left(array []int, key int, base int, length int, hint int) int {
	mut last := 0
	mut offset := 1
	if s.order(array[base + hint], key) < 0 {
		max := length - hint
		for offset < max && s.order(array[base + hint + offset], key) < 0 {
			last = offset
			offset = offset * 2 + 1
		}
		if offset > max {
			offset = max
		}
		last += hint
		offset += hint
	} else {
		max := hint + 1
		for offset < max && s.order(array[base + hint - offset], key) >= 0 {
			last = offset
			offset = offset * 2 + 1
		}
		if offset > max {
			offset = max
		}
		last, offset = hint - offset, hint - last
	}
	last++
	for last < offset {
		m := last + ((offset - last) >> 1)
		if s.order(array[base + m], key) < 0 {
			last = m + 1
		} else {
			offset = m
		}
	}
	return offset
}

fn (s &TimSort) gallop_right(array []int, key int, base int, length int, hint int) int {
	mut last := 0
	mut offset := 1
	if s.order(key, array[base + hint]) < 0 {
		max := hint + 1
		for offset < max && s.order(key, array[base + hint - offset]) < 0 {
			last = offset
			offset = offset * 2 + 1
		}
		if offset > max {
			offset = max
		}
		last, offset = hint - offset, hint - last
	} else {
		max := length - hint
		for offset < max && s.order(key, array[base + hint + offset]) >= 0 {
			last = offset
			offset = offset * 2 + 1
		}
		if offset > max {
			offset = max
		}
		last += hint
		offset += hint
	}
	last++
	for last < offset {
		m := last + ((offset - last) >> 1)
		if s.order(key, array[base + m]) < 0 {
			offset = m
		} else {
			last = m + 1
		}
	}
	return offset
}

// move ports Copy: the elements may overlap.
fn move(source []int, from int, mut target []int, to int, count int) {
	if count <= 0 {
		return
	}
	part := source[from..from + count].clone()
	for i, value in part {
		target[to + i] = value
	}
}

fn (mut s TimSort) merge_low(base_a int, from_a int, base_b int, from_b int) {
	mut length_a := from_a
	mut length_b := from_b
	temp := s.work[base_a..base_a + length_a].clone()
	mut dest := base_a
	mut cursor_a := 0
	mut cursor_b := base_b
	s.work[dest] = s.work[cursor_b]
	dest++
	cursor_b++
	length_b--
	mut copy_b := false
	outer: for {
		if length_b == 0 {
			break
		}
		if length_a == 1 {
			copy_b = true
			break
		}
		mut min_gallop := s.min_gallop
		for {
			mut wins_a := 0
			mut wins_b := 0
			for {
				if s.order(s.work[cursor_b], temp[cursor_a]) < 0 {
					s.work[dest] = s.work[cursor_b]
					dest++
					cursor_b++
					wins_b++
					length_b--
					wins_a = 0
					if length_b == 0 {
						break outer
					}
					if wins_b >= min_gallop {
						break
					}
				} else {
					s.work[dest] = temp[cursor_a]
					dest++
					cursor_a++
					wins_a++
					length_a--
					wins_b = 0
					if length_a == 1 {
						copy_b = true
						break outer
					}
					if wins_a >= min_gallop {
						break
					}
				}
			}
			min_gallop++
			mut first := true
			for wins_a >= min_gallop_wins || wins_b >= min_gallop_wins || first {
				first = false
				min_gallop = if min_gallop - 1 > 1 { min_gallop - 1 } else { 1 }
				s.min_gallop = min_gallop
				wins_a = s.gallop_right(temp, s.work[cursor_b], cursor_a, length_a, 0)
				if wins_a > 0 {
					move(temp, cursor_a, mut s.work, dest, wins_a)
					dest += wins_a
					cursor_a += wins_a
					length_a -= wins_a
					if length_a == 1 {
						copy_b = true
						break outer
					}
					if length_a == 0 {
						break outer
					}
				}
				s.work[dest] = s.work[cursor_b]
				dest++
				cursor_b++
				length_b--
				if length_b == 0 {
					break outer
				}
				wins_b = s.gallop_left(s.work, temp[cursor_a], cursor_b, length_b, 0)
				if wins_b > 0 {
					move(s.work, cursor_b, mut s.work, dest, wins_b)
					dest += wins_b
					cursor_b += wins_b
					length_b -= wins_b
					if length_b == 0 {
						break outer
					}
				}
				s.work[dest] = temp[cursor_a]
				dest++
				cursor_a++
				length_a--
				if length_a == 1 {
					copy_b = true
					break outer
				}
			}
			min_gallop++
			s.min_gallop = min_gallop
		}
	}
	if copy_b {
		move(s.work, cursor_b, mut s.work, dest, length_b)
		s.work[dest + length_b] = temp[cursor_a]
	} else if length_a > 0 {
		move(temp, cursor_a, mut s.work, dest, length_a)
	}
}

fn (mut s TimSort) merge_high(base_a int, from_a int, base_b int, from_b int) {
	mut length_a := from_a
	mut length_b := from_b
	temp := s.work[base_b..base_b + length_b].clone()
	mut dest := base_b + length_b - 1
	mut cursor_b := length_b - 1
	mut cursor_a := base_a + length_a - 1
	s.work[dest] = s.work[cursor_a]
	dest--
	cursor_a--
	length_a--
	mut copy_a := false
	outer: for {
		if length_a == 0 {
			break
		}
		if length_b == 1 {
			copy_a = true
			break
		}
		mut min_gallop := s.min_gallop
		for {
			mut wins_a := 0
			mut wins_b := 0
			for {
				if s.order(temp[cursor_b], s.work[cursor_a]) < 0 {
					s.work[dest] = s.work[cursor_a]
					dest--
					cursor_a--
					wins_a++
					length_a--
					wins_b = 0
					if length_a == 0 {
						break outer
					}
					if wins_a >= min_gallop {
						break
					}
				} else {
					s.work[dest] = temp[cursor_b]
					dest--
					cursor_b--
					wins_b++
					length_b--
					wins_a = 0
					if length_b == 1 {
						copy_a = true
						break outer
					}
					if wins_b >= min_gallop {
						break
					}
				}
			}
			min_gallop++
			mut first := true
			for wins_a >= min_gallop_wins || wins_b >= min_gallop_wins || first {
				first = false
				min_gallop = if min_gallop - 1 > 1 { min_gallop - 1 } else { 1 }
				s.min_gallop = min_gallop
				wins_a = length_a - s.gallop_right(s.work, temp[cursor_b], base_a, length_a, length_a - 1)
				if wins_a > 0 {
					dest -= wins_a
					cursor_a -= wins_a
					move(s.work, cursor_a + 1, mut s.work, dest + 1, wins_a)
					length_a -= wins_a
					if length_a == 0 {
						break outer
					}
				}
				s.work[dest] = temp[cursor_b]
				dest--
				cursor_b--
				length_b--
				if length_b == 1 {
					copy_a = true
					break outer
				}
				wins_b = length_b - s.gallop_left(temp, s.work[cursor_a], 0, length_b, length_b - 1)
				if wins_b > 0 {
					dest -= wins_b
					cursor_b -= wins_b
					move(temp, cursor_b + 1, mut s.work, dest + 1, wins_b)
					length_b -= wins_b
					if length_b == 1 {
						copy_a = true
						break outer
					}
					if length_b == 0 {
						break outer
					}
				}
				s.work[dest] = s.work[cursor_a]
				dest--
				cursor_a--
				length_a--
				if length_a == 0 {
					break outer
				}
			}
			min_gallop++
			s.min_gallop = min_gallop
		}
	}
	if copy_a {
		dest -= length_a
		cursor_a -= length_a
		move(s.work, cursor_a + 1, mut s.work, dest + 1, length_a)
		s.work[dest] = temp[cursor_b]
	} else if length_b > 0 {
		move(temp, 0, mut s.work, dest - (length_b - 1), length_b)
	}
}
