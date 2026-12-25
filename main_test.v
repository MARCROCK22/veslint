module main

import json2
import os
import time
import treesitter { Ident }
import offsets
import rules
import tsgo
import svelte

// ---- main_test.v ----

fn read_app() string {
	raw := os.read_file(os.join_path(@VMODROOT, 'app.ts')) or { panic(err) }
	src, _ := offsets.strip_bom(raw)
	return src
}

fn declared(src string) []Ident {
	p := treesitter.new_parser() or { panic(err) }
	defer {
		p.close()
	}
	tree := p.parse(src) or { panic(err) }
	defer {
		treesitter.rows_free(tree)
	}
	return p.identifiers(tree, src, false) or { panic(err) }
}

fn test_unescape_leading_underscores() {
	// tsgo stores `__x` as `___x` (TypeScript's escaping for symbol names).
	assert unescape_leading_underscores('___filename') == '__filename'
	assert unescape_leading_underscores('____three') == '___three'
	assert unescape_leading_underscores('__type') == '__type'
	assert unescape_leading_underscores('_uno') == '_uno'
	assert unescape_leading_underscores('x') == 'x'
}

// With a real tsgo: if byte offsets were sent instead of UTF-16 ones, up to `fiesta` it would
// "work by chance" and the invariant of step 8 must catch it at `x`.
fn test_invariant_detects_bytes_sent_instead_of_utf16() {
	src := read_app()
	idents := declared(src)
	utf16, display := offsets.utf16_positions(src, idents)
	file := os.join_path(@VMODROOT, 'app.ts')
	cfg := os.join_path(@VMODROOT, 'tsconfig.json')
	mut client := tsgo.start(os.join_path(@VMODROOT, tsgo.rel_path), @VMODROOT, 10 * time.second) or {
		panic(err)
	}
	defer {
		client.shutdown()
	}
	_ = client.initialize() or { panic(err) }
	snap := client.create_snapshot([cfg]) or { panic(err) }
	project := snap.projects[0].handle
	good := FileWork{
		path:     'app.ts'
		abs_path: file
		tsconfig: cfg
		idents:   idents
		offsets:  utf16
		display:  display
	}
	check_invariant(good, client.symbols_at(snap.snapshot, project, file, utf16) or { panic(err) },
		false) or { panic(err) }
	byte_offsets := idents.map(it.start_byte)
	bad := FileWork{
		...good
		offsets: byte_offsets
	}
	check_invariant(bad, client.symbols_at(snap.snapshot, project, file, byte_offsets) or {
		panic(err)
	}, false) or {
		assert err.msg().contains('`x`')
		return
	}
	assert false, 'the invariant should have caught the mismatch'
}

fn test_tsv_field() {
	assert tsv_field('a\tb\nc\\d\re') == 'a\\tb\\nc\\\\d\\re'
	assert tsv_field('unchanged') == 'unchanged'
	// A lone surrogate (U+DC4D), and a character of the same first byte (U+D7A3).
	assert tsv_field([u8(`'`), 0xed, 0xb1, 0x8d, `'`].bytestr()) == "'\uFFFD'"
	assert tsv_field('\uD7A3') == '\uD7A3'
}

fn setup_of(text string) !RuleSetup {
	return rule_setup(json2.decode[json2.Any](text)!.as_map(), 'test.json')!
}

fn test_rule_setup_names() {
	// A rule of veslint is named by its full ESLint id. A name without a plugin is a rule of ESLint
	// core (`require-await` and `semi` are not ported), and the rules of other plugins are ignored
	// (when active).
	s := setup_of('{"require-await": [0], "@typescript-eslint/require-await": [2], "no-unsafe-call": "warn", "@typescript-eslint/no-unsafe-call": "warn", "@typescript-eslint/await-thenable": "off", "await-thenable": "error", "semi": 2, "quotes": 0}') or {
		panic(err)
	}
	assert s.rules.map(it.name) == ['@typescript-eslint/require-await',
		'@typescript-eslint/no-unsafe-call']
	assert s.rules.map(it.error) == [true, false]
	assert s.ignored == ['no-unsafe-call', 'await-thenable', 'semi']
	// The name of every ported rule of a plugin without its prefix turns on no rule of veslint; a
	// rule of ESLint core is named without one.
	for name in rules.names {
		if !name.contains('/') {
			u := setup_of('{"${name}": "error"}') or { panic(err) }
			assert u.rules.map(it.name) == [name], name
			assert u.ignored.len == 0, name
			continue
		}
		assert name.starts_with(rules.typescript_eslint_prefix) || name.starts_with('seyfert/')
			|| name.starts_with('unicorn/') || name.starts_with('@stylistic/')
			|| name.starts_with('perfectionist/') || name.starts_with('marcrock/')
			|| name.starts_with('promise/') || name.starts_with('regexp/')
			|| name.starts_with('import-x/')
			|| name.starts_with('react/') || name.starts_with('react-hooks/')
			|| name.starts_with('jsx-a11y/')
			|| name.starts_with('vue/') || name.starts_with('svelte/')
			|| name.starts_with('css/')
			|| name.starts_with('@eslint-community/eslint-comments/'), name
		short := name.all_after_last('/')
		u := setup_of('{"${short}": "error"}') or { panic(err) }
		// `dot-notation` and `no-implied-eval` are also ported rules of ESLint core.
		if short in rules.names {
			assert u.rules.map(it.name) == [short], name
			continue
		}
		assert u.rules.len == 0, name
		assert u.ignored == [short]
	}
}

