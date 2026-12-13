// V bug: the table of hashes and indices (`metas`) of a map that grew by `cached_rehash` is
// allocated as memory with pointers (`vcalloc`; every other allocation of it is noscan). The
// collector reads each (hash, index) pair of u32 as an address: with the heap at 0x1_0000_0000 or
// 0x3_0000_0000, where macOS puts it, the pairs with the index 1 or 3 keep objects at random in
// memory, and a program with many maps never frees most of what it allocates. The kind of Boehm's
// objects without pointers is 0. Found in veslint on macOS, which took 6.5 GB where Linux takes 1.
// expected: new: 0
// expected: grown: 0
fn C.GC_get_kind_and_size(p voidptr, size &usize) int
fn C.GC_base(p voidptr) voidptr

// metas_kind is the kind of the collector of the map's metas: the pointer of its data that is not
// its keys or its values, the last one of the three (map_d_v3_backend.v, VMapData).
fn metas_kind(m &map[int]int) int {
	unsafe {
		data := *(&&voidptr(m))
		return C.GC_get_kind_and_size(C.GC_base(data[11]), nil)
	}
}

fn main() {
	mut m := map[int]int{}
	m[0] = 0
	println('new: ${metas_kind(&m)}')
	for i in 1 .. 1000 {
		m[i] = i
	}
	println('grown: ${metas_kind(&m)}')
}
