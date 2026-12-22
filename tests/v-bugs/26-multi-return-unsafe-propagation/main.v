// V bug: the declaration of the values of a function that returns several and can fail, with the
// call and its `!` (or its `or`) inside an `unsafe` block, is invalid C ("invalid initializer").
// Outside the block, `unsafe { pair(ok) }!`, the `!` works.
// expected: 1 one
// expected: no pair
fn pair(ok bool) !(int, string) {
	if !ok {
		return error('no pair')
	}
	return 1, 'one'
}

fn run(ok bool) ! {
	n, s := unsafe { pair(ok)! }
	println('${n} ${s}')
}

fn main() {
	run(true) or { println(err) }
	run(false) or { println(err) }
}
