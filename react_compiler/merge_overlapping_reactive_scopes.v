module react_compiler

// Port of MergeOverlappingReactiveScopesHIR.ts: two scopes that overlap without one being inside the
// other, or of which the inner one changes a value of the outer, are one scope.

// ScopesAt are the scopes that start or end at an instruction.
struct ScopesAt {
	id int
mut:
	scopes []&ReactiveScope // a Set
}

struct ScopeOverlaps {
mut:
	starts []ScopesAt // in descending order of id
	ends   []ScopesAt
	joined ScopeGroups
	active []&ReactiveScope
}

struct PlaceScope {
	place &Place
	scope &ReactiveScope
}

fn merge_overlapping_reactive_scopes_hir(func &HIRFunction) {
	mut o := ScopeOverlaps{}
	places := o.collect(func)
	o.visit(func)
	for group in o.joined.each() {
		if voidptr(group.scope) != voidptr(group.root) {
			group.root.range.extend(group.scope.range)
		}
	}
	for item in places {
		next := unsafe { o.joined.find(item.scope) }
		if !isnil(next) && voidptr(next) != voidptr(item.scope) {
			item.place.identifier.set_scope(next)
		}
	}
}

// each_block_place are the places of a block that the passes about scopes look at: what each
// instruction writes and reads, and what the terminal reads.
fn each_block_place(block &BasicBlock) []&Place {
	mut places := []&Place{}
	for instr in block.instructions {
		places << each_instruction_lvalue(instr)
		places << each_instruction_operand(instr)
	}
	places << each_terminal_operand(block.terminal)
	return places
}

fn index_of_scope(scopes []&ReactiveScope, scope &ReactiveScope) int {
	for i, item in scopes {
		if voidptr(item) == voidptr(scope) {
			return i
		}
	}
	return -1
}

fn (mut o ScopeOverlaps) collect(func &HIRFunction) []PlaceScope {
	mut places := []PlaceScope{}
	mut starts := map[int][]&ReactiveScope{}
	mut ends := map[int][]&ReactiveScope{}
	mut seen := map[voidptr]bool{}
	for _, block in func.body.blocks {
		for place in each_block_place(block) {
			scope := place.identifier.scope
			if isnil(scope) {
				continue
			}
			places << PlaceScope{place, scope}
			if voidptr(scope) !in seen && scope.range.start != scope.range.end {
				seen[voidptr(scope)] = true
				unsafe {
					starts[scope.range.start] << scope
					ends[scope.range.end] << scope
				}
			}
		}
	}
	o.starts = scopes_by_id(starts)
	o.ends = scopes_by_id(ends)
	return places
}

fn scopes_by_id(scopes map[int][]&ReactiveScope) []ScopesAt {
	mut ids := scopes.keys()
	ids.sort(b < a)
	mut items := []ScopesAt{cap: ids.len}
	for id in ids {
		items << ScopesAt{id, scopes[id] or { [] }}
	}
	return items
}

// join_from joins the scopes that are active since the one at `i`.
fn (mut o ScopeOverlaps) join_from(i int) {
	o.joined.join(...o.active[i..])
}

fn (mut o ScopeOverlaps) visit_id(id int) {
	if o.ends.len > 0 && o.ends.last().id <= id {
		mut scopes := o.ends.pop().scopes
		sort_scopes(mut scopes, fn (s &ReactiveScope) int {
			return -s.range.start
		})
		for scope in scopes {
			at := index_of_scope(o.active, scope)
			if at < 0 {
				continue
			}
			if at != o.active.len - 1 {
				o.join_from(at)
			}
			o.active.delete(at)
		}
	}
	if o.starts.len > 0 && o.starts.last().id <= id {
		mut scopes := o.starts.pop().scopes
		sort_scopes(mut scopes, fn (s &ReactiveScope) int {
			return -s.range.end
		})
		o.active << scopes
		for i in 1 .. scopes.len {
			if scopes[i - 1].range.end == scopes[i].range.end {
				o.joined.join(scopes[i - 1], scopes[i])
			}
		}
	}
}

// sort_scopes is a stable sort by a key, in ascending order.
fn sort_scopes(mut scopes []&ReactiveScope, key fn (&ReactiveScope) int) {
	for i in 1 .. scopes.len {
		for j := i; j > 0 && key(scopes[j - 1]) > key(scopes[j]); j-- {
			scopes[j - 1], scopes[j] = scopes[j], scopes[j - 1]
		}
	}
}

fn (mut o ScopeOverlaps) visit_place(id int, place &Place) {
	scope := unsafe { get_place_scope(id, place) }
	range := place.identifier.mutable_range
	if isnil(scope) || id < range.start || id >= range.end {
		return
	}
	at := index_of_scope(o.active, scope)
	if at >= 0 && at != o.active.len - 1 {
		o.join_from(at)
	}
}

fn (mut o ScopeOverlaps) visit(func &HIRFunction) {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			o.visit_id(instr.id)
			is_function := instr.value.kind in [.function_expression, .object_method]
			for place in each_instruction_operand(instr) {
				if is_function && place.identifier.type_.kind == .primitive {
					continue
				}
				o.visit_place(instr.id, place)
			}
			for place in each_instruction_lvalue(instr) {
				o.visit_place(instr.id, place)
			}
		}
		o.visit_id(block.terminal.id)
		for place in each_terminal_operand(block.terminal) {
			o.visit_place(block.terminal.id, place)
		}
	}
}