fn test_rule_setup_options() {
	// Equivalent to the defaults.
	setup_of('{"@typescript-eslint/no-floating-promises": ["error", {"ignoreVoid": true, "allowForKnownSafeCalls": []}], "@typescript-eslint/return-await": [2, "in-try-catch"], "@typescript-eslint/no-misused-promises": [2, {}]}') or {
		panic(err)
	}
	// Options that are not the defaults.
	setup_of('{"@typescript-eslint/return-await": [2, "always"], "@typescript-eslint/no-floating-promises": ["error", {"ignoreVoid": false, "ignoreIIFE": true, "checkThenables": true}], "@typescript-eslint/no-misused-promises": [2, {"checksVoidReturn": {"arguments": false}}], "@typescript-eslint/no-unsafe-member-access": [2, {"allowOptionalChaining": true}]}') or {
		panic(err)
	}
	// A value the rule does not have, options for a rule without them, or a severity that does not
	// exist.
	for text in ['{"@typescript-eslint/return-await": [2, "sometimes"]}',
		'{"@typescript-eslint/no-for-in-array": [2, {}]}',
		'{"@typescript-eslint/no-misused-promises": [2, {"checksVoidReturn": {"nothing": false}}]}',
		'{"@typescript-eslint/no-floating-promises": "fatal"}',
		'{"@typescript-eslint/no-floating-promises": []}'] {
		if _ := setup_of(text) {
			assert false, text
		}
	}
}

// The value of a rule that ESLint does not take is an error with what the eslint command prints
// for it; the cases come from tools/gen_rule_option_cases.mjs.
fn test_rule_setup_errors_are_those_of_eslint() {
	raw := os.read_file(os.join_path(@VMODROOT, 'tests', 'rule_option_cases.json')) or {
		panic(err)
	}
	data := (json2.decode[json2.Any](raw) or { panic(err) }).as_map()
	id := '@typescript-eslint/no-floating-promises'
	mut checked := 0
	for item in data['values'] or { panic('no values') }.as_array() {
		entry := item.as_map()
		value := entry['value'] or { panic('no value') }
		message := entry['message'] or { panic('no message') }
		expected := if message is string { 'test.json: ${message}' } else { '' }
		mut got := ''
		rule_setup({
			id: value
		}, 'test.json') or { got = err.msg() }
		assert got == expected, value.json_str()
		checked++
	}
	assert checked >= 35
}

// setup_error is the error of a `rules` section; '' when veslint takes it.
fn setup_error(text string) string {
	setup_of(text) or { return err.msg() }
	return ''
}

fn test_rule_setup_order_of_errors() {
	// ESLint checks the value of every rule before the options of any, and the options in the order
	// of the configuration, whatever the order veslint has the rules in.
	assert setup_error('{"@typescript-eslint/await-thenable": [2, 1], "@typescript-eslint/no-floating-promises": "fatal"}').starts_with('test.json: Configuration for rule "@typescript-eslint/no-floating-promises" is invalid. Expected severity')
	assert setup_error('{"@typescript-eslint/await-thenable": [2, 1], "@typescript-eslint/no-floating-promises": [2, 1]}') == 'test.json: Key "rules": Key "@typescript-eslint/await-thenable":\n\tValue 1 should be object.\n'
	// The name of a ported rule without its prefix is a rule of ESLint core: veslint does not
	// validate its options.
	assert setup_error('{"no-floating-promises": ["error", {"nope": 1}]}') == ''
	// A rule veslint does not have is not validated; nor are the options of a rule that is off,
	// until a comment turns it on.
	s := setup_of('{"semi": [2, {"nope": 1}], "@typescript-eslint/no-floating-promises": ["off", {"nope": 1}], "@typescript-eslint/await-thenable": [0, 1, 2], "@typescript-eslint/return-await": ["off", "always"]}') or {
		panic(err)
	}
	assert s.rules.len == 0
	assert s.off_problems == {
		'@typescript-eslint/no-floating-promises': 'Value {"nope":1} should NOT have additional properties.\n\t\tUnexpected property "nope". Expected properties: "allowForKnownSafeCalls", "allowForKnownSafePromises", "checkThenables", "ignoreIIFE", "ignoreVoid".'
		'@typescript-eslint/await-thenable':       'Value [1,2] should NOT have more than 1 items.'
	}
	assert '@typescript-eslint/return-await' in s.base_options
}

