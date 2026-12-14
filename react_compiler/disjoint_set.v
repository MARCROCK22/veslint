module react_compiler

// Port of DisjointSet.ts: items (objects, by identity) that form disjoint sets.

pub struct DisjointSet[T] {
mut:
	index   map[voidptr]int // in the order the items came
	parents []int
pub mut:
	items []&T
}

fn (mut s DisjointSet[T]) add(item &T, parent int) int {
	at := s.items.len
	s.index[voidptr(item)] = at
	s.items << item
	s.parents << if parent < 0 { at } else { parent }
	return at
}

fn (mut s DisjointSet[T]) root_at(at int) int {
	mut root := at
	for s.parents[root] != root {
		root = s.parents[root]
	}
	mut current := at
	for s.parents[current] != root {
		next := s.parents[current]
		s.parents[current] = root
		current = next
	}
	return root
}

// union_ links the items, with the sets they were part of, into one set. `items` is not empty.
pub fn (mut s DisjointSet[T]) union_(items []&T) {
	if items.len == 0 {
		return
	}
	first := s.index[voidptr(items[0])] or { -1 }
	root := if first < 0 { s.add(items[0], -1) } else { s.root_at(first) }
	for i in 1 .. items.len {
		at := s.index[voidptr(items[i])] or {
			s.add(items[i], root)
			continue
		}
		s.parents[s.root_at(at)] = root
	}
}

// find is an item that stands for the set of `item` until the next union_, or nil.
pub fn (mut s DisjointSet[T]) find(item &T) &T {
	at := s.index[voidptr(item)] or { return unsafe { nil } }
	return s.items[s.root_at(at)]
}

pub fn (s &DisjointSet[T]) has(item &T) bool {
	return voidptr(item) in s.index
}

// group is the index (in `items`) of the item that stands for the set of `items[at]`. forEach is
// `for i, item in set.items { group := set.group(i) … }`.
pub fn (mut s DisjointSet[T]) group(at int) int {
	return s.root_at(at)
}
