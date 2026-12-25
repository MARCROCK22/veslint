module collation

import os
import strconv

// The cases come from tools/gen_collation_cases.mjs: strings sorted by Node's localeCompare
// (tests/collation_cases.txt). compare must give, for each string and the `window` strings after
// it and for `far` pairs chosen by the LCG of the generator, in both orders, what their order in
// the file gives (which the generator checked against localeCompare).

struct CaseFile {
	strings []string
	rank    []int
	window  int
	far     int
	seed    u32
}

fn read_cases() CaseFile {
	raw := os.read_file(os.join_path(@VMODROOT, 'tests', 'collation_cases.txt')) or { panic(err) }
	mut strings := []string{}
	mut rank := []int{}
	mut window := 0
	mut far := 0
	mut seed := u32(0)
	for line in raw.split('\n') {
		if line == '' {
			continue
		}
		if line.starts_with('#') {
			if line.starts_with('# window ') {
				fields := line.replace(',', '').replace(':', '').split(' ')
				window = fields[2].int()
				far = fields[4].int()
				seed = u32(fields[6].u64())
			}
			continue
		}
		strings << unescape(line[1..])
		rank << if line[0] == `=` { rank[rank.len - 1] } else { rank.len }
	}
	return CaseFile{
		strings: strings
		rank:    rank
		window:  window
		far:     far
		seed:    seed
	}
}

// unescape reads `\u{X}` as the WTF-8 bytes of code point X (3 bytes for a lone surrogate).
fn unescape(s string) string {
	if !s.contains('\\') {
		return s
	}
	mut out := []u8{cap: s.len}
	mut i := 0
	for i < s.len {
		if s[i] == `\\` {
			end := s.index_after('}', i) or { panic(s) }
			cp := u32(strconv.parse_uint(s[i + 3..end], 16, 32) or { panic(s) })
			if cp < 0x80 {
				out << u8(cp)
			} else if cp < 0x800 {
				out << u8(0xc0 | (cp >> 6))
				out << u8(0x80 | (cp & 0x3f))
			} else if cp < 0x10000 {
				out << u8(0xe0 | (cp >> 12))
				out << u8(0x80 | ((cp >> 6) & 0x3f))
				out << u8(0x80 | (cp & 0x3f))
			} else {
				out << u8(0xf0 | (cp >> 18))
				out << u8(0x80 | ((cp >> 12) & 0x3f))
				out << u8(0x80 | ((cp >> 6) & 0x3f))
				out << u8(0x80 | (cp & 0x3f))
			}
			i = end + 1
			continue
		}
		out << s[i]
		i++
	}
	return out.bytestr()
}

fn hex_points(s string) string {
	return code_points(s).map('${it:04X}').join(' ')
}

fn sign(n int) int {
	return if n < 0 {
		-1
	} else if n > 0 {
		1
	} else {
		0
	}
}

fn test_compare_like_node() {
	c := read_cases()
	assert c.strings.len > 100000
	assert c.window > 0 && c.far > 0
	mut failures := []string{}
	mut pairs := 0
	check := fn [c] (i int, j int, mut failures []string) {
		want := sign(c.rank[i] - c.rank[j])
		got := compare(c.strings[i], c.strings[j])
		back := compare(c.strings[j], c.strings[i])
		if got != want || back != -want {
			failures << '[${hex_points(c.strings[i])}] vs [${hex_points(c.strings[j])}]: ${got} (back ${back}), Node ${want}'
		}
	}
	for i in 0 .. c.strings.len {
		for d in 1 .. c.window + 1 {
			if i + d < c.strings.len {
				check(i, i + d, mut failures)
				pairs++
			}
		}
	}
	mut state := c.seed
	for _ in 0 .. c.far {
		state = state * 1103515245 + 12345
		i := int((state >> 8) % u32(c.strings.len))
		state = state * 1103515245 + 12345
		j := int((state >> 8) % u32(c.strings.len))
		check(i, j, mut failures)
		pairs++
	}
	if failures.len > 0 {
		eprintln('${failures.len} of ${pairs} pairs differ from Node:')
		for f in failures[..if failures.len < 60 { failures.len } else { 60 }] {
			eprintln('  ${f}')
		}
	}
	assert failures.len == 0
}

