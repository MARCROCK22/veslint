module react_compiler

// The state of InferMutationAliasingEffects.ts (InferenceState): the kind of every value, and the values
// every variable may have.
//
// Upstream copies two Maps for every block. Here a state is two arrays cut in pages that the copies
// share until one of them writes: a copy is the table of pages, and a merge only looks at the pages
// that differ. A value is a number (InferenceContext.functions knows the ones that are functions), and a
// variable is the slot of its identifier (InferenceContext.slot).

// An abstract value is a u64: the kind + 1 (4 bits; 0 is no value), the set of its reasons (11 bits), how many
// they are (4 bits) and the reasons in the order they were added (4 bits each).

fn abstract_value(kind ValueKind) u64 {
	return u64(kind) + 1
}

fn abstract_value_of(kind ValueKind, reason ValueReason) u64 {
	return abstract_value_add(abstract_value(kind), reason)
}

@[inline]
fn abstract_value_kind(v u64) ValueKind {
	return unsafe { ValueKind(int(v & 15) - 1) }
}

@[inline]
fn abstract_value_has(v u64, reason ValueReason) bool {
	return (v >> (4 + u64(reason))) & 1 == 1
}

fn abstract_value_add(v u64, reason ValueReason) u64 {
	if abstract_value_has(v, reason) {
		return v
	}
	count := (v >> 15) & 15
	return (v | (u64(1) << (4 + u64(reason))) | (u64(reason) << (19 + 4 * count))) + (u64(1) << 15)
}

// abstract_value_first is the first reason, or `other` when there is none.
fn abstract_value_first(v u64) ValueReason {
	if (v >> 15) & 15 == 0 {
		return .other
	}
	return unsafe { ValueReason(int((v >> 19) & 15)) }
}

fn abstract_value_with_kind(v u64, kind ValueKind) u64 {
	return (v & ~u64(15)) | (u64(kind) + 1)
}

// merge_abstract_values also says whether upstream gives another object than `a`: the state changed then,
// even if the result is equal to `a`.
fn merge_abstract_values(a u64, b u64) (u64, bool) {
	if a == b {
		return a, false
	}
	a_kind := abstract_value_kind(a)
	b_kind := abstract_value_kind(b)
	kind := merge_value_kinds(a_kind, b_kind)
	a_reasons := (a >> 4) & 0x7ff
	b_reasons := (b >> 4) & 0x7ff
	if kind == a_kind && kind == b_kind && a_reasons & b_reasons == b_reasons {
		return a, false
	}
	mut merged := abstract_value_with_kind(a, kind)
	count := (b >> 15) & 15
	for i in u64(0) .. count {
		merged = abstract_value_add(merged, unsafe { ValueReason(int((b >> (19 + 4 * i)) & 15)) })
	}
	return merged, true
}

// merge_value_kinds is mergeValueKinds: see the diagram upstream.
fn merge_value_kinds(a ValueKind, b ValueKind) ValueKind {
	if a == b {
		return a
	}
	if a == .maybe_frozen || b == .maybe_frozen {
		return .maybe_frozen
	}
	if a == .mutable || b == .mutable {
		if a == .frozen || b == .frozen {
			return .maybe_frozen
		}
		return if a == .context || b == .context { ValueKind.context } else { ValueKind.mutable }
	}
	if a == .context || b == .context {
		return if a == .frozen || b == .frozen { ValueKind.maybe_frozen } else { ValueKind.context }
	}
	return if a == .frozen || b == .frozen { ValueKind.frozen } else { ValueKind.global }
}

// ValueSet is a Set<InstructionValue>, in order. It is never changed, so the states share it.
@[heap]
struct ValueSet {
	items []int
}

// ValueMarks tells which values are in a set: the ones with the number of the last `mark`.
@[heap]
struct ValueMarks {
mut:
	items []int
	last  int
}

fn (mut m ValueMarks) mark(values []int) {
	m.last++
	for v in values {
		if v >= m.items.len {
			mut items := []int{len: v + v / 2 + 16}
			copy(mut items, m.items)
			m.items = items
		}
		m.items[v] = m.last
	}
}

@[inline]
fn (m &ValueMarks) has(v int) bool {
	return v < m.items.len && m.items[v] == m.last
}

// with_all is `a` with the values of `b` after its own, or `a` itself when it has them.
fn (a &ValueSet) with_all(b &ValueSet, mut marks ValueMarks) &ValueSet {
	if voidptr(a) == voidptr(b) {
		return a
	}
	mut items := []int{}
	if a.items.len > 24 && b.items.len > 2 {
		marks.mark(a.items)
		for v in b.items {
			if !marks.has(v) {
				items << v
			}
		}
	} else {
		for v in b.items {
			if v !in a.items {
				items << v
			}
		}
	}
	if items.len == 0 {
		return a
	}
	mut all := []int{cap: a.items.len + items.len}
	all << a.items
	all << items
	return &ValueSet{
		items: all
	}
}

