module browserslist

import jsregexp

// Port of parse.js of browserslist 4.30.0: the clauses of the queries.

// Node is a clause: its text, the kind of query it is, how it goes with the ones before (`or`, `and`
// and `not`) and the groups of the kind's regular expression that took part.
struct Node {
mut:
	query   string
	kind    string
	not     bool
	compose string
	values  map[string]string
}

// is_space is the `\s` of a regular expression of JavaScript.
fn is_space(c rune) bool {
	return (c >= 0x09 && c <= 0x0d) || c in [rune(0x20), 0xa0, 0x1680, 0x2028, 0x2029, 0x202f,
		0x205f, 0x3000, 0xfeff]
		|| (c >= 0x2000 && c <= 0x200a)
}

// trim ports String.prototype.trim.
fn trim(text []rune) []rune {
	mut start := 0
	mut end := text.len
	for start < end && is_space(text[start]) {
		start++
	}
	for end > start && is_space(text[end - 1]) {
		end--
	}
	return text[start..end].clone()
}

fn is_word_at(text []rune, at int, word string) bool {
	if at < 0 || at + word.len > text.len {
		return false
	}
	for i in 0 .. word.len {
		c := text[at + i]
		lower := if c >= `A` && c <= `Z` { c + 32 } else { c }
		if lower != rune(word[i]) {
			return false
		}
	}
	return true
}

// ends_with_operator ports endsWithOperator.
fn ends_with_operator(block []rune) bool {
	mut end := block.len
	for end > 0 && is_space(block[end - 1]) {
		end--
	}
	if end > 0 && block[end - 1] == `,` {
		return trim(block[..end - 1]).len > 0
	}
	size := if is_word_at(block, end - 3, 'and') {
		3
	} else if is_word_at(block, end - 2, 'or') {
		2
	} else {
		0
	}
	if size == 0 || end <= size || !is_space(block[end - size - 1]) {
		return false
	}
	return trim(block[..end - size]).len > 0
}

// parse ports the module's function: an entry that ends with an operator goes on in the next one.
fn (mut db Database) parse(queries []string) ![]Node {
	mut blocks := []string{}
	mut pending := []string{}
	for block in queries {
		if block == '' {
			continue
		}
		pending << block
		if ends_with_operator(block.runes()) {
			continue
		}
		blocks << pending.join('\n')
		pending = []string{}
	}
	if pending.len > 0 {
		blocks << pending.join('\n')
	}
	mut nodes := []Node{}
	for block in blocks {
		db.parse_block(block.runes(), mut nodes)!
	}
	return nodes
}

// parse_block ports parseBlock: the clauses between `and`, `or` and commas.
fn (mut db Database) parse_block(block []rune, mut nodes []Node) ! {
	mut start := 0
	mut compose := 'or'
	mut i := 0
	for i < block.len {
		if block[i] == `,` {
			if i != 0 {
				nodes << db.match_query(block[start..i], compose)!
			}
			i++
			for i < block.len && is_space(block[i]) {
				i++
			}
			compose = 'or'
			start = i
			continue
		}
		if !is_space(block[i]) {
			i++
			continue
		}
		mut next := i
		for next < block.len && is_space(block[next]) {
			next++
		}
		mut operator := ''
		for word in ['and', 'or'] {
			if is_word_at(block, next, word) && next + word.len < block.len
				&& is_space(block[next + word.len]) {
				operator = word
				break
			}
		}
		if operator == '' {
			i = next
			continue
		}
		if i != 0 {
			nodes << db.match_query(block[start..i], compose)!
		}
		i = next + operator.len
		for i < block.len && is_space(block[i]) {
			i++
		}
		compose = operator
		start = i
	}
	nodes << db.match_query(block[start..], compose)!
}

// match_query ports matchQuery: the first kind of query whose regular expression matches.
fn (mut db Database) match_query(text []rune, compose string) !Node {
	mut query := trim(text)
	mut node := Node{
		query:   query.string()
		compose: compose
	}
	if is_word_at(query, 0, 'not') && query.len > 3 && is_space(query[3]) {
		node.not = true
		query = trim(query[3..])
	}
	mut units := []u16{cap: query.len}
	for c in query {
		jsregexp.append_utf16(mut units, u32(c))
	}
	lower := units.map(if it >= 0x41 && it <= 0x5a { it + 32 } else { it }) // A to Z
	for index, kind in db.kinds {
		if index !in db.regexes {
			db.regexes[index] = jsregexp.js_regex_new(kind.pattern, '')!
		}
		re := db.regexes[index] or { continue }
		found, _, _, slots := re.exec(lower, 0)!
		if !found {
			continue
		}
		node.kind = kind.name
		for i, name in kind.groups {
			from, to := slots[2 * (i + 1)], slots[2 * (i + 1) + 1]
			if from >= 0 {
				node.values[name] = jsregexp.utf16_code_points(units[from..to]).map(rune(it)).string()
			}
		}
		return node
	}
	node.kind = 'unknown'
	return node
}
