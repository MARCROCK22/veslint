// V bug: an `if` whose value is a field narrowed to the array variant of a recursive sum type, with
// the sum type itself in the other branch, is invalid C.
// expected: array 2
// expected: text
type Any = []Any | string

struct Holder {
	value Any
}

fn describe(h Holder) string {
	x := if h.value is []Any { h.value } else { Any('') }
	return if x is []Any { 'array ${x.len}' } else { 'text' }
}

fn main() {
	println(describe(Holder{ value: Any([Any('a'), Any('b')]) }))
	println(describe(Holder{ value: Any('a') }))
}
