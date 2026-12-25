module main

import importx
import json2
import offsets
import os
import strings
import time
import rules
import treesitter
import tsgo
import svelte
import vue

// veslint --server: a process that stays alive between the requests of an editor, so that tsgo,
// the project it has open and the tree-sitter parsers are not started again for every save.
//
// It reads one JSON request per line on stdin and writes one JSON answer per line on stdout, in
// order, until stdin ends. A request:
//
//   {"id": 1, "config": "eslint.config.json", "project": "", "files": ["/abs/a.ts"],
//    "texts": {"/abs/a.ts": "unsaved text"}, "fixes": true,
//    "changed": ["/abs/b.ts"], "created": [], "deleted": [], "forget": [], "reset": false}
//
// - `files` are linted with `config`, as `veslint --config <config> [--fixes] <files>` would lint
//   them, in the directory the server runs in; `project` is `--project`.
// - `texts` has the text of files that are not saved, whether the request lints them or not: tsgo
//   is given that text instead of the file on disk (its readFile callback), for those files and
//   for the files that import them, until a later request lints the file without its text or
//   names it in `forget`.
// - `changed`, `created` and `deleted` are the files that changed on disk since the last request,
//   so that tsgo reads them again; `reset` makes it forget every file it read (a tsconfig.json or a
//   package changed).
// - A request without files only records those changes.
//
// The answer has the request's `id`, and `stdout`, `stderr` and `code`: exactly what that run of
// the command line would print on each stream and its exit code, so a client reads it as it would
// read the command line; only the usage text that follows the command line's errors in what it is
// given (code 2) is left out.
//
// A client may send a request before the answer to the previous one: a thread reads them as they
// come. A request whose files a later request lints too (an editor sends one for each change of a
// file) is given up, before it starts or between two rules, and answered
// {"id": 1, "code": 0, "stdout": "", "stderr": "", "cancelled": true}; its changes and texts count
// all the same.

// ServerAnswer is the answer to a request.
struct ServerAnswer {
	id        i64
	code      int
	stdout    string
	stderr    string
	cancelled bool @[omitempty] // given up for a later request with the same files
}

// thrown_answer is the answer when a rule throws: ESLint stops there, without the problems of any file.
fn thrown_answer(id i64, text string) ServerAnswer {
	return ServerAnswer{
		id:     id
		code:   2
		stderr: 'veslint: ${text}\n'
	}
}

// ServerRequest is a line of stdin as the reader thread parsed it.
struct ServerRequest {
	request   map[string]json2.Any
	files     string // the files it lints, joined: a later request with the same ones supersedes it
	error     string // the error answered (code 2) to a line that is not a request object
	decode_ms f64    // the time of the line's JSON decoding (VESLINT_SERVER_PROFILE)
}

// ServerProfile is where the time of a request went, which VESLINT_SERVER_PROFILE=1 writes to
// stderr as a JSON line after each answer.
struct ServerProfile {
mut:
	id          i64
	decode_ms   f64
	config_ms   f64  // load_config_for, or the configuration the server keeps
	files_ms    f64  // the files' texts, documents and tsconfig files
	snapshot_ms f64  // snapshot_for
	checker_ms  f64  // new checkers
	lint_ms     f64  // lint_file, whose parts are those of `stats`
	report_ms   f64  // file_report
	handle_ms   f64  // the whole request, without writing the answer
	write_ms    f64  // encoding and writing the answer
	reused      bool // the answer of the last request again
	stats       rules.Stats
}

// RequestQueue holds the requests read and not answered yet: those the reader thread sends through
// `requests`, and those taken from it to see whether a later request supersedes the current one.
@[heap]
struct RequestQueue {
	requests chan ServerRequest
mut:
	waiting []ServerRequest
	current string // the files of the request being answered
}

// next is the next request to answer, or none once stdin ended and every request was answered.
fn (mut q RequestQueue) next() ?ServerRequest {
	if q.waiting.len > 0 {
		first := q.waiting[0]
		q.waiting.delete(0)
		return first
	}
	return <-q.requests or { return none }
}

// stop tells whether a request read after the current one lints the same files (rules.LintStop):
// only the answer to the last one matters.
fn (mut q RequestQueue) stop() bool {
	for {
		mut later := ServerRequest{}
		if q.requests.try_pop(mut later) != .success {
			break
		}
		q.waiting << later
	}
	return q.current != '' && q.waiting.any(it.files == q.current)
}

// read_requests reads the requests of stdin, one per line, until it ends.
fn read_requests(requests chan ServerRequest) {
	for {
		line := os.get_raw_line()
		if line.len == 0 {
			break
		}
		if line.trim_space().len == 0 {
			continue
		}
		sw := time.new_stopwatch()
		request := parse_request(line)
		requests <- ServerRequest{
			...request
			decode_ms: f64(sw.elapsed()) / f64(time.millisecond)
		}
	}
	requests.close()
}

fn parse_request(line string) ServerRequest {
	root := json2.decode[json2.Any](line) or {
		return ServerRequest{
			error: 'veslint: a request is one JSON object per line\n'
		}
	}
	if root !is map[string]json2.Any {
		return ServerRequest{
			error: 'veslint: a request is a JSON object\n'
		}
	}
	request := root.as_map()
	return ServerRequest{
		request: request
		files:   request_list(request, 'files').join('\n')
	}
}

