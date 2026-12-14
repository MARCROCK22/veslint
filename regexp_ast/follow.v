module regexp_ast

pub enum FollowEnd {
	pattern
	assertion
}

// FollowOps are the operations of followPaths on a state S. Those not given are nil: the state
// stays the same, the paths go into everything and after everything, and not out of a lookaround.
pub struct FollowOps[S] {
pub:
	fork             fn (S, Direction) S               = unsafe { nil }
	join             fn ([]S, Direction) S             = unsafe { nil }
	assert_paths     fn (S, Direction, S, Direction) S = unsafe { nil }
	enter            fn (int, S, Direction) S          = unsafe { nil }
	leave            fn (int, S, Direction) S          = unsafe { nil }
	end_path         fn (S, Direction, FollowEnd) S    = unsafe { nil }
	continue_into    fn (int, S, Direction) bool       = unsafe { nil }
	continue_after   fn (int, S, Direction) bool       = unsafe { nil }
	continue_outside fn (int, S, Direction) bool       = unsafe { nil }
}

// Follower is one followPaths.
struct Follower[S] {
	a   &Analysis
	ops FollowOps[S]
}

// NextStep is what comes after an element: first the quantifiers around it that can repeat it, then
// an element, or the end of the path.
struct NextStep {
mut:
	quantifiers []int
	element     int = -1
	stop        bool
	end         FollowEnd
}

// follow_paths is followPaths: it goes with a state along the paths that the matching can take from
// an element or alternative, which is `entered` first or not.
pub fn follow_paths[S](a &Analysis, start int, entered bool, initial S, ops FollowOps[S], direction Direction) S {
	f := Follower[S]{
		a:   a
		ops: ops
	}
	mut state := initial
	mut from := start
	mut enter := entered
	if a.kind(start) == .alternative {
		n := a.node(start)
		if n.elements.len == 0 {
			enter = false
		}
		if enter {
			from = if direction == .ltr { n.elements[0] } else { n.elements.last() }
		} else {
			parent := n.parent
			if a.kind(parent) == .pattern {
				return f.end_path(state, direction, .pattern)
			}
			if a.kind(parent) == .assertion && !f.continue_outside(parent, state, direction) {
				return f.end_path(state, direction, .assertion)
			}
			from = parent
		}
	}
	if enter {
		state = f.op_enter(from, state, direction)
	}
	for {
		step := f.next_element(from, state, direction)
		for quantifier in step.quantifiers {
			entered_again := f.op_enter(quantifier, f.fork(state, direction), direction)
			state = ops.join([state, entered_again], direction)
		}
		if step.stop {
			break
		}
		if step.element < 0 {
			return f.end_path(state, direction, step.end)
		}
		state = f.op_enter(step.element, state, direction)
		from = step.element
	}
	return state
}

fn (f &Follower[S]) fork(state S, direction Direction) S {
	if isnil(f.ops.fork) {
		return state
	}
	return f.ops.fork(state, direction)
}

fn (f &Follower[S]) end_path(state S, direction Direction, reason FollowEnd) S {
	if isnil(f.ops.end_path) {
		return state
	}
	return f.ops.end_path(state, direction, reason)
}

fn (f &Follower[S]) continue_outside(assertion int, state S, direction Direction) bool {
	if isnil(f.ops.continue_outside) {
		return false
	}
	return f.ops.continue_outside(assertion, state, direction)
}

fn (f &Follower[S]) continue_after(element int, state S, direction Direction) bool {
	if isnil(f.ops.continue_after) {
		return true
	}
	return f.ops.continue_after(element, state, direction)
}

fn (f &Follower[S]) op_enter(element int, before S, direction Direction) S {
	mut state := before
	if !isnil(f.ops.enter) {
		state = f.ops.enter(element, state, direction)
	}
	if isnil(f.ops.continue_into) || f.ops.continue_into(element, state, direction) {
		n := f.a.node(element)
		if f.a.is_lookaround(element) {
			inner := direction_of_assertion(n.assertion_kind)
			mut states := []S{}
			for alternative in n.alternatives {
				states << f.enter_alternative(alternative, f.fork(state, direction), inner)
			}
			assertion := f.ops.join(states, inner)
			state = f.end_path(state, inner, .assertion)
			if !isnil(f.ops.assert_paths) {
				state = f.ops.assert_paths(state, direction, assertion, inner)
			}
		} else if n.kind in [.group, .capturing_group] {
			mut states := []S{}
			for alternative in n.alternatives {
				states << f.enter_alternative(alternative, f.fork(state, direction), direction)
			}
			state = f.ops.join(states, direction)
		} else if n.kind == .quantifier && n.max != 0 {
			if n.min == 0 {
				inside := f.op_enter(n.element, f.fork(state, direction), direction)
				state = f.ops.join([state, inside], direction)
			} else {
				state = f.op_enter(n.element, state, direction)
			}
		}
	}
	if !isnil(f.ops.leave) {
		state = f.ops.leave(element, state, direction)
	}
	return state
}

fn (f &Follower[S]) enter_alternative(alternative int, before S, direction Direction) S {
	mut state := before
	elements := f.a.node(alternative).elements
	for i in 0 .. elements.len {
		element := elements[if direction == .ltr { i } else { elements.len - 1 - i }]
		state = f.op_enter(element, state, direction)
		if !f.continue_after(element, state, direction) {
			break
		}
	}
	return state
}

fn (f &Follower[S]) next_element(start int, state S, direction Direction) NextStep {
	mut step := NextStep{}
	mut element := start
	for {
		if !f.continue_after(element, state, direction) {
			step.stop = true
			return step
		}
		parent := f.a.parent(element)
		p := f.a.node(parent)
		if p.kind == .quantifier {
			if p.max > 1 {
				step.quantifiers << parent
			}
			element = parent
			continue
		}
		index := p.elements.index(element) + if direction == .ltr { 1 } else { -1 }
		if index >= 0 && index < p.elements.len {
			step.element = p.elements[index]
			return step
		}
		outer := p.parent
		match f.a.kind(outer) {
			.pattern {
				step.end = .pattern
				return step
			}
			.assertion {
				if !f.continue_outside(outer, state, direction) {
					step.end = .assertion
					return step
				}
			}
			else {}
		}

		element = outer
	}
	return step
}