// ---- cpus_test.v ----

// The minipc: two cores with two threads each, CPUs n and n + 2 being the threads of a core.
const minipc_cores = {
	0: '0,2'
	1: '1,3'
	2: '0,2'
	3: '1,3'
}

fn test_choose_cpus_takes_the_current_cpu_and_one_of_another_core() {
	all := [0, 1, 2, 3]
	assert choose_cpus(all, 3, minipc_cores, 2) == [3, 0]
	assert choose_cpus(all, 2, minipc_cores, 2) == [2, 3]
	assert choose_cpus(all, 0, minipc_cores, 2) == [0, 1]
	assert choose_cpus(all, 1, minipc_cores, 2) == [1, 2]
	// The other thread of a core comes after a CPU of each core.
	assert choose_cpus(all, 0, minipc_cores, 3) == [0, 1, 2]
	assert choose_cpus(all, 3, minipc_cores, 1) == [3]
}

fn test_choose_cpus_restricts_nothing() {
	all := [0, 1, 2, 3]
	assert choose_cpus(all, 3, minipc_cores, 0) == []
	assert choose_cpus(all, 3, minipc_cores, 4) == []
	assert choose_cpus(all, 3, minipc_cores, 8) == []
	// Already on that many CPUs or fewer (`taskset -c 3`): there is nothing to take away.
	assert choose_cpus([3], 3, minipc_cores, 2) == []
	assert choose_cpus([2, 3], 3, minipc_cores, 2) == []
}

fn test_choose_cpus_among_the_allowed_ones() {
	// Sixteen CPUs whose cores have the threads n and n + 8 (a Ryzen 7), under `taskset -c 4-15`.
	mut cores := map[int]string{}
	for cpu in 0 .. 16 {
		cores[cpu] = '${cpu % 8},${cpu % 8 + 8}'
	}
	allowed := []int{len: 12, init: index + 4}
	assert choose_cpus(allowed, 9, cores, 2) == [9, 10]
	// From the last allowed CPU it goes round to the first.
	assert choose_cpus(allowed, 15, cores, 2) == [15, 4]
	assert choose_cpus(allowed, 15, cores, 3) == [15, 4, 5]
	// A current CPU that is not allowed, or unknown (-1): from the first allowed one.
	assert choose_cpus(allowed, 0, cores, 2) == [4, 5]
	assert choose_cpus(allowed, -1, cores, 2) == [4, 5]
}

fn test_choose_cpus_without_topology() {
	// Without topology every CPU is a core of its own: the current one and the next ones.
	assert choose_cpus([1, 3, 5, 7], 5, map[int]string{}, 2) == [5, 7]
	assert choose_cpus([1, 3, 5, 7], 7, map[int]string{}, 3) == [7, 1, 3]
	// Every allowed CPU in the same core: its threads.
	same_core := {
		0: '0-2'
		1: '0-2'
		2: '0-2'
	}
	assert choose_cpus([0, 1, 2], 1, same_core, 2) == [1, 2]
}

fn test_cpus_from_env() {
	saved := os.getenv_opt('VESLINT_CPUS')
	defer {
		if value := saved {
			os.setenv('VESLINT_CPUS', value, true)
		} else {
			os.unsetenv('VESLINT_CPUS')
		}
	}
	os.unsetenv('VESLINT_CPUS')
	assert cpus_from_env(2)! == 2
	assert cpus_from_env(6)! == 6
	os.setenv('VESLINT_CPUS', '', true)
	assert cpus_from_env(2)! == 2
	for raw, want in {
		'0':   0
		'1':   1
		'3':   3
		' 4 ': 4
	} {
		os.setenv('VESLINT_CPUS', raw, true)
		assert cpus_from_env(2)! == want
	}
	for raw in ['two', '-1', '1.5', '007', '+2'] {
		os.setenv('VESLINT_CPUS', raw, true)
		if value := cpus_from_env(2) {
			assert false, '`${raw}` gave ${value}'
		} else {
			assert err.msg().contains('VESLINT_CPUS must be a number of CPUs'), err.msg()
		}
	}
}