@[heap]
struct Server {
mut:
	timeout       time.Duration
	parser        treesitter.Parser
	tsx_parser    treesitter.Parser
	client        &tsgo.Client = unsafe { nil }
	open_projects []string // the tsconfig.json files tsgo has open
	snap          tsgo.UpdateSnapshotResponse
	projects      map[string]string // the project of each tsconfig.json in that snapshot
	// typed: `snap` has programs. Until a request has a rule that needs types, it only has the
	// parsed tsconfig files (config_snapshot), as a run of the command line without such a rule:
	// its checkers make a snapshot if a file asks for one, which drop_checkers releases.
	typed    bool
	checkers map[string]&rules.Checker
	// asts are the declaration ASTs of each tsconfig.json, kept from one snapshot to the next
	// without the files tsgo reads again (forget_asts)
	asts map[string]&rules.DeclarationAsts
	// modules is what the `import-x/*` rules read, again for each request: no change of a file they
	// depend on is told to the server
	modules &importx.Modules = rules.new_modules(rules.new_module_facts())
	// served are the texts tsgo reads instead of the files on disk: unsaved text, and the decoded
	// text of a file that is not valid UTF-8 (as the command line serves it).
	served  map[string]string
	changes tsgo.FileChangeSet // what changed since the last snapshot
	queue   &RequestQueue = unsafe { nil }
	// twins are the virtual TypeScript twins of the .vue files linted so far, with their text
	// (vue_files.v): tsgo runs with virtual files once there is one.
	twins          map[string]string
	vue_parsers    VueParsers
	svelte_parsers SvelteParsers
	// svelte_options: the runes options each .svelte file (absolute path) was last linted with,
	// which its twin is made with again when the file changes (update_twins).
	svelte_options map[string]svelte.ParseOptions
	// vue_options: the vueFeatures each .vue file (absolute path) was last linted with, the same way.
	vue_options map[string]vue.Options
	// twin_configs is the tsconfig of each twin, and included the twins include_twins looked at
	// with the running tsgo.
	twin_configs   map[string]string
	included       map[string]bool
	served_configs []string // the tsconfig files include_twins gave tsgo with twins added
	// virtual_fs: tsgo is started with virtual files though there is no twin (components.v), and
	// raw_components the texts on disk of the components of the projects.
	virtual_fs     bool
	raw_components map[string]RawComponent
	profile        bool // VESLINT_SERVER_PROFILE=1
	// trees: the last tree of the files linted last, which their next text is parsed from (an
	// edit re-parses what it changed)
	trees &treesitter.TreeCache = unsafe { nil }
	// css_linter lints the .css files (css_files.v).
	css_linter rules.CssLinter
	// config_memo: the resolutions of the configuration of the requests' files (config_cache.v)
	config_memo ResolutionMemo
	// generation counts the times tsgo was stopped (stop)
	generation int
	// The last answer and what it was made of (lint_loaded): a request for the same files with
	// the same texts and configuration, while nothing changed, gets it again.
	last_key        string
	last_answer     ServerAnswer
	last_generation int
	last_snapshot   int
	last_typed      bool
	prof            ServerProfile
}

fn since_ms(sw time.StopWatch) f64 {
	return f64(sw.elapsed()) / f64(time.millisecond)
}

// write_profile writes the profile of the request answered last to stderr: the phases, then the
// rules slowest first.
fn (s &Server) write_profile() {
	p := s.prof
	st := p.stats
	mut rule_names := st.rule_ms.keys()
	rule_names.sort_with_compare(fn [st] (a &string, b &string) int {
		ta, tb := st.rule_ms[*a], st.rule_ms[*b]
		return if ta > tb {
			-1
		} else if ta < tb {
			1
		} else {
			compare_strings(a, b)
		}
	})
	mut rules_total := 0.0
	for _, t in st.rule_ms {
		rules_total += t
	}
	mut line := strings.new_builder(1024)
	line.write_string('{"id":${p.id},"decode":${p.decode_ms:.3f},"config":${p.config_ms:.3f},"files":${p.files_ms:.3f},"snapshot":${p.snapshot_ms:.3f},"checker":${p.checker_ms:.3f},"lint":${p.lint_ms:.3f},"parse":${st.parse_tree_sitter_ms:.3f},"index":${st.parse_index_ms:.3f},"syntax":${st.parse_syntax_ms:.3f},"await":${st.parse_await_ms:.3f},"free":${st.tree_free_ms:.3f},"rules":${rules_total:.3f},"report":${p.report_ms:.3f},"handle":${p.handle_ms:.3f},"write":${p.write_ms:.3f},"reused":${p.reused},"rule_ms":{')
	for i, name in rule_names {
		if i > 0 {
			line.write_string(',')
		}
		line.write_string('"${name}":${st.rule_ms[name]:.3f}')
	}
	line.write_string('}}')
	eprintln(line.str())
}

// serve answers requests until stdin ends.
fn serve(timeout time.Duration) {
	requests := chan ServerRequest{cap: 64}
	mut s := &Server{
		timeout:    timeout
		profile:    os.getenv('VESLINT_SERVER_PROFILE') == '1'
		trees:      treesitter.new_tree_cache()
		queue:      &RequestQueue{
			requests: requests
		}
		parser:     treesitter.new_parser() or {
			eprintln('veslint: ${err.msg()}')
			exit(1)
		}
		tsx_parser: treesitter.new_tsx_parser() or {
			eprintln('veslint: ${err.msg()}')
			exit(1)
		}
	}
	defer {
		s.stop()
		s.parser.close()
		s.tsx_parser.close()
		s.vue_parsers.close()
		s.svelte_parsers.close()
		s.trees.clear()
	}
	reader := spawn read_requests(requests)
	for {
		request := s.queue.next() or { break }
		s.prof = ServerProfile{
			decode_ms: request.decode_ms
		}
		sw := time.new_stopwatch()
		answer := s.handle(request)
		s.prof.handle_ms = since_ms(sw)
		write_sw := time.new_stopwatch()
		println(json2.encode(answer))
		if s.profile {
			s.prof.id = answer.id
			s.prof.write_ms = since_ms(write_sw)
			s.write_profile()
		}
	}
	reader.wait()
}

