module globs

import json2
import os

// What the minimatch and the is-glob of eslint-plugin-import-x say of many patterns
// (tools/gen_minimatch_cases.mjs).
fn test_minimatch_cases() {
	raw := os.read_file(os.getenv_opt('MINIMATCH_CASES') or {
		os.join_path(@VMODROOT, 'tests', 'minimatch_cases.json')
	})!
	root := json2.decode[json2.Any](raw)!.as_map()
	paths := root['paths']!.as_array().map(it.str())
	lists := root['options']!.as_array().map(it.as_map())
	mut failures := []string{}
	for item in root['patterns']!.as_array() {
		entry := item.as_array()
		pattern := entry[0].str()
		if is_glob(pattern) != entry[1].bool() {
			failures << 'is_glob(`${pattern}`): is-glob says ${entry[1].bool()}'
		}
		for i, result in entry[2].as_array() {
			list := lists[i].clone()
			if result is json2.Null {
				continue
			}
			matcher := new_minimatch(pattern, MinimatchOptions{
				dot:                     'dot' in list
				nocomment:               'nocomment' in list
				match_base:              'matchBase' in list
				nocase:                  'nocase' in list
				nonegate:                'nonegate' in list
				nobrace:                 'nobrace' in list
				noglobstar:              'noglobstar' in list
				noext:                   'noext' in list
				flip_negate:             'flipNegate' in list
				partial:                 'partial' in list
				windows_paths_no_escape: 'windowsPathsNoEscape' in list
				// the cases were made on Linux
				windows:                 false
			}) or {
				if result !is string {
					failures << 'pattern `${pattern}`, options ${list}: ${err.msg()}'
				}
				continue
			}
			if result is string {
				failures << 'pattern `${pattern}`, options ${list}: minimatch throws'
				continue
			}
			wanted := result.as_array().map(it.int())
			for j, path in paths {
				if matcher.matches(path) != (j in wanted) {
					failures << 'pattern `${pattern}`, options ${list}, path `${path}`: minimatch says ${j in wanted}'
					break
				}
			}
		}
	}
	assert failures.len == 0, '${failures.len} failures:\n' + failures#[..40].join('\n')
}
