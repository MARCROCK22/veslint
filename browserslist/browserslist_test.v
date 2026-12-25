module browserslist

import hash.crc32
import json2
import os
import time

// The queries of tests/browserslist_cases.txt select what browserslist does with them
// (tools/gen_browserslist_cases.mjs). BROWSERSLIST_CASES=FILE checks other cases.
fn test_cases() {
	file := os.getenv_opt('BROWSERSLIST_CASES') or {
		os.join_path(os.dir(@DIR), 'tests', 'browserslist_cases.txt')
	}
	now := time.parse_iso8601('2026-12-01T10:20:30Z')!.unix_milli()
	mut db := open()
	mut wrong := 0
	for line in os.read_file(file)!.trim_right('\n').split('\n') {
		fields := line.split('\t')
		value := json2.decode[json2.Any](fields[0])!
		queries := if value is []json2.Any { value.map(it.str()) } else { [value.str()] }
		mut found := 'error'
		if versions := db.browserslist(queries,
			path:              '/'
			env:               'production'
			mobile_to_desktop: fields[1] == 'desktop'
			now:               now
		)
		{
			text := versions.join(', ')
			found = if text.len <= 160 {
				text
			} else {
				'${versions.len} ${crc32.sum(text.bytes()):x} ${versions[0]}, ${versions.last()}'
			}
		}
		if found != fields[2] {
			wrong++
			if wrong <= 40 {
				eprintln('${fields[0]} ${fields[1]}\n  expected ${fields[2]}\n  found    ${found}')
			}
		}
	}
	assert wrong == 0
}

fn config_of(directory string, env string) string {
	mut db := open()
	config := db.load_config(path: directory, env: env) or { return 'error' }
	return if config.found { config.queries.join('|') } else { 'none' }
}

fn test_configurations() {
	root := os.join_path(os.temp_dir(), 'veslint-browserslist-${os.getpid()}')
	defer {
		os.rmdir_all(root) or {}
	}
	write := fn [root] (name string, text string) ! {
		os.mkdir_all(os.dir(os.join_path(root, name)))!
		os.write_file(os.join_path(root, name), text)!
	}
	write('.browserslistrc', '# all\nlast 2 versions, ie 11 # old\n\n[production staging]\n> 1%\nnot dead\n[ development ]\nchrome 100')!
	write('a/b/file.ts', '')!
	write('package/package.json', '{ "browserslist": { "production": ["chrome 1"], "defaults": "chrome 2" } }')!
	write('list/package.json', '{ "browserslist": ["chrome 1", "chrome 2"] }')!
	write('empty/package.json', '{ "browserslist": "", "name": "a" }')!
	write('typo/package.json', '{ "browserlist": "chrome 1" }')!
	write('numbers/package.json', '{ "browserslist": [1] }')!
	write('broken/package.json', '{ "browserslist": [')!
	write('both/package.json', '{ "browserslist": "chrome 1" }')!
	write('both/browserslist', 'chrome 2')!
	write('typed/.browserlistrc', 'chrome 2')!
	write('plain/browserslist', '[test]\nchrome 3')!
	write('twice/browserslist', '[test]\nchrome 3\n[test]\nchrome 4')!
	assert config_of(os.join_path(root, 'a', 'b'), 'production') == '> 1%|not dead'
	assert config_of(root, 'staging') == '> 1%|not dead'
	assert config_of(root, 'development') == 'chrome 100'
	assert config_of(root, 'other') == 'last 2 versions|ie 11'
	assert config_of(os.join_path(root, 'package'), 'production') == 'chrome 1'
	assert config_of(os.join_path(root, 'package', 'missing'), 'other') == 'chrome 2'
	assert config_of(os.join_path(root, 'list'), 'production') == 'chrome 1|chrome 2'
	assert config_of(os.join_path(root, 'empty'), 'production') == 'none'
	for name in ['typo', 'numbers', 'both', 'typed', 'twice'] {
		assert config_of(os.join_path(root, name), 'production') == 'error', name
	}
	assert config_of(os.join_path(root, 'broken'), 'production') == '> 1%|not dead'
	assert config_of(os.join_path(root, 'plain'), 'production') == ''

	write('pack/node_modules/browserslist-config-a/index.js', '\'use strict\'; // the queries\nmodule.exports = [\n\t\'chrome 50\', /* old */ "chrome 51",\n];\n')!
	write('pack/node_modules/browserslist-config-b/package.json', '{ "main": "./lib/main" }')!
	write('pack/node_modules/browserslist-config-b/lib/main.js', "module.exports = { defaults: ['chrome 1'], production: ['extends browserslist-config-a'] }")!
	write('pack/node_modules/@a/browserslist-config/package.json', '{ "exports": { ".": { "import": "./a.mjs", "require": "./a.json" } } }')!
	write('pack/node_modules/@a/browserslist-config/a.json', '["ie 10"]')!
	write('pack/node_modules/browserslist-config-c/index.js', 'module.exports = [].concat("chrome 50")')!
	write('pack/node_modules/browserslist-config-loop/index.js', "module.exports = ['extends browserslist-config-loop']")!
	write('pack/.browserslistrc', 'browserslist config')!
	write('pack/browserslist-stats.json', '{ "chrome": { "50": 10, "49": 5, "TP": null }, "op_mini": { "8": 3 } }')!
	mut db := open()
	pack := os.join_path(root, 'pack')
	for query, expected in {
		'extends browserslist-config-a':    'chrome 51, chrome 50'
		'extends browserslist-config-b':    'chrome 51, chrome 50'
		'extends @a/browserslist-config':   'ie 10'
		'extends browserslist-config-c':    'error'
		'extends browserslist-config-loop': 'error'
		'browserslist config':              'error'
		'> 4% in my stats':                 'chrome 50, chrome 49'
		'cover 12% in my stats':            'chrome 50, chrome 49'
		'>= 0% in my stats':                'chrome 50, chrome 49, op_mini all'
	} {
		found := (db.browserslist([query], path: pack, env: 'production') or { ['error'] }).join(', ')
		assert found == expected, query
	}
}