// stop shuts tsgo down; the next request starts it again, with what it has to serve.
fn (mut s Server) stop() {
	s.generation++
	s.last_key = ''
	if s.client != unsafe { nil } {
		s.client.shutdown()
		s.client = unsafe { nil }
	}
	s.open_projects = []
	s.projects = map[string]string{}
	s.dispose_checkers()
	s.asts = map[string]&rules.DeclarationAsts{}
	s.changes = tsgo.FileChangeSet{}
	s.typed = false
}

// drop_checkers forgets the checkers, and releases the snapshots they made. No other snapshot holds
// the ASTs of those, so tsgo parses their files again for the next one and gives them other ids
// (AstTree.source_id): the declaration ASTs go too.
fn (mut s Server) drop_checkers() ! {
	for _, checker in s.checkers {
		if made := checker.made_snapshot() {
			s.client.release_snapshot(made)!
			s.asts = map[string]&rules.DeclarationAsts{}
		}
	}
	s.dispose_checkers()
}

// dispose_checkers empties the checkers and forgets them (rules.Checker.dispose).
fn (mut s Server) dispose_checkers() {
	for _, mut checker in s.checkers {
		checker.dispose()
	}
	s.checkers = map[string]&rules.Checker{}
}

// forget_asts drops the declaration ASTs of the files tsgo reads again in the next snapshot.
fn (mut s Server) forget_asts(changes tsgo.FileChangeSet) {
	if changes.invalidate_all {
		s.asts = map[string]&rules.DeclarationAsts{}
		return
	}
	for _, mut asts in s.asts {
		for path in changes.changed {
			asts.forget(path)
		}
		for path in changes.created {
			asts.forget(path)
		}
		for path in changes.deleted {
			asts.forget(path)
		}
	}
}

// request_list is a list of strings of a request; what is not a string is skipped.
fn request_list(request map[string]json2.Any, key string) []string {
	value := request[key] or { return [] }
	if value !is []json2.Any {
		return []
	}
	return value.as_array().filter(it is string).map(it.str())
}

// request_paths is a list of paths of a request, made absolute.
fn request_paths(request map[string]json2.Any, key string) []string {
	return request_list(request, key).map(os.abs_path(it))
}

fn request_string(request map[string]json2.Any, key string) string {
	value := request[key] or { return '' }
	return if value is string { value } else { '' }
}

fn request_bool(request map[string]json2.Any, key string, default_value bool) bool {
	value := request[key] or { return default_value }
	return if value is bool { value } else { default_value }
}

fn (mut s Server) handle(item ServerRequest) ServerAnswer {
	if item.error != '' {
		return ServerAnswer{
			id:     -1
			code:   2
			stderr: item.error
		}
	}
	request := item.request
	id := (request['id'] or { json2.Any(i64(-1)) }).i64()
	s.changes.changed << request_paths(request, 'changed')
	s.changes.created << request_paths(request, 'created')
	s.changes.deleted << request_paths(request, 'deleted')
	s.update_twins(request)
	if request_bool(request, 'reset', false) {
		s.changes.invalidate_all = true
		// A tsconfig.json may have changed: the twins are added again to what is on disk.
		if s.client != unsafe { nil } {
			for tsconfig in s.served_configs {
				s.client.stop_serving(tsconfig)
			}
		}
		s.served_configs = []
		s.included = map[string]bool{}
	}
	for path in request_paths(request, 'forget') {
		s.stop_serving(path)
	}
	// A tree stays valid for its text when the file goes back to its text on disk (`forget`): only
	// the deleted ones are dropped.
	for path in request_paths(request, 'deleted') {
		s.trees.forget(path)
	}
	mut texts := map[string]string{}
	if value := request['texts'] {
		if value is map[string]json2.Any {
			for path, text in value {
				if text is string {
					texts[os.abs_path(path)] = text
				}
			}
		}
	}
	for path, text in texts {
		// TypeScript does not read a style sheet.
		if os.file_ext(path).to_lower() !in style_extensions {
			s.set_served(path, text)
		}
	}
	// As they are given: they are printed so.
	files := request_list(request, 'files')
	if files.len == 0 {
		return ServerAnswer{
			id: id
		}
	}
	config := request_string(request, 'config')
	if config == '' {
		return ServerAnswer{
			id:     id
			code:   2
			stderr: 'veslint: a request with files needs a configuration (`config`)\n'
		}
	}
	s.queue.current = item.files
	if s.queue.stop() {
		return ServerAnswer{
			id:        id
			cancelled: true
		}
	}
	return s.lint(id, config, request_string(request, 'project'), files, texts, request_bool(request,
		'fixes', true))
}

// stop_serving makes tsgo read a file from disk again.
fn (mut s Server) stop_serving(path string) {
	if path !in s.served {
		return
	}
	s.served.delete(path)
	if s.client != unsafe { nil } {
		s.client.stop_serving(path)
	}
	s.changes.changed << path
}

// set_served gives tsgo `text` for `path` from the next snapshot on.
fn (mut s Server) set_served(path string, text string) {
	if existing := s.served[path] {
		if existing == text {
			return
		}
	}
	s.served[path] = text
	if s.client != unsafe { nil } {
		s.client.serve(path, text)
	}
	s.changes.changed << path
}