// Strings that are not ASCII and ASCII strings compare the same way: the fast way of two ASCII
// strings agrees with their collation elements.
fn test_ascii_fast_path_agrees_with_elements() {
	t := tables()
	mut strings := []string{}
	for a in 0 .. 128 {
		strings << [u8(a)].bytestr()
		for b in [u8(`a`), `A`, `-`] {
			strings << [u8(a), b].bytestr()
		}
	}
	for a in strings {
		for b in strings {
			mut ca := t.fcd(code_points(a))
			mut cb := t.fcd(code_points(b))
			slow := t.root.compare_elements(t.root.elements(mut ca, 0), t.root.elements(mut cb, 0))
			assert compare_ascii(a, b) == slow, '${a.bytes()} vs ${b.bytes()}'
		}
	}
}

fn test_code_points_wtf8() {
	assert code_points('a\xed\xa0\x80b') == [u32(`a`), 0xd800, `b`]
	assert code_points('\xed\xa0\xbd\xed\xb8\x80') == [u32(0x1f600)]
	assert code_points('\xed\xb8\x80\xed\xa0\xbd') == [u32(0xde00), 0xd83d]
	assert code_points('\xf0\x9f\x98\x80') == [u32(0x1f600)]
}

// --- The locales. ---

// The cases of the locales come from tools/gen_collation_locale_cases.mjs, which says what the lines of
// tests/collation_locale_cases.txt are. COLLATION_LOCALE_CASES is another file with more of them.

fn locale_cases() []string {
	own := os.join_path(@VMODROOT, 'tests', 'collation_locale_cases.txt')
	path := os.getenv_opt('COLLATION_LOCALE_CASES') or { own }
	return os.read_lines(path) or { panic(err) }.filter(!it.starts_with('#'))
}

// sorted_places are the places of the strings in the order of a collator.
// sorted_places is the places of the strings in order, by the same merges as in the generator. Another way
// to sort may give another order, because that of ICU is not always one: with `kn`, `𝟎𝟎` and `𝟎` are equal
// to `0`, and not to each other.
fn sorted_places(collator &Collator, strings []string) []int {
	mut places := []int{len: strings.len, init: index}
	mut merged := []int{len: strings.len}
	for width := 1; width < places.len; width *= 2 {
		for start := 0; start < places.len; start += 2 * width {
			middle := if start + width < places.len { start + width } else { places.len }
			end := if middle + width < places.len { middle + width } else { places.len }
			mut i := start
			mut j := middle
			for k in start .. end {
				if i < middle && (j == end
					|| collator.compare(strings[places[i]], strings[places[j]]) <= 0) {
					merged[k] = places[i]
					i++
				} else {
					merged[k] = places[j]
					j++
				}
			}
		}
		places = merged.clone()
	}
	return places
}

fn test_orders_like_node() {
	base := read_cases().strings
	mut orders := 0
	mut failures := []string{}
	for line in locale_cases() {
		fields := line.split('\t')
		if fields[0] != 'o' {
			continue
		}
		orders++
		locale := fields[1]
		step := fields[2].int()
		mut strings := []string{}
		for i := fields[3].int(); i < base.len; i += step {
			strings << base[i]
		}
		strings << fields[5..].map(unescape(it))
		collator := new_collator([locale])
		places := sorted_places(collator, strings)
		mut digests := []string{}
		eighth := (places.len + 7) / 8
		mut start := 0
		for start < places.len {
			mut digest := u32(0x811c9dc5)
			for i in start .. if start + eighth < places.len { start + eighth } else { places.len } {
				equal := i > 0 && collator.compare(strings[places[i - 1]], strings[places[i]]) == 0
				digest = (digest ^ u32(places[i] * 2 + if equal { 1 } else { 0 })) * 16777619
			}
			digests << '${digest:08x}'
			start += eighth
		}
		if digests.join(' ') != fields[4] {
			// The order, for a look at it: each string after how it compares with the one before.
			path := os.join_path(os.temp_dir(), 'collation-${locale}.txt')
			mut lines := []string{cap: places.len}
			for i, place in places {
				before := strings[places[if i > 0 { i - 1 } else { 0 }]]
				lines << '${collator.compare(before, strings[place])}\t${hex_points(strings[place])}'
			}
			os.write_lines(path, lines) or { panic(err) }
			failures << '${locale}: ${digests.join(' ')}, Node ${fields[4]}: the order is in ${path}'
		}
	}
	for failure in failures {
		eprintln(failure)
	}
	assert orders > 120
	assert failures.len == 0
}