// ---- server_test.v ----

// RequestQueue (server.v): the requests come out in the order they were read, and the current one
// is given up when a later one lints the same files.
fn test_request_queue_gives_up_superseded_requests() {
	requests := chan ServerRequest{cap: 8}
	mut queue := &RequestQueue{
		requests: requests
	}
	for files in ['a.ts', 'b.ts', '', 'a.ts'] {
		requests <- ServerRequest{
			files: files
		}
	}
	requests.close()
	mut order := []string{}
	mut stops := []bool{}
	for {
		request := queue.next() or { break }
		queue.current = request.files
		order << request.files
		stops << queue.stop()
	}
	assert order == ['a.ts', 'b.ts', '', 'a.ts']
	// a.ts is linted again later; b.ts, a request without files and the last a.ts are not.
	assert stops == [true, false, false, false]
}

// A resolved configuration keeps what a runes function of parserOptions.svelteConfig gave for
// each .svelte file (svelteConfigRunes), also saved (relative paths): the file is parsed with it,
// the other files as their configuration says.
fn test_resolved_svelte_config_runes() {
	base := os.join_path(os.temp_dir(), 'veslint-runes-${os.getpid()}')
	text := '{"configs": [{"rules": {"prefer-const": "error"}, "languageOptions": {"parserOptions": {"svelteConfig": {"compilerOptions": {}}}}}], "files": [{"path": "a.svelte", "config": 0, "svelteConfigRunes": true}, {"path": "b.svelte", "config": 0, "svelteConfigRunes": false}, {"path": "c.svelte", "config": 0}]}'
	files := ['a.svelte', 'b.svelte', 'c.svelte'].map(os.join_path(base, it))
	loaded := loaded_from_resolved(text, 'veslint.json', base, files, []OtherFiles{}) or { panic(err) }
	assert loaded.svelte_parse_options(files[0]) == svelte.ParseOptions{
		config: .on
	}
	assert loaded.svelte_parse_options(files[1]) == svelte.ParseOptions{
		config: .off
	}
	assert loaded.svelte_parse_options(files[2]) == svelte.ParseOptions{}
	assert loaded.file_language(files[1], loaded.configs[0].language).svelte_config_runes == 0
	assert loaded.file_language(files[2], loaded.configs[0].language).svelte_config_runes == -1
	assert loaded.resolved.contains('"svelteConfigRunes":true')
}

// A worker per CPU, with at least 8 files each, and one with --fix.
fn test_worker_count() {
	assert worker_count(true, 1000, 4) == 1
	assert worker_count(false, 7, 4) == 1
	assert worker_count(false, 16, 4) == 2
	assert worker_count(false, 1000, 2) == 2
	assert worker_count(false, 0, 4) == 1
}

// The parsing errors of a file in no project (projects.v) say where the file is as Node's
// path.relative and typescript-estree's describeFilePath do, and allowDefaultProject's patterns as
// JSON.stringify writes them.
fn test_paths_of_project_errors() {
	$if !windows {
		assert node_relative('/a/b', '/a/b/c/d.ts') == 'c/d.ts'
		assert node_relative('/a/b', '/a/x.ts') == '../x.ts'
		assert node_relative('/a/b/', '/a/b') == ''
		assert node_relative('/a/b', '/c/d.ts') == '../../c/d.ts'
		assert describe_file_path('/a/b/c.ts', '/a/b') == '<tsconfigRootDir>/c.ts'
		assert describe_file_path('/a/x.ts', '/a/b') == '/a/x.ts'
		assert path_contains('/a/b', '/a/b')
		assert path_contains('/a/b/', '/a/b/c')
		assert !path_contains('/a/b', '/a/bc')
	}
	assert json_stringify('src/x*.ts') == '"src/x*.ts"'
	assert json_stringify('a"b\\c\n\t\u0001') == '"a\\"b\\\\c\\n\\t\\u0001"'
	assert json_stringify('ñ/é') == '"ñ/é"'
}

// A write that fails as a file another process has open is tried again until it succeeds, or
// for as long as the limit, and the error then says how often (fix_write.v); one that cannot pass
// is not tried again.
fn test_fix_writer_tries_again() {
	dir := os.join_path(os.vtmp_dir(), 'veslint-fix-writer-${os.getpid()}')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'a.ts')
	os.write_file(path, 'let a = 1;\r\n') or { panic(err) }
	mut w := FixWriter{
		injected: 3
	}
	w.write(path, 'const a = 1;\r\n') or { panic(err) }
	assert w.injected == 0
	assert os.read_file(path) or { '' } == 'const a = 1;\r\n'
	mut stuck := FixWriter{
		injected: 1000
		limit:    50 * time.millisecond
	}
	stuck.write(path, 'x') or {
		assert err.msg().contains(' attempts in ')
		assert os.read_file(path) or { '' } == 'const a = 1;\r\n'
		return
	}
	assert false, 'a write that always fails succeeded'
}