// lint lints `files` (as they are given) and answers what the command line would print; `texts`
// are the unsaved texts of the request, by absolute path, already served.
fn (mut s Server) lint(id i64, config string, project string, files []string, texts map[string]string, fixes bool) ServerAnswer {
	phase := time.new_stopwatch()
	loaded := load_config_for(config, files, mut s.config_memo) or {
		return ServerAnswer{
			id:     id
			code:   2
			stderr: 'veslint: ${err.msg()}\n'
		}
	}
	s.prof.config_ms = since_ms(phase)
	return s.lint_loaded(id, config, loaded, project, files, texts, fixes)
}

// lint_loaded is lint with the configuration loaded.
fn (mut s Server) lint_loaded(id i64, config string, loaded LoadedConfig, project string, files []string, texts map[string]string, fixes bool) ServerAnswer {
	s.modules.forget()
	mut errors := strings.new_builder(256)
	mut phase := time.new_stopwatch()
	// The rules and the ignored ones of every configuration, as parse_args gathers them.
	mut selected := []string{}
	mut ignored := []string{}
	for entry in loaded.configs {
		for r in entry.setup.rules {
			if r.name !in selected {
				selected << r.name
			}
		}
		for rule_id in entry.setup.ignored {
			if rule_id !in ignored {
				ignored << rule_id
			}
		}
	}
	if selected.len == 0 && !loaded.lints_none(files) {
		return ServerAnswer{
			id:     id
			code:   2
			stderr: 'veslint: ${config}: does not enable any veslint rule (${rules.names.join(', ')})\n'
		}
	}
	if ignored.len > 0 {
		errors.writeln(ignored_rules_warning(ignored))
	}
	if loaded.warning != '' {
		errors.writeln(loaded.warning)
	}
	for notice in loaded.notices {
		errors.writeln(notice)
	}
	resolver_warning := loaded.resolver_warning(mut s.modules)
	if resolver_warning != '' {
		errors.writeln(resolver_warning)
	}
	lint_configs := []rules.LintConfig{len: loaded.configs.len, init: loaded.lint_config(index)}
	mut project_override := ''
	if project != '' {
		if !os.is_file(project) {
			errors.writeln('veslint: tsconfig ${project} does not exist')
			return ServerAnswer{
				id:     id
				code:   1
				stderr: errors.str()
			}
		}
		project_override = os.abs_path(project)
	}
	mut entries := []RuleFile{cap: files.len}
	mut tsconfigs := []string{}
	// The documents of the .vue files, by path as given: freed when the answer is ready.
	mut docs := map[string]&vue.Document{}
	// The same for the .svelte files.
	mut sdocs := map[string]&svelte.Document{}
	defer {
		for _, mut doc in docs {
			doc.free()
		}
		for _, mut sdoc in sdocs {
			sdoc.free()
		}
	}
	for path in files {
		abs_path := os.abs_path(path)
		if note := loaded.file_notes[abs_path] {
			entries << RuleFile{
				path: path
				note: note
			}
			continue
		}
		if abs_path in loaded.unlinted {
			continue
		}
		css := loaded.is_css(abs_path)
		mut src := ''
		mut has_bom := false
		if text := texts[abs_path] {
			// The text of the editor, without a BOM; the file has one when it starts so on disk.
			src, has_bom = offsets.strip_bom(text)
			has_bom = has_bom || disk_has_bom(abs_path)
		} else {
			disk, bom, not_utf8 := read_source(path) or {
				errors.writeln('veslint: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stderr: errors.str()
				}
			}
			src = disk
			has_bom = bom
			if css {
				// Nothing to tell TypeScript.
			} else if not_utf8 {
				s.set_served(abs_path, disk)
			} else {
				s.stop_serving(abs_path)
			}
		}
		if css {
			entries << RuleFile{
				path:     path
				abs_path: abs_path
				src:      src
				has_bom:  has_bom
				css:      true
			}
			continue
		}
		// A `.svelte.ts` module: tsgo reads its virtual code (svelte/module.v).
		mut module := svelte.ModuleVirtual{}
		if svelte.is_svelte_module_path(path) {
			module = s.svelte_parsers.module_virtual(src) or { svelte.ModuleVirtual{} }
			if module.inserted > 0 {
				s.set_served(abs_path, module.code)
			}
		}
		is_vue := rules.is_vue_path(path)
		mut twin_code := ''
		if is_vue {
			vue_options := loaded.vue_parse_options(abs_path)
			s.vue_options[abs_path] = vue_options
			mut doc := s.vue_parsers.parse(src, vue_options) or {
				errors.writeln('veslint: ${path}: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stderr: errors.str()
				}
			}
			if doc.crash != '' {
				entries << RuleFile{
					path:     path
					abs_path: abs_path
					fatal:    doc.crash
				}
				doc.free()
				continue
			}
			if doc.script.lang == .js {
				doc.free()
				errors.writeln(vue_javascript_warning(path))
				continue
			}
			warning := vue_template_warning(path, doc)
			if warning != '' {
				errors.writeln(warning)
			}
			twin_code = doc.script.code
			s.set_twin(rules.vue_twin_path(abs_path), twin_code)
			docs[path] = doc
		}
		is_svelte := rules.is_svelte_path(path)
		if is_svelte {
			svelte_options := loaded.svelte_parse_options(abs_path)
			s.svelte_options[abs_path] = svelte_options
			mut sdoc := s.svelte_parsers.parse(src, svelte_options) or {
				errors.writeln('veslint: ${path}: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stderr: errors.str()
				}
			}
			if !svelte_is_typescript(sdoc) {
				sdoc.free()
				errors.writeln(svelte_javascript_warning(path))
				continue
			}
			twin_code = sdoc.program_code()
			s.set_twin(rules.svelte_twin_path(abs_path), twin_code)
			sdocs[path] = sdoc
		}
		named := if project_override == '' {
			loaded.named_projects(abs_path)
		} else {
			[]string{}
		}
		mut fatal := ''
		tsconfig := if named.len > 0 {
			''
		} else if project_override != '' {
			project_override
		} else {
			file_tsconfig(abs_path, loaded.config_entry(abs_path)) or {
				// Not in any project (run_rules).
				found, message := if is_vue || is_svelte {
					find_tsconfig(abs_path) or { '' }, ''
				} else {
					without_tsconfig(abs_path, loaded, lint_configs) or { '', '' }
				}
				if found == '' && message == '' {
					errors.writeln('veslint: ${err.msg()}')
					return ServerAnswer{
						id:     id
						code:   1
						stderr: errors.str()
					}
				}
				fatal = message
				found
			}
		}
		for t in named {
			if t !in tsconfigs {
				tsconfigs << t
			}
		}
		if tsconfig != '' && tsconfig !in tsconfigs {
			tsconfigs << tsconfig
		}
		if is_vue && tsconfig != '' {
			s.twin_configs[rules.vue_twin_path(abs_path)] = tsconfig
		}
		if is_svelte && tsconfig != '' {
			s.twin_configs[rules.svelte_twin_path(abs_path)] = tsconfig
		}
		entries << RuleFile{
			path:           path
			abs_path:       abs_path
			tsconfig:       tsconfig
			fatal:          fatal
			named:          named
			src:            src
			has_bom:        has_bom
			vue:            is_vue
			svelte:         is_svelte
			module:         module
			ts_path:        if is_vue {
				rules.vue_twin_path(abs_path)
			} else if is_svelte {
				rules.svelte_twin_path(abs_path)
			} else {
				abs_path
			}
			twin_code:      twin_code
			svelte_options: if is_svelte {
				s.svelte_options[abs_path] or { svelte.ParseOptions{} }
			} else {
				svelte.ParseOptions{}
			}
			vue_options:    if is_vue {
				s.vue_options[abs_path] or { vue.Options{} }
			} else {
				vue.Options{}
			}
		}
	}
	mut reports := []FileReport{}
	// No rule needs types: no program is built for them, as on the command line (Worker.open).
	lazy := !configs_need_types(lint_configs)
	// The same request as the last one, with the same texts (and the same files on disk) and the
	// same resolution of its configuration, while tsgo has nothing new (no change since the last
	// snapshot, the same snapshot): the same answer.
	// The resolved configuration (loaded.resolved, made of the resolution, or the text of a
	// resolved JSON) stands for the configuration; without one the answer is not kept. Nor is it with
	// the `import-x/*` rules, which read files nothing here knows of.
	modules_read := loaded.resolved.contains('import-x/') || entries.any(it.src.contains('import-x/'))
	key := if loaded.resolved == '' || !s.trees.enabled() || modules_read {
		''
	} else {
		answer_key(config, loaded.resolved + loaded.absent_rules.text(), project, fixes, entries)
	}
	if key != '' && key == s.last_key && s.changes.is_empty() && s.client != unsafe { nil }
		&& s.generation == s.last_generation && s.snap.snapshot == s.last_snapshot
		&& s.typed == s.last_typed {
		s.prof.files_ms = since_ms(phase)
		s.prof.reused = true
		return ServerAnswer{
			...s.last_answer
			id: id
		}
	}
	s.last_key = ''
	s.prof.files_ms = since_ms(phase)
	phase.restart()
	// The tsconfigs of the default project's files (find_file_projects) are virtual files.
	for path, text in default_project_tsconfigs(loaded, entries.filter(it.note == ''
		&& it.fatal == '' && !it.css).map(it.abs_path)) {
		s.set_twin(path, text)
	}
	if tsconfigs.len > 0 {
		s.snapshot_for(tsconfigs, lazy) or {
			s.stop()
			errors.writeln('veslint: ${err.msg()}')
			return ServerAnswer{
				id:     id
				code:   1
				stderr: errors.str()
			}
		}
		// The files whose configuration names projects take the first one that has them.
		opened := assign_named_projects(mut entries, s.snap) or {
			errors.writeln('veslint: ${err.msg()}')
			return ServerAnswer{
				id:     id
				code:   1
				stderr: errors.str()
			}
		}
		mut all := tsconfigs.clone()
		if opened.len > 0 {
			all << opened
			s.snapshot_for(all, lazy) or {
				s.stop()
				errors.writeln('veslint: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stderr: errors.str()
				}
			}
		}
		// The project typescript-eslint takes each file from, or its parsing error, as in a
		// single run of the command line.
		found := find_file_projects(mut s.client, mut entries, s.snap, loaded, lint_configs.map(configs_need_types([
			it,
		])), is_single_run(false), project_override != '') or {
			s.stop()
			errors.writeln('veslint: ${err.msg()}')
			return ServerAnswer{
				id:     id
				code:   1
				stderr: errors.str()
			}
		}
		if found.opened.len > 0 {
			all << found.opened
			s.snapshot_for(all, lazy) or {
				s.stop()
				errors.writeln('veslint: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stderr: errors.str()
				}
			}
		}
	}
	s.prof.snapshot_ms = since_ms(phase)
	mut stats := rules.Stats{}
	defer {
		s.prof.stats = stats
	}
	// The names each file shares with the components of its project (components.v).
	mut globals := map[int][]string{}
	plan := &LintPlan{
		loaded:               &loaded
		lint_configs:         lint_configs
		fixes:                fixes
		timeout:              s.timeout
		module_facts:         rules.new_module_facts()
		lazy:                 lazy
		component_extensions: component_extensions(entries, &loaded)
	}
	for index, f in entries {
		if s.queue.stop() {
			return ServerAnswer{
				id:        id
				cancelled: true
			}
		}
		if f.note != '' {
			reports << FileReport{
				stdout:   note_line(f.path, f.note) + '\n'
				problems: 1
				warnings: 1
			}
			continue
		}
		if f.fatal != '' {
			reports << FileReport{
				stdout:   fatal_report(f.path, f.fatal).stdout
				problems: 1
			}
			continue
		}
		config_index := loaded.file_config[f.abs_path] or { 0 }
		mut lint_config := lint_configs[config_index]
		if f.css {
			phase.restart()
			mut writer := FixWriter{}
			outcome, _ := lint_css_file(mut s.css_linter, mut writer, lint_config, f, false, fixes, mut
				stats) or {
				if err is rules.LintThrow {
					return thrown_answer(id, err.msg())
				}
				errors.writeln('veslint: ${f.path}: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stdout: reports.map(it.stdout).join('')
					stderr: errors.str()
				}
			}
			s.prof.lint_ms += since_ms(phase)
			reports << outcome.report
			continue
		}
		if f.abs_path in loaded.file_runes {
			// A runes function of the svelteConfig: what it gave for this file (file_language).
			lint_config = rules.LintConfig{
				...lint_config
				language: loaded.file_language(f.abs_path, lint_config.language)
			}
		}
		// As the command line it answers for (a single run, without --fix): the project service
		// leaves the file to a Program made for its tsconfig, whose current directory is the one
		// veslint runs in, when the tsconfig is the one the file is linted with.
		if config_index < loaded.configs.len && is_single_run(false) {
			root := loaded.configs[config_index].service_program_root
			if root != '' && f.tsconfig != '' && single_run_tsconfig(f.abs_path, root) == f.tsconfig {
				lint_config.program_directory = os.getwd()
			}
		}
		project_id := s.projects[f.tsconfig] or { '' }
		phase.restart()
		if project_id !in s.checkers {
			mut checker := rules.new_checker(s.client, s.snap.snapshot, project_of(s.snap,
				project_id)) or {
				s.stop()
				errors.writeln('veslint: ${err.msg()}')
				return ServerAnswer{
					id:     id
					code:   1
					stderr: errors.str()
				}
			}
			checker.set_project_directory(os.dir(f.tsconfig))
			if !s.typed {
				checker.defer_snapshot(project_id)
			}
			if plan.watches_globals(project_of(s.snap, project_id)) {
				checker.watch_globals()
			}
			mut asts := s.asts[f.tsconfig] or {
				created := &rules.DeclarationAsts{}
				s.asts[f.tsconfig] = created
				created
			}
			checker.share_declaration_asts(asts)
			checker.share_modules(s.modules)
			s.checkers[project_id] = checker
		}
		s.prof.checker_ms += since_ms(phase)
		mut checker := s.checkers[project_id] or {
			reports << FileReport{}
			continue
		}
		checker.set_lint_stop(s.queue)
		checker.set_has_bom(f.has_bom)
		checker.set_tree_cache(s.trees, f.abs_path)
		doc := docs[f.path] or { unsafe { nil } }
		sdoc := sdocs[f.path] or { unsafe { nil } }
		if f.vue {
			checker.set_vue(doc, f.ts_path)
		} else if f.svelte {
			checker.set_svelte(sdoc, f.ts_path, s.svelte_parsers.parsers)
		} else if f.module.inserted > 0 {
			checker.set_svelte_module(f.src, f.module.code, f.module.at, f.module.inserted)
		}
		phase.restart()
		result := checker.lint_file(if (f.vue && doc.script.jsx) || (f.svelte && sdoc.options.jsx)
			|| (!f.vue && !f.svelte && treesitter.uses_jsx_dialect(f.path)) {
			s.tsx_parser
		} else {
			s.parser
		}, lint_config, f.src, if f.vue || f.svelte { f.abs_path } else { f.ts_path }, mut stats) or {
			if err.msg() == rules.lint_stopped {
				// Given up between two rules: what the checker holds is what tsgo answered.
				return ServerAnswer{
					id:        id
					cancelled: true
				}
			}
			if err is rules.LintThrow {
				return thrown_answer(id, err.msg())
			}
			// The checkers of this snapshot may hold what that run left half done.
			s.stop()
			errors.writeln('veslint: ${f.path}: ${err.msg()}')
			return ServerAnswer{
				id:     id
				code:   1
				stdout: reports.map(it.stdout).join('')
				stderr: errors.str()
			}
		}
		s.prof.lint_ms += since_ms(phase)
		phase.restart()
		report := file_report(f.path, f.src, result, fixes, doc, sdoc)
		s.prof.report_ms += since_ms(phase)
		reports << report
		if result.globals.len > 0 {
			globals[index] = result.globals
		}
	}
	if globals.len > 0 {
		again := s.lint_turns(plan, entries, globals) or {
			s.stop()
			errors.writeln('veslint: ${err.msg()}')
			return ServerAnswer{
				id:     id
				code:   1
				stderr: errors.str()
			}
		}
		if s.client == unsafe { nil } {
			// TypeScript starts again with virtual files.
			return s.lint_loaded(id, config, loaded, project, files, texts, fixes)
		}
		for index, outcome in again {
			reports[index] = outcome.report
		}
	}
	mut out := strings.new_builder(4096)
	mut problems := 0
	mut warnings := 0
	for report in reports {
		errors.write_string(report.stderr)
		out.write_string(report.stdout)
		problems += report.problems
		warnings += report.warnings
	}
	errors.writeln(summary_line(problems, entries.len, warnings))
	answer := ServerAnswer{
		id:     id
		code:   if problems - warnings > 0 { 1 } else { 0 }
		stdout: out.str()
		stderr: errors.str()
	}
	if key != '' && s.client != unsafe { nil } {
		s.last_key = key
		s.last_answer = answer
		s.last_generation = s.generation
		s.last_snapshot = s.snap.snapshot
		s.last_typed = s.typed
	}
	return answer
}