const state_page_bits = 5
const state_page_size = 32

@[heap]
struct ValuePage {
mut:
	items [32]u64
}

@[heap]
struct VariablePage {
mut:
	items [32]&ValueSet
}

@[heap]
struct InferenceState {
mut:
	values          []&ValuePage
	variables       []&VariablePage
	owned_values    []bool // the pages only this state has
	owned_variables []bool
	marks           &ValueMarks // the same for every state of a function
}

fn (s &InferenceState) clone() &InferenceState {
	return &InferenceState{
		values:          s.values.clone()
		variables:       s.variables.clone()
		owned_values:    []bool{len: s.values.len}
		owned_variables: []bool{len: s.variables.len}
		marks:           s.marks
	}
}

// value is the abstract value of a value, 0 when it has none.
@[inline]
fn (s &InferenceState) value(id int) u64 {
	page := id >> state_page_bits
	if page >= s.values.len || isnil(s.values[page]) {
		return 0
	}
	return s.values[page].items[id & (state_page_size - 1)]
}

fn (mut s InferenceState) set_value(id int, value u64) {
	page := id >> state_page_bits
	for s.values.len <= page {
		s.values << unsafe { &ValuePage(nil) }
		s.owned_values << false
	}
	if !s.owned_values[page] {
		mut copy := &ValuePage{}
		if !isnil(s.values[page]) {
			copy.items = s.values[page].items
		}
		s.values[page] = copy
		s.owned_values[page] = true
	}
	mut p := s.values[page]
	p.items[id & (state_page_size - 1)] = value
}

// variable is the values of the variable in a slot, nil when it is not defined.
@[inline; unsafe]
fn (s &InferenceState) variable(slot int) &ValueSet {
	page := slot >> state_page_bits
	if page >= s.variables.len || isnil(s.variables[page]) {
		return unsafe { nil }
	}
	return s.variables[page].items[slot & (state_page_size - 1)]
}

fn (mut s InferenceState) set_variable(slot int, values &ValueSet) {
	page := slot >> state_page_bits
	for s.variables.len <= page {
		s.variables << unsafe { &VariablePage(nil) }
		s.owned_variables << false
	}
	if !s.owned_variables[page] {
		mut copy := &VariablePage{}
		if !isnil(s.variables[page]) {
			copy.items = s.variables[page].items
		}
		s.variables[page] = copy
		s.owned_variables[page] = true
	}
	mut p := s.variables[page]
	p.items[slot & (state_page_size - 1)] = unsafe { values }
}

// merge gives another state with what `s` and `other` have, or nil if `s` has it all.
@[unsafe]
fn (s &InferenceState) merge(other &InferenceState) &InferenceState {
	if voidptr(s) == voidptr(other) {
		return unsafe { nil }
	}
	mut next := unsafe { &InferenceState(nil) }
	mut marks := s.marks
	for at, theirs in other.values {
		ours := if at < s.values.len { s.values[at] } else { unsafe { &ValuePage(nil) } }
		if isnil(theirs) || voidptr(theirs) == voidptr(ours) {
			continue
		}
		for i in 0 .. state_page_size {
			b := theirs.items[i]
			if b == 0 {
				continue
			}
			a := if isnil(ours) { u64(0) } else { ours.items[i] }
			mut merged := b
			if a != 0 {
				mut changed := false
				merged, changed = merge_abstract_values(a, b)
				if !changed {
					continue
				}
			}
			if isnil(next) {
				next = s.clone()
			}
			next.set_value(at * state_page_size + i, merged)
		}
	}
	for at, theirs in other.variables {
		ours := if at < s.variables.len { s.variables[at] } else { unsafe { &VariablePage(nil) } }
		if isnil(theirs) || voidptr(theirs) == voidptr(ours) {
			continue
		}
		for i in 0 .. state_page_size {
			b := theirs.items[i]
			if isnil(b) {
				continue
			}
			mut merged := b
			if !isnil(ours) && !isnil(ours.items[i]) {
				merged = ours.items[i].with_all(b, mut marks)
				if voidptr(merged) == voidptr(ours.items[i]) {
					continue
				}
			}
			if isnil(next) {
				next = s.clone()
			}
			next.set_variable(at * state_page_size + i, merged)
		}
	}
	return next
}
