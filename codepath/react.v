module codepath

import estree

// ReactAnalyzer is the code path analyzer eslint-plugin-react-hooks 7.1.1 has of its own
// (src/code-path-analysis), which react-hooks/rules-of-hooks drives node by node. It is an older
// copy of ESLint's, and these are the differences that show:
//
// - the right side of `&&` does not add the left side's end to the paths of a `??` around it
//   (make_logical_right): in `(a && b) ?? c` there is no path from `a` to `c`;
// - a `yield` may throw like a call, and is not a place where the generator can return or throw
//   (make_yield);
// - the first throwable node forks the path only in a `try` block, not in a `catch` with a
//   `finally` (make_first_throwable_path_in_try_or_catch_block);
// - unreachable segments have no events.
//
// The rule gets the events of a node as it walks the tree, so it sees the segments as they are at
// that moment: a segment of an enclosing code path has no next segments yet. `an` is that state.
@[heap]
pub struct ReactAnalyzer {
mut:
	a Analyzer
}

pub fn new_react_analyzer(t &estree.EsTree) &ReactAnalyzer {
	return &ReactAnalyzer{
		a: Analyzer{
			t:     unsafe { t }
			react: true
		}
	}
}

// step enters or leaves a node (enterNode, leaveNode) and returns the code path events of it: the
// start and the end of a code path and of a reachable segment, in order.
pub fn (mut r ReactAnalyzer) step(step estree.Step) []Event {
	r.a.an.events.clear()
	if step.leave {
		r.a.leave_node(step.node)
	} else {
		r.a.enter_node(step.node)
	}
	return r.a.an.events.filter(it.kind in [.code_path_start, .code_path_end, .segment_start,
		.segment_end])
}

// analysis is the state of the segments and code paths after the last step.
pub fn (r &ReactAnalyzer) analysis() &Analysis {
	return &r.a.an
}