// lint_turns lints again the files that share `globals` with the components of their project
// (components.v), and leaves the program to have its texts again with the next snapshot. Without a
// client after it, TypeScript has to be started with virtual files and everything linted again.
fn (mut s Server) lint_turns(plan &LintPlan, entries []RuleFile, globals map[int][]string) !map[int]FileOutcome {
	mut w := &Worker{
		client:         s.client
		snap:           s.snap
		files:          entries.clone()
		tsconfigs:      s.open_projects.clone()
		projects:       s.projects.clone()
		checkers:       s.checkers.move()
		parser:         s.parser
		tsx_parser:     s.tsx_parser
		modules:        s.modules
		vue_parsers:    s.vue_parsers
		svelte_parsers: s.svelte_parsers
		raw_components: s.raw_components.move()
	}
	w.mark_last_files(plan)
	defer {
		s.snap = w.snap
		s.projects = w.projects.clone()
		s.checkers = w.checkers.move()
		s.vue_parsers = w.vue_parsers
		s.svelte_parsers = w.svelte_parsers
		s.raw_components = w.raw_components.move()
	}
	if !w.client.has_virtual_fs() {
		if w.shares_globals(plan, globals)! {
			s.virtual_fs = true
			w.drop_checkers()
			s.stop()
		}
		return map[int]FileOutcome{}
	}
	outcomes, entered := w.lint_again(plan, globals, s.twins)!
	for a in entered {
		changes := w.leave(a)
		s.changes.changed << changes.changed
		s.changes.deleted << changes.deleted
	}
	return outcomes
}

