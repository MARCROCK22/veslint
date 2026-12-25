module packed

// What tools/packed.mjs writes: 'A' is 0, the sixth bit (`g` is 32) says that the number goes on.
fn test_numbers() {
	mut r := reader('AfgB\ng\nB')
	assert r.num() == 0
	assert r.num() == 31
	assert r.num() == 32
	assert r.signed() == 16
}

fn test_ranges() {
	// [65, 90], [97, 122] with the values 1 and 2.
	r := ranges('ChCZBGZC', true)
	assert r.starts == [u32(65), 97]
	assert r.ends == [u32(90), 122]
	assert r.values == [u8(1), 2]
	assert r.has(65) && r.has(90) && r.has(100)
	assert !r.has(64) && !r.has(91) && !r.has(123)
	assert r.index(97) == 1
}
