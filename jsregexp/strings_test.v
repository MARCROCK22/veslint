module jsregexp

const half = [u8(0xed), 0xa0, 0xbd].bytestr() // \ud83d

fn test_case_of_strings() {
	assert lower_case('ABC') == 'abc'
	assert lower_case('İ') == 'i̇'
	assert lower_case('K') == 'k'
	assert lower_case('ΑΣ ΑΣΑ') == 'ας ασα'
	assert upper_case('straße') == 'STRASSE'
	assert upper_case('ŉ') == 'ʼN'
	assert lower_case(half + 'A') == half + 'a'
	assert upper_first('étÉ') == 'ÉtÉ'
	assert upper_first('ßa') == 'SSa'
	assert upper_first('𐐨a') == '𐐨a' // two units, each without case
	assert upper_first('') == ''
	assert lower_first('Éa') == 'éa'
}

fn test_starts_with_upper_case() {
	for s in ['A', 'Éa', '_a', '漢', '𐐨', '1', half] {
		assert starts_with_upper_case(s), s
	}
	for s in ['', 'a', 'é', 'ǆ', 'ß', 'ǅ'] {
		assert !starts_with_upper_case(s), s
	}
}

fn test_units_of_strings() {
	assert units_of_string('a€😀') == [u16(`a`), 0x20ac, 0xd83d, 0xde00]
	assert units_of_string(half + 'a') == [u16(0xd83d), `a`]
	assert string_of_units([u16(0xd83d), `a`]) == half + 'a'
	assert string_of_units([u16(0xd83d), 0xde00]) == '😀'
	assert characters('a😀' + half + 'é') == ['a', '😀', half, 'é']
}

fn test_runes_of_strings() {
	low := string_of_units([u16(0xde00)])
	assert runes_of_string('a€😀퟿').map(u32(it)) == [u32(`a`), 0x20ac, 0x1f600, 0xd7ff]
	assert runes_of_string('퟿' + half + 'a').map(u32(it)) == [u32(0xd7ff), 0xd83d, `a`]
	assert runes_of_string('') == []rune{}
	assert string_of_runes([rune(0xd83d), `a`, rune(0x1f600)]) == half + 'a😀'
	assert string_of_runes([rune(0xd83d), rune(0xde00)]) == '😀'
	assert string_of_runes([rune(0xde00), rune(0xd83d)]) == low + half
	assert string_of_runes([]rune{}) == ''
	// A regular expression with `u` reads half of a pair as one character.
	dot := regexp_compile('^.$')!
	assert regexp_test(dot, half)!
	assert !regexp_test(dot, half + low + 'a')!
}

fn test_well_formed() {
	assert well_formed('a' + half) == 'a\ufffd'
	assert well_formed(half + string_of_units([u16(0xde00)])) == '😀'
	assert well_formed('é퟿😀') == 'é퟿😀' // U+D7FF starts with the byte of the surrogates
}

fn test_string_of_point() {
	assert string_of_point(`a`) == 'a'
	assert string_of_point(0xe9) == 'é'
	assert string_of_point(0x212a) == '\u212a'
	assert string_of_point(0x1f600) == '😀'
	assert string_of_point(0xd83d) == string_of_units([u16(0xd83d)])
	assert string_of_point(0xd83d) + string_of_point(0xde00) != '😀'
	assert well_formed(string_of_point(0xd83d) + string_of_point(0xde00)) == '😀'
}