// answer_key is what an answer of lint_loaded is made of: the request, the resolution of its
// configuration and the text of each file (as read or given).
fn answer_key(config string, resolved string, project string, fixes bool, entries []RuleFile) string {
	mut key := strings.new_builder(1024)
	for part in [config, resolved, project, fixes.str()] {
		key.write_string(part.len.str())
		key.write_u8(`:`)
		key.write_string(part)
	}
	for f in entries {
		for part in [f.path, f.note, f.tsconfig, f.named.join('\n'), f.has_bom.str(), f.src] {
			key.write_string(part.len.str())
			key.write_u8(`:`)
			key.write_string(part)
		}
	}
	return key.str()
}

// snapshot_for makes sure tsgo runs, has `tsconfigs` open and has read what changed: the snapshot
// of the last request is kept when nothing did, with the checkers and what they already asked.
// With `lazy` (no rule of the request needs types) a snapshot without programs will do.
fn (mut s Server) snapshot_for(tsconfigs []string, lazy bool) ! {
	if s.client == unsafe { nil } {
		mut client := if s.twins.len > 0 || s.virtual_fs {
			tsgo.start_virtual(tsgo.binary_path(), os.dir(tsconfigs[0]), s.timeout, map[string]string{},
				s.twins)!
		} else {
			tsgo.start_serving(tsgo.binary_path(), os.dir(tsconfigs[0]), s.timeout)!
		}
		for path, text in s.served {
			client.serve(path, text)
		}
		s.client = client
		_ = s.client.initialize()!
		s.included = map[string]bool{}
		s.served_configs = []
		s.include_twins()!
		s.open_projects = tsconfigs.clone()
		s.typed = !lazy
		s.snap = if lazy {
			config_snapshot(mut s.client, tsgo.UpdateSnapshotResponse{ snapshot: no_snapshot },
				s.open_projects)!
		} else {
			s.client.create_snapshot(s.open_projects)!
		}
		s.projects = map_projects(s.open_projects, s.snap)!
		s.dispose_checkers()
		s.asts = map[string]&rules.DeclarationAsts{}
		s.changes = tsgo.FileChangeSet{}
		return
	}
	for tsconfig in s.include_twins()! {
		s.changes.changed << tsconfig
	}
	mut opened := []string{}
	for tsconfig in tsconfigs {
		if tsconfig !in s.open_projects {
			s.open_projects << tsconfig
			opened << tsconfig
		}
	}
	if !s.typed {
		if lazy && opened.len == 0 && s.changes.is_empty() {
			return
		}
		if lazy && opened.len == 0 && only_sources_changed(s.changes) {
			// The texts of source files do not change what a tsconfig parses to (its files are
			// found by name): only the checkers' snapshots, made by a file that asked for types,
			// have the old texts.
			s.forget_asts(s.changes)
			s.drop_checkers()!
			s.changes = tsgo.FileChangeSet{}
			return
		}
		// The tsconfig files are parsed again (a change may be one of them), and the checkers'
		// snapshots are of files that changed; the first request with a rule that needs types
		// builds the programs.
		s.forget_asts(s.changes)
		s.drop_checkers()!
		s.typed = !lazy
		s.snap = if lazy {
			config_snapshot(mut s.client, tsgo.UpdateSnapshotResponse{ snapshot: no_snapshot },
				s.open_projects)!
		} else {
			s.client.create_snapshot(s.open_projects)!
		}
		s.changes = tsgo.FileChangeSet{}
		s.projects = map_projects(s.open_projects, s.snap)!
		return
	}
	if opened.len == 0 && s.changes.is_empty() {
		return
	}
	$if windows || macos {
		// tsgo compares the name of a created file, case by case, with the patterns of the
		// `include` of a tsconfig, whose directory is as it was given (`D:/`), while it writes the
		// drive of a created file in lower case: the file did not enter the project. A directory it
		// compares without the case, and one that was created has the files of the project listed
		// again.
		for path in s.changes.created.clone() {
			dir := os.dir(path)
			if dir !in s.changes.created {
				s.changes.created << dir
			}
		}
	}
	previous := s.snap.snapshot
	s.forget_asts(s.changes)
	s.snap = s.client.update_snapshot_files(s.snap, opened, s.changes)!
	s.changes = tsgo.FileChangeSet{}
	s.projects = map_projects(s.open_projects, s.snap)!
	s.dispose_checkers()
	if previous != s.snap.snapshot {
		s.client.release_snapshot(previous)!
	}
}