fn test_write_errors_that_may_pass() {
	assert may_pass(injected_violation, '')
	$if !windows {
		// A denied access does not change by waiting, nor a missing directory.
		assert !may_pass(int(C.EACCES), '')
		assert !may_pass(int(C.ENOENT), '')
		assert may_pass(int(C.EBUSY), '')
	}
}

fn json_of(text string) map[string]json2.Any {
	return json2.decode[json2.Any](text) or { panic(err) }.as_map()
}

// The plugin of @eslint/css has a name in a JSON for .css files: the one of `language`, or `css` with
// one of its rules on.
fn test_json_css_plugin() {
	for text, plugin in {
		'{"rules": {"css/no-important": "error"}}':                              'css'
		'{"rules": {"css/no-important": [1, {}]}}':                              'css'
		'{"rules": {"css/no-important": "off", "css/use-layers": 0}}':           ''
		'{"rules": {"css/no-important": ["off"], "no-debugger": 2}}':            ''
		'{"rules": {"no-debugger": "error"}}':                                   ''
		'{"rules": {"styles/no-important": "error"}, "language": "styles/css"}': 'styles'
		'{"rules": {}, "language": "css/css"}':                                  'css'
		'{"rules": {"css/no-important": "error"}, "language": "@/js"}':          ''
		'{}':                                                                    ''
	} {
		assert json_css_plugin(json_of(text)) == plugin, text
	}
}

fn test_css_config_entry() {
	config := json_of('{"rules": {"styles/no-important": "warn", "styles/nope": 2, "styles/gone": 0, "css/use-layers": 2, "mine/x": 2, "no-debugger": 2, "@stylistic/eol-last": 2},
		"linterOptions": {"noInlineConfig": true, "reportUnusedDisableDirectives": "error"}, "languageOptions": {"tolerant": true}}')
	entry := css_config_entry(config, 'a.json', 'styles', true) or { panic(err) }
	// A rule of ESLint core that is only for JavaScript is not one of these files, nor one that is told of.
	assert entry.setup.rules.map(it.name) == ['@stylistic/eol-last', 'css/no-important']
	assert entry.setup.ignored == ['styles/nope', 'css/use-layers', 'mine/x']
	assert entry.no_inline_config && entry.report_unused == 2 && entry.css.tolerant
	assert css_config_entry(config, 'a.json', 'styles', false)!.setup.ignored == [
		'styles/nope',
	]
}

// A JSON without rules of @eslint/css has no configuration for a .css file: one given by name has
// ESLint's note, and one of a directory is not there.
fn test_json_configuration_of_css_files() {
	text := '{"rules": {"no-debugger": "error"}, "ignores": ["dist/"],
		"overrides": [{"files": ["theme/*.css"], "rules": {"css/no-important": "error"}}]}'
	base := os.join_path(os.vtmp_dir(), 'veslint_css_config_${os.getpid()}')
	os.mkdir_all(base)!
	defer {
		os.rmdir_all(base) or {}
	}
	path := os.join_path(base, 'rules.json')
	os.write_file(path, text)!
	in_base := fn [base] (file string) string {
		return os.abs_path(os.join_path(base, file))
	}
	root := json2.decode[json2.Any](text) or { panic(err) }
	others := [
		OtherFiles{base, base, ['b.css', 'b.pcss'], ''},
		OtherFiles{base, os.join_path(base, 'theme'), ['b.css', 'b.json', 'a.css', 'b.pcss'], ''},
		OtherFiles{base, os.join_path(base, 'dist'), ['b.css'], ''},
	]
	loaded := json_configuration(root, path, ['a.ts', 'a.css', 'theme/a.css'].map(in_base(it)), others)!
	config_of := fn [loaded, in_base] (file string) ?ConfigEntry {
		index := loaded.file_config[in_base(file)] or { return none }
		return loaded.configs[index]
	}
	assert config_of('a.ts')?.css.plugin == ''
	assert config_of('theme/a.css')?.css.plugin == 'css'
	assert config_of('theme/b.css')?.setup.rules.map(it.name) == ['css/no-important']
	assert loaded.file_config.len == 3
	assert loaded.others.map(it.abs) == [in_base('theme/b.css')]
	assert loaded.file_notes == {
		in_base('a.css'): no_configuration_note
	}
	// The rules css/* of the JSON itself are for its .css files and not for the others.
	both := json2.decode[json2.Any]('{"rules": {"no-debugger": "error", "css/no-important": "error"}}') or {
		panic(err)
	}
	all := json_configuration(both, path, ['a.ts', 'a.css', 'b.ts', 'b.css'].map(in_base(it)), [])!
	for file, name in {
		'a.ts':  'no-debugger'
		'a.css': 'css/no-important'
		'b.ts':  'no-debugger'
		'b.css': 'css/no-important'
	} {
		index := all.file_config[in_base(file)] or { -1 }
		assert index >= 0, file
		assert all.configs[index].setup.rules.map(it.name) == [name], file
	}
}

