// An `if` whose branches are options, as an argument: the temporary of the `if` gets the type of the
// payload (`json2.Any`) when it is a sum type of another module, and the C does not compile.
// With a sum type of the same module it works.
// expected: true
// expected: false
import json2

fn has_value(x ?json2.Any) bool {
	return x != none
}

fn check(options []json2.Any) bool {
	return has_value(if options.len > 0 { ?json2.Any(options[0]) } else { ?json2.Any(none) })
}

fn main() {
	println(check([json2.Any('a')]))
	println(check([]))
}