// source_extensions are those of the files whose text a tsconfig.json does not read: what it reads
// is JSON (itself and the files it extends) and the names of the files in its directories.
const source_extensions = ['.ts', '.tsx', '.mts', '.cts', '.js', '.jsx', '.mjs', '.cjs', '.vue',
	'.svelte']

// style_extensions are those of the style sheets, which TypeScript does not read.
const style_extensions = ['.css', '.pcss', '.postcss', '.scss', '.sass', '.less', '.sss', '.styl']

// only_sources_changed: the changes are only of the text of source files (none created, deleted
// or reset), which leave the parsed tsconfig files as they are.
fn only_sources_changed(changes tsgo.FileChangeSet) bool {
	return changes.created.len == 0 && changes.deleted.len == 0 && !changes.invalidate_all
		&& changes.changed.map(os.file_ext(it).to_lower()).all(it in source_extensions || it in style_extensions)
}

// include_twins runs include_twins (vue_files.v) for the twins tsgo has not been looked at for:
// it gives the tsconfig files it served again.
fn (mut s Server) include_twins() ![]string {
	mut twins := map[string][]string{}
	mut fresh := false
	for twin, tsconfig in s.twin_configs {
		twins[tsconfig] << twin
		if twin !in s.included {
			fresh = true
			s.included[twin] = true
		}
	}
	if !fresh || !s.client.has_virtual_fs() {
		return []string{}
	}
	served := include_twins(mut s.client, twins)!
	for tsconfig in served {
		if tsconfig !in s.served_configs {
			s.served_configs << tsconfig
		}
	}
	return served
}