// Another file is CSS where the JSON says its language: one given by name, and one of a directory where an
// element of `overrides` is for its name.
fn test_json_configuration_of_other_extensions() {
	text := '{"rules": {"no-debugger": "error"}, "overrides": [
		{"files": ["*.pcss", "sheet.ts"], "language": "css/css", "rules": {"css/no-important": "error"}},
		{"files": ["**"], "rules": {"css/use-layers": "error"}},
		{"files": ["js.pcss"], "language": "js/js"}]}'
	root := json2.decode[json2.Any](text) or { panic(err) }
	path := os.join_path(os.vtmp_dir(), 'veslint_css_language_${os.getpid()}.json')
	os.write_file(path, text)!
	defer {
		os.rm(path) or {}
	}
	base := os.dir(path)
	at := fn [base] (file string) string {
		return os.join_path(base, file)
	}
	others := [
		OtherFiles{base, base, ['x.pcss', 'a.pcss', 'b.scss', 'c.md', 'c.css', 'js.pcss'], ''},
	]
	loaded := json_configuration(root, path, ['a.ts', 'sheet.ts', 'x.pcss'].map(at(it)), others)!
	assert loaded.others.map(it.path) == ['a.pcss', 'c.css'].map(at(it))
	assert ['a.ts', 'sheet.ts', 'x.pcss', 'a.pcss', 'c.css'].map(loaded.is_css(at(it))) == [
		false,
		true,
		true,
		true,
		true,
	]
	for file in ['b.scss', 'js.pcss', 'c.md'] {
		json_configuration(root, path, [at(file)], []) or {
			assert err.msg() == '${at(file)}: ${only_typescript}'
			continue
		}
		assert false, file
	}
	// The language of the JSON itself is for every file but the ones of TypeScript, and it says nothing of
	// which files of a directory there are.
	whole := json2.decode[json2.Any]('{"language": "css/css", "rules": {"css/no-important": "error"}}') or {
		panic(err)
	}
	named := json_configuration(whole, path, ['a.ts', 'b.scss'].map(at(it)), others)!
	assert ['a.ts', 'b.scss'].map(named.is_css(at(it))) == [false, true]
	assert named.others.map(it.path) == [at('c.css')]
}

fn test_files_of_rule() {
	files := ['a.ts', 'src/b.css', 'src/c.vue', 'src/d.md']
	from_dir := {
		os.abs_path('src/b.css'): 'src'
		os.abs_path('src/c.vue'): 'src'
		os.abs_path('src/d.md'):  'src'
	}
	none_loaded := LoadedConfig{}
	assert files_of_rule('no-debugger', files, from_dir, ['src'], none_loaded)! == [
		'a.ts',
		'src/c.vue',
	]
	assert files_of_rule('css/no-important', files[1..], from_dir, ['src'], none_loaded)! == [
		'src/b.css',
	]
	kept := files_of_rule('css/no-important', files, from_dir, ['src'], none_loaded) or {
		assert err.msg() == 'a.ts: css/no-important is not a rule for TypeScript files'
		['an error']
	}
	assert kept == ['an error']
	// What the configuration says of a file counts more than its name; one it does not lint stays when it
	// was given by name.
	loaded := LoadedConfig{
		configs:     [ConfigEntry{}, ConfigEntry{
			css: rules.CssOptions{
				plugin: 'css'
			}
		}]
		file_config: {
			os.abs_path('a.ts'):     1
			os.abs_path('src/d.md'): 1
		}
		file_notes:  {
			os.abs_path('src/b.css'): 'ignored'
			os.abs_path('x.md'):      'ignored'
		}
	}
	mut more := ['x.md']
	more << files
	assert files_of_rule('css/no-important', more, from_dir, ['src'], loaded)! == [
		'x.md',
		'a.ts',
		'src/b.css',
		'src/d.md',
	]
}

