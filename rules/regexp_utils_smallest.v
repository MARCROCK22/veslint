module rules

import refa

// utils/lexicographically-smallest.ts of eslint-plugin-regexp 3.3.3: the smallest string that a set or a
// list of sets matches.

// rx_compare_words compares two words of characters.
fn rx_compare_words(a []int, b []int) int {
	for i in 0 .. if a.len < b.len { a.len } else { b.len } {
		if a[i] != b[i] {
			return a[i] - b[i]
		}
	}
	return a.len - b.len
}

// rx_min_word is the first of the smallest words.
fn rx_min_word(words [][]int) []int {
	mut min := words[0].clone()
	for word in words[1..] {
		if rx_compare_words(word, min) < 0 {
			min = word.clone()
		}
	}
	return min
}

fn rx_smallest_words(sets [][]&refa.CharSet) [][]int {
	return sets.map(it.map(it.ranges[0].min))
}

// rx_lexicographically_smallest ports getLexicographicallySmallest; none when the set is empty.
fn rx_lexicographically_smallest(set &refa.UnicodeSet) ?[]int {
	if set.accept.is_empty() {
		if set.chars.is_empty() {
			return none
		}
		return [set.chars.ranges[0].min]
	}
	return rx_min_word(rx_smallest_words(set.accept.word_sets()))
}

// rx_lexicographically_smallest_of ports getLexicographicallySmallestInConcatenation.
fn rx_lexicographically_smallest_of(elements []&refa.UnicodeSet) ?[]int {
	if elements.len == 1 {
		return rx_lexicographically_smallest(elements[0])
	}
	mut smallest := []int{}
	for i := elements.len - 1; i >= 0; i-- {
		set := elements[i]
		if set.is_empty() {
			return none
		}
		if set.accept.is_empty() {
			smallest.insert(0, set.chars.ranges[0].min)
			continue
		}
		mut sets := [][]&refa.CharSet{}
		if !set.chars.is_empty() {
			sets << [set.chars]
		}
		sets << set.accept.word_sets()
		// The smallest word of each length: a longer one can be smaller with what comes after.
		mut by_length := map[int][]int{}
		for word in rx_smallest_words(sets) {
			if word.len !in by_length || rx_compare_words(word, by_length[word.len]) < 0 {
				by_length[word.len] = word.clone()
			}
		}
		mut words := [][]int{}
		for _, word in by_length {
			mut whole := word.clone()
			whole << smallest
			words << whole
		}
		smallest = rx_min_word(words)
	}
	return smallest
}
