module react_compiler

// Port of Utils/DisjointSet.ts for the scopes a pass joins: which scopes are in one group, and the one
// that stands for it. The order of `entries` is the one in which upstream adds the scopes.

struct ScopeGroups {
mut:
	entries map[voidptr]&ReactiveScope
}

// join is union: the group of the first scope takes the others.
fn (mut g ScopeGroups) join(scopes ...&ReactiveScope) {
	first := scopes[0]
	mut root := unsafe { g.find(first) }
	if isnil(root) {
		root = first
		g.entries[voidptr(first)] = first
	}
	for item in scopes[1..] {
		mut parent := g.entries[voidptr(item)] or {
			g.entries[voidptr(item)] = root
			continue
		}
		mut current := item
		for voidptr(parent) != voidptr(root) {
			g.entries[voidptr(current)] = root
			current = parent
			parent = g.entries[voidptr(current)] or { break }
		}
	}
}

// find is the scope that stands for the group of a scope, or nil when it is in none.
@[unsafe]
fn (mut g ScopeGroups) find(scope &ReactiveScope) &ReactiveScope {
	mut root := g.entries[voidptr(scope)] or { return unsafe { nil } }
	mut current := scope
	for voidptr(root) != voidptr(current) {
		current = root
		root = g.entries[voidptr(current)] or { break }
	}
	// The scopes on the way point at the root.
	mut at := scope
	for voidptr(at) != voidptr(root) {
		next := g.entries[voidptr(at)] or { break }
		g.entries[voidptr(at)] = root
		at = next
	}
	return root
}

struct ScopeGroup {
	scope &ReactiveScope
	root  &ReactiveScope
}

// each are the scopes with the root of their group (forEach, canonicalize).
fn (mut g ScopeGroups) each() []ScopeGroup {
	mut groups := []ScopeGroup{cap: g.entries.len}
	for key in g.entries.keys() {
		scope := unsafe { &ReactiveScope(key) }
		groups << ScopeGroup{scope, unsafe { g.find(scope) }}
	}
	return groups
}

// extend makes the range of a scope cover another one.
fn (r &MutableRange) extend(other &MutableRange) {
	mut m := unsafe { r }
	m.start = int_min(r.start, other.start)
	m.end = int_max(r.end, other.end)
}

// set_scope is `identifier.scope = scope`.
fn (i &Identifier) set_scope(scope &ReactiveScope) {
	mut m := unsafe { i }
	m.scope = unsafe { scope }
}