// set_twin gives tsgo the twin of a .vue file with `code` from the next snapshot on. A tsgo started
// without virtual files is stopped: the next snapshot starts one with them.
fn (mut s Server) set_twin(path string, code string) {
	if existing := s.twins[path] {
		if existing == code {
			return
		}
	}
	s.twins[path] = code
	if s.client == unsafe { nil } {
		return
	}
	if !s.client.has_virtual_fs() {
		s.stop()
		return
	}
	if s.client.serve_virtual(path, code) {
		s.changes.created << path
	} else {
		s.changes.changed << path
	}
}

// update_twins gives the twins of the .vue and .svelte files that changed on disk, or whose unsaved text is
// forgotten, the code of the file on disk, and drops those of the ones deleted: tsgo does not read
// a .vue file, only its twin.
fn (mut s Server) update_twins(request map[string]json2.Any) {
	forgotten := request_paths(request, 'forget')
	for key in ['changed', 'created', 'forget'] {
		for path in request_paths(request, key) {
			twin := rules.vue_twin_path(path)
			// While the editor has unsaved text, the twin has its code.
			if twin !in s.twins || (path in s.served && path !in forgotten) {
				continue
			}
			src, _, _ := read_source(path) or { continue }
			if rules.is_svelte_path(path) {
				mut sdoc := s.svelte_parsers.parse(src, s.svelte_options[os.abs_path(path)] or {
					svelte.ParseOptions{}
				}) or { continue }
				code := sdoc.program_code()
				sdoc.free()
				s.set_twin(twin, code)
				continue
			}
			mut doc := s.vue_parsers.parse(src, s.vue_options[os.abs_path(path)] or { vue.Options{} }) or {
				continue
			}
			code := doc.script.code
			doc.free()
			s.set_twin(twin, code)
		}
	}
	for path in request_paths(request, 'deleted') {
		twin := rules.vue_twin_path(path)
		if twin !in s.twins {
			continue
		}
		s.twins.delete(twin)
		if s.client != unsafe { nil } {
			s.client.remove_virtual(twin)
		}
		s.changes.deleted << twin
	}
}

// disk_has_bom: the file starts with a UTF-8 BOM on disk.
fn disk_has_bom(path string) bool {
	mut f := os.open(path) or { return false }
	defer {
		f.close()
	}
	mut head := []u8{len: 3}
	n := f.read(mut head) or { return false }
	return n == 3 && head.bytestr() == offsets.utf8_bom
}
