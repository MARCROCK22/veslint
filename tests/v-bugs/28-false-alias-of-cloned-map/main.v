// V bug: writing in a clone of a map whose values are a sum type with a map, with values of another
// map narrowed in the loop, is refused: "aliases mutable data".
// expected: 2
type Any = int | map[string]Any | string

fn merged(first map[string]Any, second map[string]Any) map[string]Any {
	mut out := first.clone()
	for key, value in second {
		if value is string {
			out.delete(key)
			continue
		}
		out[key] = value
	}
	return out
}

fn main() {
	first := {
		'a': Any(1)
		'b': Any(2)
	}
	second := {
		'a': Any('')
		'c': Any(map[string]Any{})
	}
	println(merged(first, second).len)
}
