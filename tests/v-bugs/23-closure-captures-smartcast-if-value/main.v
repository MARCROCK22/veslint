// V bug: a closure captures a variable whose value is an `if` expression with a smartcast of a sum
// type (`options := if value is map[string]int { value.clone() } else { … }`) with the sum type
// instead of the map: the C backend panics at `key in options` ("non-map membership reached C
// backend"), and other uses make C that does not compile. Found in rules/import_x_extensions.v.
// expected: true
type Value = int | map[string]int

fn matcher(value Value) fn (string) bool {
	options := if value is map[string]int { value.clone() } else { map[string]int{} }
	return fn [options] (key string) bool {
		return key in options
	}
}

fn main() {
	println(matcher(Value({
		'a': 1
	}))('a'))
}
