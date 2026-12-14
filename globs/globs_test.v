module globs

import json2
import os

fn int_list(value json2.Any) []int {
	return value.as_array().map(it.int())
}

// What ESLint's @eslint/config-array and minimatch say of many patterns
// (tools/gen_ignore_cases.mjs).
fn test_ignore_cases() {
	raw := os.read_file(os.getenv_opt('IGNORE_CASES') or {
		os.join_path(@VMODROOT, 'tests', 'ignore_cases.json')
	})!
	root := json2.decode[json2.Any](raw)!.as_map()
	paths := root['paths']!.as_array().map(it.str())
	files := paths[..root['files']!.int()]
	mut failures := []string{}
	for item in root['patterns']!.as_array() {
		pattern := item.as_array()[0].str()
		wanted := int_list(item.as_array()[1])
		glob := new_glob(pattern) or {
			failures << '${pattern}: ${err.msg()}'
			continue
		}
		for i, path in paths {
			if glob.matches(path) != (i in wanted) {
				failures << 'pattern `${pattern}`, path `${path}`: minimatch says ${i in wanted}'
				break
			}
		}
	}
	for item in root['lists']!.as_array() {
		patterns := item.as_array()[0].as_array().map(it.str())
		wanted := int_list(item.as_array()[1])
		mut ignores := new_ignores(patterns) or {
			failures << '${patterns}: ${err.msg()}'
			continue
		}
		for i, path in files {
			if ignores.ignores(path) != (i in wanted) {
				failures << 'ignores ${patterns}, file `${path}`: ESLint says ${i in wanted}'
				break
			}
		}
	}
	for item in root['objects']!.as_array() {
		object := item.as_array()
		wanted := int_list(object[2])
		mut elements := []Files{}
		for element in object[0].as_array() {
			elements << new_files(if element is []json2.Any {
				element.map(it.str())
			} else {
				[element.str()]
			})!
		}
		ignores := new_ignores(object[1].as_array().map(it.str()))!
		for i, path in files {
			got := elements.any(it.matches(path)) && !ignores.matches(path)
			if got != (i in wanted) {
				failures << 'files ${object[0]}, ignores ${object[1]}, file `${path}`: ESLint says ${i in wanted}'
				break
			}
		}
	}
	assert failures.len == 0, '${failures.len} differences:\n${failures#[..40].join('\n')}'
}

fn test_brace_expand() {
	assert brace_expand('a{b,c{d,e}}f') == ['abf', 'acdf', 'acef']
	assert brace_expand('{01..03}') == ['01', '02', '03']
	assert brace_expand('a{b}c') == ['a{b}c']
	assert brace_expand('{1..200000}').len == expansion_max
}
