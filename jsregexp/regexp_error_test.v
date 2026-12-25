module jsregexp

import json2
import os

// The cases come from tools/gen_regexp_error_cases.mjs: the reason V8 gives for patterns it does not
// take, without flags, with `u` and with `v`.
fn test_regexp_error_cases() {
	path := os.join_path(@VMODROOT, 'tests', 'regexp_error_cases.json')
	cases := json2.decode[json2.Any](os.read_file(path)!)!.as_array()
	assert cases.len > 1000
	mut wrong := []string{}
	for item in cases {
		values := item.as_array()
		pattern := values[0].str()
		for i, flags in ['', 'u', 'v'] {
			reason := values[i + 1].str()
			expected := if reason == '' {
				''
			} else {
				'Invalid regular expression: /${pattern}/${flags}: ${reason}'
			}
			given := regexp_error(pattern, flags)
			if given != expected {
				wrong << '/${pattern}/${flags}\n  V8:      ${expected}\n  veslint: ${given}'
			}
		}
	}
	assert wrong.len == 0, '${wrong.len} wrong:\n${wrong[..if wrong.len < 40 {
		wrong.len
	} else {
		40
	}].join('\n')}'
}

fn test_regexp_error_flags() {
	assert regexp_error('a', 'gg') == "Invalid flags supplied to RegExp constructor 'gg'"
	assert regexp_error('a', 'uv') == "Invalid flags supplied to RegExp constructor 'uv'"
	assert regexp_error('(', 'ig') == 'Invalid regular expression: /(/gi: Unterminated group'
}
