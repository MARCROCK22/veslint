module jsregexp

import json2
import os

// The cases come from tools/gen_regexp_sets_cases.mjs: what `new RegExp(pattern, flags).test(text)`
// gives in V8 for each pattern of the `v` mode and text.
fn test_sets_match_v8() {
	raw := os.read_file(os.join_path(@VMODROOT, 'tests', 'regexp_sets_cases.json')) or { panic(err) }
	data := (json2.decode[json2.Any](raw) or { panic(err) }).as_map()
	texts := (data['texts'] or { panic('no texts') }).as_array().map(it.str())
	mut wrong := []string{}
	mut checked := 0
	for item in data['cases'] or { panic('no cases') }.as_array() {
		entry := item.as_map()
		pattern := entry['pattern'] or { panic('no pattern') }.str()
		flags := entry['flags'] or { panic('no flags') }.str()
		matches := entry['matches'] or { panic('no matches') }.str()
		regex := js_regex_new(pattern, flags) or { panic('/${pattern}/${flags}: ${err.msg()}') }
		for i, text in texts {
			got := regex.test(units_of_string(text)) or { panic('/${pattern}/${flags}: ${err.msg()}') }
			if got != (matches[i] == `1`) {
				wrong << '/${pattern}/${flags} on `${text}`: ${got}'
			}
			checked++
		}
	}
	assert wrong == []string{}
	assert checked >= 3000
}