fn test_choices_like_node() {
	mut choices := 0
	mut failures := []string{}
	for line in locale_cases() {
		fields := line.split('\t')
		if fields[0] != 'l' {
			continue
		}
		choices++
		locales := fields[1].split(' ')
		got := chosen_locale(locales)
		if got != fields[2] {
			failures << '[${fields[1]}]: ${got}, Node ${fields[2]}'
		}
	}
	if failures.len > 0 {
		eprintln('${failures.len} of ${choices} choices differ from Node:')
		for failure in failures[..if failures.len < 80 { failures.len } else { 80 }] {
			eprintln('  ${failure}')
		}
	}
	assert choices > 2000
	assert failures.len == 0
}

fn chosen_locale(locales []string) string {
	collator := new_collator(locales)
	if collator.range_error != '' {
		return collator.range_error
	}
	mut tags := []LocaleTag{}
	for locale in locales {
		tags << locale_tag(locale) or { panic(locale) }
	}
	resolved := resolve(tags)
	// Node says `default` too of the type that is the one of the locale without it.
	plain := resolve([locale_tag(resolved.locale) or { panic(resolved.locale) }])
	kind := if resolved.tailoring == plain.tailoring { 'default' } else { resolved.collation }
	case_first := match collator.case_first {
		.off { 'false' }
		.lower { 'lower' }
		.upper { 'upper' }
	}
	return '${resolved.locale.trim_string_right('-posix')} ${kind} ${collator.numeric} ${case_first}'
}

fn test_the_default_locale() {
	collator := new_collator([])
	assert collator.compare('résumé', 'Resume') == 1
	assert collator.compare('a', 'B') == -1
}

fn test_the_error_of_a_locale() {
	for locales, message in {
		'':               'Incorrect locale information provided'
		'e':              'Incorrect locale information provided'
		'en_US':          'Incorrect locale information provided'
		'en,not a one':   'Incorrect locale information provided'
		'de--x':          'Incorrect locale information provided'
		'de-latn-de-abc': 'Incorrect locale information provided'
		'de-':            'Invalid language tag: de-'
		'en-US-':         'Invalid language tag: en-us-'
		'de-DE,DE-u':     'Invalid language tag: de-u'
		'de-1996-1996':   'Invalid language tag: de-1996-1996'
		'de-X-é':         'Invalid language tag: de-X-Ã©'
		'de-x-a':         ''
	} {
		assert new_collator(locales.split(',')).range_error == message, locales
	}
}

// What Node answers where the order of ICU depends on where the comparison starts and on its table for Latin.
fn test_pairs_that_are_not_in_one_order() {
	for locale, pairs in {
		'tr':      [['Ç', 'ć\u0327', '1'], ['ç\u035e', 'Ĉ\u0327\u093c', '1'],
			['ć\u0327', 'd', '-1']]
		'az':      [['Ç', 'ć\u0327', '1']]
		'de':      [['Ç', 'ć\u0327', '-1']]
		'en-u-kn': [['𝟎𝟎', '𝟎', '1'], ['𝟎𝟎', '0', '0'], ['𝟎', '0', '0'],
			['००', '०', '0']]
		'da-u-kn': [['००', '०', '1'], ['00', '0', '0']]
		'ja-u-kn': [['８３', '８Z', '1'], ['８３', '９', '1'], ['००', '०', '1']]
	} {
		collator := new_collator([locale])
		for pair in pairs {
			assert collator.compare(pair[0], pair[1]).str() == pair[2], '${locale}: ${pair}'
		}
	}
}
