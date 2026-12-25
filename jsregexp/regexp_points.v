module jsregexp

// exec_points is exec on a text that is already what the regular expression reads: its code points
// in the `u` and `v` modes (`unicode`), its UTF-16 units without them. A caller that runs many regular
// expressions on one text prepares it once; the indexes of the result are of `input`.
pub fn (r &JsRegex) exec_points(input []u32, from int) !(bool, int, int) {
	mut m := RxMatcher{
		prog:  r.prog
		input: input
	}
	mut slots := []int{len: r.prog.slots, init: -1}
	first := r.prog.insts[0]
	// A pattern that starts with `^` only matches at the start of the text.
	last := if first.op == .start_ && !first.multiline { 0 } else { input.len }
	for start in from .. last + 1 {
		for i in 0 .. slots.len {
			slots[i] = -1
		}
		if m.run(0, start, mut slots) {
			return true, start, m.end
		}
		if m.aborted {
			return error('the regular expression takes too long')
		}
	}
	return false, 0, 0
}