// The files that a configuration lints as CSS go among the files of their directory, in order.
fn test_with_others() {
	found := [FoundDirectory{'src', 1, 3}, FoundDirectory{'theme', 3, 3}]
	files := ['x.ts', 'src/a.ts', 'src/c.ts', 'last.ts']
	mut from_dir := map[string]string{}
	assert with_others(files, found, []FilePath{}, mut from_dir) == files
	assert from_dir.len == 0
	others := [FilePath{'src/b.css', '/p/src/b.css', 'src'},
		FilePath{'theme/a.pcss', '/p/theme/a.pcss', 'theme'}]
	assert with_others(files, found, others, mut from_dir) == ['x.ts', 'src/a.ts', 'src/b.css',
		'src/c.ts', 'theme/a.pcss', 'last.ts']
	assert from_dir == {
		'/p/src/b.css':    'src'
		'/p/theme/a.pcss': 'theme'
	}
}

// What a directory brings: its TypeScript files, and the names of the others, with the closest directory
// that has a configuration.
fn test_directory_files() {
	base := os.join_path(os.vtmp_dir(), 'veslint_directory_files_${os.getpid()}')
	defer {
		os.rmdir_all(base) or {}
	}
	for file in ['a.ts', 'b.css', 'own/eslint.config.mjs', 'own/deep/c.pcss', 'node_modules/d.css',
		'empty/e.vue'] {
		os.mkdir_all(os.dir(os.join_path(base, file)))!
		os.write_file(os.join_path(base, file), '')!
	}
	own := os.join_path(base, 'own')
	found := directory_files(base)
	assert found.files == [os.join_path(base, 'a.ts'), os.join_path(base, 'empty', 'e.vue')]
	mut others := found.others.clone()
	others.sort(a.dir < b.dir)
	assert others == [OtherFiles{base, base, ['b.css'], ''},
		OtherFiles{base, own, ['eslint.config.mjs'], own},
		OtherFiles{base, os.join_path(own, 'deep'), ['c.pcss'], own}]
	assert css_files(others).map(it.path) == [os.join_path(base, 'b.css')]
	assert others[2].matching(['.css', '.pcss']).map(it.root) == [base]
	assert others[2].matching(['.css']).len == 0
}

// The configurations that only files of other languages have, which no other file of the run brings.
fn test_flat_configs() {
	base := os.join_path(os.vtmp_dir(), 'veslint_flat_configs_${os.getpid()}')
	defer {
		os.rmdir_all(base) or {}
	}
	for dir in ['src/deep', 'theme/dark'] {
		os.mkdir_all(os.join_path(base, dir))!
	}
	own := os.join_path(base, 'eslint.config.mjs')
	theirs := os.join_path(base, 'theme', 'eslint.config.ts')
	os.write_file(own, '')!
	os.write_file(theirs, '')!
	at := fn [base] (path string) string {
		return os.join_path(base, path)
	}
	mut configs := FlatConfigs{}
	assert configs.closest(at('src/deep')) == own
	assert configs.closest(at('src')) == own
	assert configs.closest(at('theme/dark')) == theirs
	assert find_flat_config(at('theme/dark'))? == theirs
	others := [OtherFiles{base, base, ['x.css'], ''},
		OtherFiles{base, at('theme/dark'), ['a.css'], at('theme')},
		OtherFiles{base, at('theme'), ['z.pcss'], at('theme')}]
	assert configs.apart([at('src/a.ts')], others) == [at('theme/file')]
	assert configs.apart([at('src/a.ts'), at('theme/a.ts')], others).len == 0
	assert configs.apart([], others) == [at('file'), at('theme/file')]
	assert configs.apart([], []).len == 0
}

// The files of other languages of a run: all of the ones that may be CSS, and the first one of the rest.
fn test_others_key() {
	group := fn (names []string) []OtherFiles {
		return [OtherFiles{'a', 'a', names, ''}]
	}
	ends := json2.decode[json2.Any]('{"css": [".css", "x.pcss"], "other": [".md"]}') or { panic(err) }
	assert others_key(group(['a.css', 'b.md', 'c.md']), ends) == others_key(group([
		'd.png',
		'c.md',
		'e.md',
		'b.md',
		'a.css',
		'y.pcss',
	]), ends)
	assert others_key(group(['a.css', 'b.md']), ends) != others_key(group(['a.css', 'a.md', 'b.md']), ends)
	assert others_key(group(['a.css']), ends) != others_key(group(['a.css', 'x.pcss']), ends)
	assert others_key(group(['a.css']), ends) != others_key(group(['b.css']), ends)
	assert others_key(group(['a.css']), json2.Any(json2.null)) == others_key([], ends)
}

