module tsgo

import json2
import os

// The first error of ESLint's parser for many codes: what typescript-estree throws
// (tools/gen_syntax_error_cases.mjs).
fn test_syntax_error_cases() {
	root := json2.decode[json2.Any](os.read_file(os.join_path(@VMODROOT, 'tests', 'syntax_error_cases.json'))!)!.as_map()
	mut failures := []string{}
	for item in root['cases']!.as_array() {
		entry := item.as_array()
		code := entry[0].str()
		errors := syntax_errors(code, entry[1].bool())
		got := if errors.len == 0 { 'no error' } else { '${errors[0].pos}: ${errors[0].text}' }
		wanted := if entry[2] is json2.Null { 'no error' } else { '${entry[3].int()}: ${entry[2].str()}' }
		if got != wanted {
			failures << '${code}\n  ESLint:  ${wanted}\n  veslint: ${got}'
		}
	}
	assert failures.len == 0, '${failures.len} differences:\n${failures.join('\n')}'
}
