// A local variable called `index` in a function that also has an array with `len:` whose items V sets in a
// loop (arrays, maps, strings): after it, `index` is taken for the implicit `index` of the array's `init:`.
// The C reads the map as a C array and does not compile. With another name, or with items that are just
// zeroed (`[]int{len: 2}`), it works.
// expected: 3
fn main() {
	mut index := map[int]int{}
	index[7] = 1
	list := [][]int{len: 2}
	println(index[7] + list.len)
}