// ---- The components of a project (components.v) ----

fn test_matches_name() {
	assert matches_name('*.vue', 'App.vue')
	assert !matches_name('*.vue', 'App.vue.ts')
	assert !matches_name('*.ts', 'App.vue')
	assert matches_name('*', 'App.vue')
	assert matches_name('**', 'App.vue')
	assert matches_name('A?p.*', 'App.vue')
	assert !matches_name('A?p.*', 'Ap.vue')
	assert matches_name('*p*.v*', 'App.vue')
	assert matches_name('App.vue', 'App.vue')
	// A directory has everything under it.
	assert matches_name('src', 'App.vue')
}

fn test_pattern_directory() {
	assert pattern_directory('/p/src/**/*.ts') == '/p/src'
	assert pattern_directory('/p/**/*') == '/p'
	assert pattern_directory('/p/src') == '/p/src'
	assert pattern_directory('/p/src/App.vue') == '/p/src'
	assert pattern_directory('/p/s?c/x') == '/p'
}

fn test_words_of_a_text() {
	assert words(r'const { a: b1, ...$c } = "d-é";') == ['const', 'a', 'b1', r'$c', 'd', 'é']
	assert words('') == []
}

fn test_may_differ() {
	file := fn (src string) bool {
		return may_differ(&RuleFile{
			src: src
		})
	}
	// TypeScript reads the declarations of these on disk as in the code of the component.
	assert !file('<script setup lang="ts">\nconst a = 1;\nfunction f() {}\nf();\n</script>\n')
	assert !file('<script setup lang="ts">\nimport { a } from "a"\ninterface B {}\n</script>\n')
	assert !file('<template><p/></template>\n')
	// `<script …>` takes the statement that follows it, `</script>` goes on with the last one.
	assert file('<script setup lang="ts">\ninterface A {}\nconst b = 1;\n</script>\n')
	assert file('<script lang="ts">\nconst a = 1\n</script>\n')
	// What is before the script, and two scripts.
	assert file('<template>it\'s</template>\n<script lang="ts">\nconst a = 1;\n</script>\n')
	assert file('<script lang="ts">\nconst a = 1;\n</script>\n<script setup lang="ts">\nconst b = 1;\n</script>\n')
}

fn test_config_files_follow_extends() {
	dir := os.join_path(os.vtmp_dir(), 'veslint-config-files-${os.getpid()}')
	os.mkdir_all(os.join_path(dir, 'base'))!
	defer {
		os.rmdir_all(dir) or {}
	}
	os.write_file(os.join_path(dir, 'base', 'tsconfig.json'), '{ "files": ["a.ts"], "include": ["\${configDir}/src"] }')!
	os.write_file(os.join_path(dir, 'tsconfig.json'), '{ /* the base */ "extends": "./base/tsconfig" }')!
	os.write_file(os.join_path(dir, 'own.json'), '{ "extends": ["./base/tsconfig.json"], "include": ["lib/*.vue"], }')!
	unix := dir.replace('\\', '/')
	inherited := config_files(os.join_path(dir, 'tsconfig.json'), dir, 0)
	assert inherited.files or { [] } == ['${unix}/base/a.ts']
	assert inherited.include or { [] } == ['${unix}/src']
	own := config_files(os.join_path(dir, 'own.json'), dir, 0)
	assert own.include or { [] } == ['${unix}/lib/*.vue']
	assert config_files(os.join_path(dir, 'missing.json'), dir, 0).include == none
}

fn test_signatures_of_components() {
	mut a := Components{
		list: [
			Component{
				index:        0
				present:      true
				raw_globals:  {
					'a': ['const a = 1']
				}
				code_globals: {
					'a': ['const a = 1']
					'T': ['interface T { x: 1 }']
				}
			},
			Component{
				index:        2
				present:      true
				raw_globals:  {
					'a': ['const a = 2']
				}
				code_globals: {
					'a': ['const a = 2']
				}
			},
			Component{
				raw_globals: {
					'b': ['var b: 3']
				}
			},
		]
	}
	// The second `const a` is dropped in any state.
	assert a.signature('a', lint_program) == '0:const a = 1'
	assert !a.differs(['a'], lint_program, 0)
	// `<script …>` took the interface on disk: the first file does not have it before its turn.
	assert a.differs(['T'], lint_program, -1)
	assert !a.differs(['T'], lint_program, 0)
	assert a.differs(['b'], lint_program, 0)
	assert a.signature('b', no_components) == ''
	assert !a.differs(['b'], 0, 2)
}
