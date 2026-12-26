module acorn

import json2
import os

// The cases are what acorn 8.19.2 and @sveltejs/acorn-typescript 1.0.13 give inside the Svelte
// compiler (tools/acorn_diff.mjs with PIN): each message, from each place that raises it as far as
// the tests of both parsers go, and a tree with each kind of node.
fn test_acorn_cases() {
	cases := json2.decode[json2.Any](os.read_file(os.join_path(@VMODROOT, 'tests', 'acorn_cases.json'))!)!.as_array()
	assert cases.len > 500
	mut wrong := 0
	for item in cases {
		one := item.as_array()
		kind := one[0].str()
		text := one[2].str()
		mut got := describe(kind, text, one[1].bool())
		if kind != 'program' && got.starts_with('error ${text.len} ') {
			// The compiler says `unexpected_eof` there, whatever the parser said.
			got = 'error ${text.len} eof'
		}
		if got != one[3].str() {
			wrong++
			eprintln('${kind} ${one[1].bool()} ${text}\n  acorn ${one[3].str()}\n  port  ${got}')
		}
	}
	assert wrong == 0
}
