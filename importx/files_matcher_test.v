module importx

import json2
import os

// Which files a tsconfig.json has: tests/files_matcher_cases.json has what get-tsconfig answers
// (tools/gen_files_matcher_cases.mjs). FILES_MATCHER_CASES names another file.
fn test_files_matcher() {
	$if !linux {
		// The cases tell the case of the names apart.
		return
	}
	file := os.getenv_opt('FILES_MATCHER_CASES') or {
		os.join_path(os.dir(os.dir(@FILE)), 'tests', 'files_matcher_cases.json')
	}
	data := json2.decode[json2.Any](os.read_file(file)!)!.as_map()
	names := data['files']!.as_array().map(it.str())
	above := os.join_path(os.temp_dir(), 'files_matcher_${os.getpid()}')
	root := os.join_path(above, 'project')
	os.mkdir_all(root)!
	defer {
		os.rmdir_all(above) or {}
	}
	config := os.join_path(root, 'tsconfig.json')
	mut problems := []string{}
	for item in data['cases']!.as_array() {
		text := json2.encode(item.as_array()[0])
		wanted := item.as_array()[1].as_array().map(names[it.int()])
		os.write_file(config, text)!
		mut files := &Files{}
		matcher := new_files_matcher(config, mut files)!
		got := names.filter(matcher.matches(os.norm_path(os.join_path(root, it))))
		if got != wanted {
			problems << '${text}: ${got}, and get-tsconfig says ${wanted}'
		}
	}
	assert problems.len == 0, '${problems.len} differences:\n' + problems#[..40].join('\n')
}
