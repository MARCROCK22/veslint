module jsregexp

import json2
import os

// The cases come from tools/gen_regexp_search_cases.mjs: what `new RegExp(pattern, flags).exec(text)`
// gives in V8: the index of the match and the texts of the match and its captures.
fn test_search_matches_v8() {
	raw := os.read_file(os.join_path(@VMODROOT, 'tests', 'regexp_search_cases.json')) or { panic(err) }
	mut wrong := []string{}
	mut checked := 0
	for item in (json2.decode[json2.Any](raw) or { panic(err) }).as_array() {
		entry := item.as_array()
		pattern, flags, text := entry[0].str(), entry[1].str(), entry[2].str()
		regex := js_regex_new(pattern, flags) or { panic(err) }
		mut got := 'null'
		units := units_of_string(text)
		input := if regex.unicode { utf16_code_points(units) } else { units.map(u32(it)) }
		slots := regex.match_at(input, 0, false) or { panic('/${pattern}/${flags}: ${err.msg()}') }
		if slots.len > 0 {
			mut before := []u16{}
			for c in input[..slots[0]] {
				append_utf16(mut before, c)
			}
			mut parts := [json2.Any(before.len)]
			for i := 0; i < slots.len; i += 2 {
				if slots[i] < 0 || slots[i + 1] < 0 {
					parts << json2.Any(json2.null)
					continue
				}
				mut part := []u16{}
				for c in input[slots[i]..slots[i + 1]] {
					append_utf16(mut part, c)
				}
				parts << json2.Any(string_of_units(part))
			}
			got = json2.Any(parts).json_str()
		}
		if got != entry[3].json_str() {
			wrong << '/${pattern}/${flags} on `${text}`: ${got}, not ${entry[3].json_str()}'
		}
		checked++
	}
	assert wrong.len == 0, '${wrong.len} wrong:\n' + wrong#[..40].join('\n')
	assert checked >= 1000
}

// Only backreferences can make a search too long, and it ends.
fn test_search_that_takes_too_long() {
	regex := js_regex_new('^(?:(a*)(a*)(a*)(a*)(a*)(a*)\\6\\5\\4\\3\\2\\1)+b$', '') or { panic(err) }
	mut m := RxMatcher{
		prog:      regex.prog
		input:     []u32{len: 1001, init: u32(`a`)}
		max_steps: 1000000
	}
	if _ := m.search(0, false) {
		assert false, 'expected the limit of steps'
	} else {
		assert err.msg().contains('takes too long')
	}
}
