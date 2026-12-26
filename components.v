module main

import json2
import os
import rules
import tsgo

// The global names .vue and .svelte files share.
//
// A component without imports and exports is a script for TypeScript: what it declares is global, and
// the other scripts and modules of the project see it. In ESLint's program each component is the text
// typescript-eslint gives it when ESLint lints the file: the code its parser made. Until then, and for
// ever when ESLint does not lint it, it is the text on disk, which TypeScript reads as it is: most
// declarations of its scripts are read well, others not (the `interface` right after `<script setup>`,
// a last line without a semicolon), and TypeScript may read some in a template. So the program a file
// is linted with depends on its place in the run. veslint lints every file with one program, whose
// components are the linted ones with their code (vue_files.v), which is the same unless a name is
// declared in one of the texts and not in the other. The files where that may matter are few: those
// that take such a name from the global scope or declare it there (rules/outside_globals.v). They are
// linted again here with the program ESLint has at their turn, the consecutive ones with the same when
// nothing they use changes between them.
//
// Nothing of this happens in a project without components, where `moduleDetection: "force"` makes a
// module of every file, or when no file uses such a name.

// module_detection_force is TypeScript's ModuleDetectionKind.Force.
const module_detection_force = 3

// States of the program other than the turn of a file (Components.boundary): the program of the lint,
// and the one without any component, which a TypeScript file whose configuration has no
// extraFileExtensions has.
const lint_program = -2
const no_components = -3

// Component is a .vue or .svelte file of a project.
struct Component {
	path string
	twin string
	raw  string // the text on disk
	// index is its place among the files of the lint, -1 when it is not linted.
	index int = -1
	// present: the program of the lint has it, with its code.
	present bool
mut:
	code string // of its twin, when it is present
	// The declarations of each global name in the two texts, once read.
	raw_globals  map[string][]string
	code_globals map[string][]string
	code_read    bool
}

// Components are those of a tsconfig, with the state of the program: the components linted before the
// file `boundary` and that file have their code, the others the text on disk.
@[heap]
struct Components {
	tsconfig string
	// config is the text of the tsconfig with the files of the program in ESLint's order, and
	// config_without the one without components.
	config         string
	config_without string
	// reordered: the program of the lint has the files in another order.
	reordered bool
mut:
	list          []Component // in the order of the program
	boundary      int = lint_program
	served        map[string]string // the text each twin has now, and config_now the tsconfig ('': the one of the lint)
	config_now    string
	config_before ?string             // the text TypeScript was served for the tsconfig, if any
	declared      map[string]bool     // the names a component declares in one of its texts
	signatures    map[string]string   // signature, by its arguments
	script_words  map[string][]string // the names of `declared` in each script of the project
}

// component_extensions are the extensions of components a project of the lint may have: those of the
// linted files and the extraFileExtensions of the configurations.
fn component_extensions(files []RuleFile, loaded &LoadedConfig) []string {
	mut out := []string{}
	if files.any(it.vue) || loaded.configs.any('.vue' in it.extra_extensions) {
		out << '.vue'
	}
	if files.any(it.svelte) || loaded.configs.any('.svelte' in it.extra_extensions) {
		out << '.svelte'
	}
	return out
}

// watches_globals tells whether what a file of the project is told may depend on the texts of its
// components.
fn (plan &LintPlan) watches_globals(project tsgo.ProjectResponse) bool {
	return plan.component_extensions.len > 0 && !plan.lazy
		&& (project.compiler_options().module_detection or { 0 }) != module_detection_force
}

// sees_components tells whether the program of ESLint for a file has the components.
fn (plan &LintPlan) sees_components(f &RuleFile) bool {
	if f.vue || f.svelte {
		return true
	}
	index := plan.loaded.file_config[f.abs_path] or { 0 }
	return index < plan.loaded.configs.len
		&& plan.loaded.configs[index].extra_extensions.any(it in plan.component_extensions)
}

// ---- The components of a project ----

// ConfigFiles is what a tsconfig says of its files, its own or of the one it extends: `files` and
// `include` as absolute paths, none when it does not have them.
struct ConfigFiles {
	files   ?[]string
	include ?[]string
}

// config_files reads them, following `extends` as parseConfig does (a later one wins).
fn config_files(tsconfig string, root string, depth int) ConfigFiles {
	text := os.read_file(tsconfig) or { return ConfigFiles{} }
	raw := json2.decode[json2.Any](tsgo.strip_jsonc(text)) or { return ConfigFiles{} }
	if raw !is map[string]json2.Any {
		return ConfigFiles{}
	}
	config := raw.as_map()
	mut files := ?[]string(none)
	mut include := ?[]string(none)
	if depth < 20 {
		extended := config['extends'] or { json2.Any([]json2.Any{}) }
		for item in if extended is string { [json2.Any(extended)] } else { extended.as_array() } {
			path := extended_config(item.str(), os.dir(tsconfig)) or { continue }
			base := config_files(path, root, depth + 1)
			if own := base.files {
				files = own.clone()
			}
			if own := base.include {
				include = own.clone()
			}
		}
	}
	dir := os.dir(tsconfig)
	absolute := fn [dir, root] (item json2.Any) string {
		path := item.str().replace('\${configDir}', root)
		return (if os.is_abs_path(path) { path } else { os.join_path_single(dir, path) }).replace('\\',
			'/')
	}
	if own := config['files'] {
		files = own.as_array().map(absolute(it))
	}
	if own := config['include'] {
		include = own.as_array().map(absolute(it))
	}
	return ConfigFiles{
		files:   files
		include: include
	}
}

// extended_config is the file an `extends` names (getExtendsConfigPath): a path, or a file of a
// package.
fn extended_config(name string, dir string) ?string {
	if os.is_abs_path(name) || name.starts_with('./') || name.starts_with('../') {
		path := if os.is_abs_path(name) {
			name
		} else {
			os.norm_path(os.join_path_single(dir, name))
		}
		return if os.is_file(path) || path.ends_with('.json') { path } else { path + '.json' }
	}
	mut at := dir
	for {
		base := os.join_path(at, 'node_modules', name)
		for path in [base, base + '.json', os.join_path_single(base, 'tsconfig.json')] {
			if os.is_file(path) {
				return path
			}
		}
		up := os.dir(at)
		if up == at || up == '.' {
			return none
		}
		at = up
	}
	return none
}

// pattern_directory is the directory a pattern of `include` looks in.
fn pattern_directory(pattern string) string {
	mut parts := []string{}
	for part in pattern.split('/') {
		if part.contains_any('*?') {
			return parts.join('/')
		}
		parts << part
	}
	return if parts.last().contains('.') { parts[..parts.len - 1].join('/') } else { pattern }
}

// matches_name tells whether the last part of a pattern matches a file name: `*` is any characters
// and `?` one; a directory (a last part without them nor a dot) matches all it has.
fn matches_name(pattern string, name string) bool {
	if !pattern.contains_any('.*?') {
		return true
	}
	mut from, mut star, mut back := 0, -1, 0
	mut i := 0
	for i < name.len {
		if from < pattern.len && (pattern[from] == `?` || pattern[from] == name[i])
			&& pattern[from] != `*` {
			from++
			i++
		} else if from < pattern.len && pattern[from] == `*` {
			star = from
			back = i
			from++
		} else if star >= 0 {
			from = star + 1
			back++
			i = back
		} else {
			return false
		}
	}
	return pattern[from..].trim_left('*') == ''
}

// find_components are the files with one of the extensions under a directory, but in those TypeScript
// leaves out of a pattern: node_modules and the like and the ones that start with a dot.
fn find_components(dir string, extensions []string, mut seen map[string]bool, mut out []string) {
	if dir in seen {
		return
	}
	seen[dir] = true
	mut entries := os.ls(dir) or { return }
	entries.sort()
	mut below := []string{}
	for name in entries {
		path := dir + '/' + name
		if extensions.any(name.ends_with(it)) {
			if os.is_file(path) {
				out << path
			}
		} else if !name.starts_with('.')
			&& name !in ['node_modules', 'bower_components', 'jspm_packages'] && os.is_dir(path) {
			below << path
		}
	}
	for path in below {
		find_components(path, extensions, mut seen, mut out)
	}
}

// config_text is the own text of a tsconfig with other files.
fn config_text(tsconfig string, files []string) string {
	text := os.read_file(tsconfig) or { '' }
	raw := json2.decode[json2.Any](tsgo.strip_jsonc(text)) or { json2.Any(map[string]json2.Any{}) }
	mut config := raw.as_map().clone()
	config['files'] = json2.Any(files.map(json2.Any(it)))
	config['include'] = json2.Any([]json2.Any{})
	return json2.encode(json2.Any(config))
}

fn is_twin(path string) bool {
	return path.ends_with(rules.vue_twin_suffix)
}

// program_files are the root files of ESLint's program for a tsconfig, the components with the names
// of their twins: a component comes where the first pattern that matches it is, which may not be the
// one that matches the name of its twin (`**/*.ts` does not have the .vue files).
fn (mut w Worker) program_files(tsconfig string, config ConfigFiles, extensions []string) ![]string {
	mut out := []string{}
	mut seen := map[string]bool{}
	files := config.files or { []string{} }
	for file in files {
		path := if extensions.any(file.ends_with(it)) { file + rules.vue_twin_suffix } else { file }
		if tsgo.path_key(path) !in seen {
			seen[tsgo.path_key(path)] = true
			out << path
		}
	}
	include := config.include or {
		if config.files == none {
			[os.dir(tsconfig).replace('\\', '/') + '/**/*']
		} else {
			[]string{}
		}
	}
	for i, pattern in include {
		// A tsconfig of its own for each pattern, that has the `exclude` of the project.
		probe := os.join_path_single(os.dir(tsconfig), 'veslint-components-${i}.json')
		w.client.serve_virtual(probe, '{"extends":${json_stringify('./' + os.file_name(tsconfig))},"files":[],"include":[${json_stringify(pattern)},${json_stringify(pattern + rules.vue_twin_suffix)}]}')
		parsed := w.client.parse_config_file(probe)!
		w.client.remove_virtual(probe)
		last := pattern.all_after_last('/')
		for name in parsed.file_names {
			if is_twin(name) && !matches_name(last, os.file_name(name.trim_string_right(rules.vue_twin_suffix))) {
				continue
			}
			if tsgo.path_key(name) !in seen {
				seen[tsgo.path_key(name)] = true
				out << name
			}
		}
	}
	return out
}

// may_differ tells whether the text on disk of a linted component may give the program something else
// than its code. A quick look: the declarations of both are compared when it cannot tell.
fn may_differ(f &RuleFile) bool {
	open := f.src.index('<script') or { return false }
	before := f.src[..open]
	body := f.src[open..].all_after_first('>').all_before('</script')
	if f.src.count('<script') != 1 || f.src.len == open + 7 {
		return true
	}
	// What is before the script must leave TypeScript at the start of a statement.
	if before.trim_space() != '' {
		if before.contains_any('`') || before.contains('/*') {
			return true
		}
		for pair in ['{}', '()', '[]'] {
			if before.count(pair[..1]) != before.count(pair[1..]) {
				return true
			}
		}
	}
	mut statements := 0
	mut last := ''
	mut module_text := false
	mut first := ''
	for line in body.split_into_lines() {
		text := line.trim_space()
		if text == '' || text.starts_with('//') {
			continue
		}
		if statements == 0 {
			first = text
		}
		statements++
		last = text
		module_text = module_text || line.starts_with('import ') || line.starts_with('export ')
	}
	if statements == 0 || (module_text && !body.contains('/*') && !body.contains('`')) {
		return false
	}
	// `<script …>` takes the statement after it, but for one that starts with a reserved word that
	// cannot go on an expression, and `</script>` goes on with one that has no semicolon.
	return before.trim_space() != '' || !['const ', 'enum ', 'import ', 'export '].any(first.starts_with(it))
		|| !last.ends_with(';')
}

// RawComponent is the text on disk of a component, with what was asked about it.
struct RawComponent {
	text string
	// module: it has an import or an export of its own, so it declares nothing global.
	module bool
	words  []string
mut:
	globals map[string][]string
	read    bool
}

fn new_raw_component(text string) RawComponent {
	mut module_text := false
	if !text.contains('/*') && !text.contains('`') && !text.contains('<!--') {
		for line in text.split_into_lines() {
			if line.starts_with('import ') || line.starts_with('export ') {
				module_text = true
				break
			}
		}
	}
	return RawComponent{
		text:   text
		module: module_text
		words:  if module_text { []string{} } else { words(text) }
	}
}

// raw_component is the one of a path with this text, kept from one lint to the next.
fn (mut w Worker) raw_component(path string, text string) RawComponent {
	if known := w.raw_components[path] {
		if known.text == text {
			return known
		}
	}
	found := new_raw_component(text)
	w.raw_components[path] = found
	return found
}

// ComponentTexts are the components of a tsconfig before TypeScript is asked for their declarations.
@[heap]
struct ComponentTexts {
	config ConfigFiles
mut:
	index_of map[string]int    // the linted ones, by the key of their twin
	present  map[string]string // the others the program of the lint has, with their code
	raw_of   map[string]string // the text on disk of those that are not linted, and their paths
	path_of  map[string]string
	// The words of the texts that may declare something else than the program of the lint has.
	names map[string]bool
}

// component_texts finds them, without any name when the program of ESLint cannot differ from the one
// of the lint. `others` are the components the program of the lint has that are not linted, with their
// code.
fn (mut w Worker) component_texts(plan &LintPlan, tsconfig string, others map[string]string) &ComponentTexts {
	if known := w.component_files[tsconfig] {
		return known
	}
	mut out := &ComponentTexts{
		config: config_files(tsconfig, os.dir(tsconfig), 0)
	}
	w.component_files[tsconfig] = out
	if !os.is_file(tsconfig) {
		// The project of a file outside of any other: it has only that file.
		return out
	}
	for i, f in w.files {
		if (f.vue || f.svelte) && f.tsconfig == tsconfig && f.fatal == '' && f.note == '' {
			out.index_of[tsgo.path_key(f.ts_path)] = i
		}
	}
	for twin, code in others {
		if tsgo.path_key(twin) !in out.index_of {
			out.present[tsgo.path_key(twin)] = code
		}
	}
	include := out.config.include or { []string{} }
	mut directories := include.map(pattern_directory(it))
	if out.config.include == none && out.config.files == none {
		directories << os.dir(tsconfig).replace('\\', '/')
	}
	mut paths := []string{}
	for file in out.config.files or { []string{} } {
		if plan.component_extensions.any(file.ends_with(it)) {
			paths << file
		}
	}
	mut seen := map[string]bool{}
	for directory in directories {
		find_components(os.norm_path(directory).replace('\\', '/'), plan.component_extensions, mut
			seen, mut paths)
	}
	for path in paths {
		key := tsgo.path_key(path + rules.vue_twin_suffix)
		if key in out.index_of || key in out.raw_of {
			continue
		}
		text, _, _ := read_source(path) or { continue }
		out.raw_of[key] = text
		out.path_of[key] = path
		for word in w.raw_component(path, text).words {
			out.names[word] = true
		}
	}
	// Patterns with an extension may have the .ts files and the components at other places.
	ordered := include.len > 1 && include.any(it.all_after_last('/').contains('.'))
	for _, i in out.index_of {
		f := w.files[i]
		if ordered || may_differ(&f) {
			for word in w.raw_component(f.abs_path, f.src).words {
				out.names[word] = true
			}
		}
	}
	return out
}

// may_share tells whether a file that shares `globals` may depend on the components of its tsconfig,
// without asking for their declarations.
fn (mut w Worker) may_share(plan &LintPlan, tsconfig string, globals []string, others map[string]string) !bool {
	texts := w.component_texts(plan, tsconfig, others)
	if texts.names.len == 0 {
		return false
	}
	if tsconfig !in w.component_names {
		w.component_names[tsconfig] = &Components{
			tsconfig: tsconfig
			declared: texts.names.clone()
		}
	}
	mut names := w.component_names[tsconfig] or { return false }
	return w.names_with(mut names, globals)!.len > 0
}

// read_components reads the components of a tsconfig that declare something global in one of their
// texts, with their declarations.
fn (mut w Worker) read_components(plan &LintPlan, tsconfig string, others map[string]string) !&Components {
	texts := w.component_texts(plan, tsconfig, others)
	mut fresh := []string{}
	for key, text in texts.raw_of {
		if key !in texts.present {
			twin := texts.path_of[key] + rules.vue_twin_suffix
			w.client.serve_virtual(twin, text)
			fresh << twin
		}
	}
	files := w.program_files(tsconfig, texts.config, plan.component_extensions)!
	// They enter the program with the first turn.
	for twin in fresh {
		w.client.remove_virtual(twin)
	}
	mut list := []Component{}
	for file in files {
		key := tsgo.path_key(file)
		if !is_twin(file) {
			continue
		}
		if i := texts.index_of[key] {
			list << Component{
				path:    w.files[i].abs_path
				twin:    w.files[i].ts_path
				raw:     w.files[i].src
				index:   i
				present: true
				code:    w.files[i].twin_code
			}
		} else if raw := texts.raw_of[key] {
			list << Component{
				path:    texts.path_of[key]
				twin:    file
				raw:     raw
				present: key in texts.present
				code:    texts.present[key]
			}
		}
	}
	w.read_raw_globals(tsconfig, mut list)!
	for i in 0 .. list.len {
		w.read_code_globals(tsconfig, mut list[i])!
	}
	list = list.filter(it.raw_globals.len > 0 || it.code_globals.len > 0)
	mut declaring := map[string]bool{}
	for c in list {
		declaring[tsgo.path_key(c.twin)] = true
	}
	// The order of the files in the program of the lint: the twins its patterns do not have are first
	// (include_twins).
	mut now := []string{}
	for file in project_of(w.snap, w.projects[tsconfig]).parsed_command_line.file_names {
		key := tsgo.path_key(file)
		if !is_twin(file) || key in declaring {
			now << key
		}
	}
	mut then := []string{}
	// The components that declare nothing stay in the program as they are.
	mut kept := []string{}
	for file in files {
		key := tsgo.path_key(file)
		present := key in texts.index_of || key in texts.present
		if !is_twin(file) || (key in declaring && present) {
			then << key
		}
		if !is_twin(file) || key in declaring || present {
			kept << file
		}
	}
	mut out := &Components{
		tsconfig:       tsconfig
		config:         config_text(tsconfig, kept)
		config_without: config_text(tsconfig, files.filter(!is_twin(it)))
		config_before:  w.client.served_text(tsconfig)
		reordered:      now != then
		list:           list
	}
	for c in out.list {
		if c.present {
			out.served[c.twin] = c.code
		}
		for name, _ in c.raw_globals {
			out.declared[name] = true
		}
		for name, _ in c.code_globals {
			out.declared[name] = true
		}
	}
	return out
}

// read_raw_globals reads the declarations of the texts on disk, in a project of their own without
// anything else.
fn (mut w Worker) read_raw_globals(tsconfig string, mut list []Component) ! {
	mut unread := []int{}
	for i, c in list {
		known := w.raw_component(c.path, c.raw)
		if !known.read && !known.module {
			unread << i
		}
	}
	if unread.len > 0 {
		// Where no pattern of another tsconfig finds them.
		directory := os.join_path(os.dir(tsconfig), 'node_modules', '.veslint')
		mut names := []string{}
		for i in unread {
			name := os.join_path_single(directory, '${i}.ts')
			names << name
			w.client.serve_virtual(name, list[i].raw)
		}
		config := os.join_path_single(directory, 'tsconfig.json')
		extended := json_stringify(tsconfig.replace('\\', '/'))
		listed := names.map(json_stringify(it.replace('\\', '/'))).join(',')
		w.client.serve_virtual(config, '{"extends":${extended},"compilerOptions":{"noLib":true,"lib":[],"types":[],"noResolve":true,"composite":false,"incremental":false},"include":[],"files":[${listed}]}')
		snap := w.client.create_snapshot([config])!
		for at, i in unread {
			found := w.globals_of(snap, config, names[at])!
			w.raw_components[list[i].path] = RawComponent{
				...w.raw_component(list[i].path, list[i].raw)
				globals: found
				read:    true
			}
			w.client.remove_virtual(names[at])
		}
		w.client.remove_virtual(config)
		w.client.release_snapshot(snap.snapshot)!
	}
	for i in 0 .. list.len {
		list[i].raw_globals = w.raw_component(list[i].path, list[i].raw).globals.clone()
	}
}

// read_code_globals reads the declarations of the code of a component in the program.
fn (mut w Worker) read_code_globals(tsconfig string, mut c Component) ! {
	if !c.present || c.code_read {
		return
	}
	c.code_globals = w.globals_of(w.snap, tsconfig, c.twin)!
	c.code_read = true
}

// globals_of are the global declarations of a file of a snapshot, nothing for a module.
fn (mut w Worker) globals_of(snap tsgo.UpdateSnapshotResponse, tsconfig string, file string) !map[string][]string {
	project := (map_projects([tsconfig], snap)!)[tsconfig]
	handle := project_of(snap, project).handle
	tree := w.client.source_file_ast_tree(snap.snapshot, handle, file)!
	found := tree.global_declarations()
	if found.len == 0 {
		return found
	}
	// A module has a symbol.
	symbols := w.client.symbols_at_locations(snap.snapshot, handle, [tree.node_handle(1)])!
	return if symbols.len > 0 && !symbols[0].is_null() { map[string][]string{} } else { found }
}

// ---- What a file depends on ----

// words are the names in a text.
fn words(text string) []string {
	mut out := []string{}
	mut start := -1
	for i, c in text {
		inside := c.is_alnum() || c == `_` || c == `$` || c >= 0x80
		if inside && start < 0 {
			start = i
		} else if !inside && start >= 0 {
			out << text[start..i]
			start = -1
		}
	}
	if start >= 0 {
		out << text[start..]
	}
	return out
}

// names_with are the names a component declares among those a file uses and the ones their
// declarations use, in the components and in the scripts of the project.
fn (mut w Worker) names_with(mut a Components, globals []string) ![]string {
	mut seen := map[string]bool{}
	mut left := globals.clone()
	mut out := []string{}
	project := project_of(w.snap, w.projects[a.tsconfig]).handle
	for left.len > 0 {
		name := left.pop()
		if name in seen {
			continue
		}
		seen[name] = true
		if name in a.declared {
			out << name
			for c in a.list {
				for text in c.raw_globals[name] or { []string{} } {
					left << words(text).filter(it in a.declared)
				}
				for text in c.code_globals[name] or { []string{} } {
					left << words(text).filter(it in a.declared)
				}
			}
		}
		// A script of the project may declare it too.
		symbol := w.client.resolve_name(w.snap.snapshot, project, name, rules.symbol_flags_global)!
		for declaration in symbol.declarations {
			path := tsgo.handle_path(declaration)
			if is_twin(path) || path.contains('.d.') {
				continue
			}
			if path !in a.script_words {
				a.script_words[path] = words(os.read_file(path) or { '' }).filter(it in a.declared)
			}
			left << a.script_words[path]
		}
	}
	return out
}

// signature is what the components declare for a name in a state of the program: the text of each
// declaration, in the order of the program. After a `const` or a `let`, TypeScript drops another
// declaration of the value.
fn (mut a Components) signature(name string, state int) string {
	key := '${state}/${name}'
	if known := a.signatures[key] {
		return known
	}
	mut parts := []string{}
	mut constant := false
	for i, c in a.list {
		texts := if state == no_components || (state == lint_program && !c.present) {
			[]string{}
		} else if state == lint_program || (c.index >= 0 && c.index <= state) {
			c.code_globals[name] or { []string{} }
		} else {
			c.raw_globals[name] or { []string{} }
		}
		for text in texts {
			value := ['const ', 'let ', 'var ', 'function ', 'class ', 'enum '].any(text.starts_with(it))
			if constant && value {
				continue
			}
			constant = constant || text.starts_with('const ') || text.starts_with('let ')
			parts << '${i}:${text}'
		}
	}
	found := parts.join('\n')
	a.signatures[key] = found
	return found
}

// differs tells whether a state gives a file another program than another state: `uses` are the names
// it depends on (names_with).
fn (mut a Components) differs(uses []string, from int, to int) bool {
	if from == lint_program && a.reordered && uses.len > 0 {
		return true
	}
	return uses.any(a.signature(it, from) != a.signature(it, to))
}

// state_of is the state of ESLint's program at the turn of a file.
fn (w &Worker) state_of(plan &LintPlan, index int) int {
	return if plan.sees_components(&w.files[index]) { index } else { no_components }
}

// ---- The program of a turn ----

// enter gives the program the state of a turn: a new snapshot, and new checkers with it.
fn (mut w Worker) enter(plan &LintPlan, mut a Components, state int) ! {
	mut changes := tsgo.FileChangeSet{}
	config := if state == no_components { a.config_without } else { a.config }
	if config != a.config_now {
		w.client.serve(a.tsconfig, config)
		a.config_now = config
		changes.changed << a.tsconfig
	}
	if state != no_components {
		for c in a.list {
			text := if c.index >= 0 && c.index <= state { c.code } else { c.raw }
			if now := a.served[c.twin] {
				if now == text {
					continue
				}
				changes.changed << c.twin
			} else {
				changes.created << c.twin
			}
			w.client.serve_virtual(c.twin, text)
			a.served[c.twin] = text
		}
	}
	previous := w.snap.snapshot
	w.snap = w.client.update_snapshot_files(w.snap, []string{}, changes)!
	w.projects = map_projects(w.tsconfigs, w.snap)!
	w.drop_checkers()
	if w.snap.snapshot != previous {
		w.client.release_snapshot(previous)!
	}
	w.last_of_project.clear()
	w.mark_last_files(plan)
	a.boundary = state
}

// leave gives the program back the texts it had in the lint, and tells what changes with that.
fn (mut w Worker) leave(a &Components) tsgo.FileChangeSet {
	mut changes := tsgo.FileChangeSet{}
	for c in a.list {
		now := a.served[c.twin] or { continue }
		if !c.present {
			w.client.remove_virtual(c.twin)
			changes.deleted << c.twin
		} else if now != c.code {
			w.client.serve(c.twin, c.code)
			changes.changed << c.twin
		}
	}
	if a.config_now != '' {
		if text := a.config_before {
			w.client.serve(a.tsconfig, text)
		} else {
			w.client.stop_serving(a.tsconfig)
		}
		changes.changed << a.tsconfig
	}
	return changes
}

// lint_again lints again, with the program ESLint has at their turn, the files of `globals` (the names
// each one shares, FileLint.globals) that depend on it.
fn (mut w Worker) lint_again(plan &LintPlan, globals map[int][]string, others map[string]string) !(map[int]FileOutcome, []&Components) {
	mut out := map[int]FileOutcome{}
	mut entered := []&Components{}
	mut of_tsconfig := map[string][]int{}
	for index, _ in globals {
		of_tsconfig[w.files[index].tsconfig] << index
	}
	for tsconfig, indexes in of_tsconfig {
		mut sharing := false
		for index in indexes {
			if w.may_share(plan, tsconfig, globals[index], others)! {
				sharing = true
				break
			}
		}
		if !sharing {
			continue
		}
		mut a := w.read_components(plan, tsconfig, others)!
		if a.declared.len == 0 {
			continue
		}
		mut uses := map[int][]string{}
		mut turns := []int{}
		mut without := []int{}
		for index in indexes.sorted() {
			state := w.state_of(plan, index)
			uses[index] = w.names_with(mut a, globals[index])!
			if a.differs(uses[index], lint_program, state) {
				if state == no_components {
					without << index
				} else {
					turns << index
				}
			}
		}
		// Those in a row with the same program for each of them.
		mut group := []int{}
		mut used := map[string]bool{}
		for i, index in turns {
			group << index
			for name in uses[index] {
				used[name] = true
			}
			if i + 1 == turns.len || a.differs(used.keys(), index, turns[i + 1]) {
				w.enter(plan, mut a, index)!
				w.lint_group(plan, group, mut out)!
				group.clear()
				used.clear()
			}
		}
		if without.len > 0 {
			w.enter(plan, mut a, no_components)!
			w.lint_group(plan, without, mut out)!
		}
		if a.boundary != lint_program {
			entered << a
		}
	}
	return out, entered
}

// shares_globals tells whether a file may depend on the components of its project.
fn (mut w Worker) shares_globals(plan &LintPlan, globals map[int][]string) !bool {
	for index, names in globals {
		if w.may_share(plan, w.files[index].tsconfig, names, map[string]string{})! {
			return true
		}
	}
	return false
}

// lint_shared_globals does so with what a lint gave, and puts the new outcomes in it.
fn (mut w Worker) lint_shared_globals(plan &LintPlan, mut out WorkerResult) {
	mut globals := map[int][]string{}
	for index, outcome in out.outcomes {
		if outcome.globals.len > 0 {
			globals[index] = outcome.globals
		}
	}
	if globals.len == 0 {
		return
	}
	if !w.client.has_virtual_fs() {
		// The components need a TypeScript started with virtual files.
		if w.shares_globals(plan, globals) or { false } {
			with_files := &LintPlan{
				...*plan
				virtual_fs: true
			}
			mut other := open_worker(with_files, w.files) or {
				out.failed = true
				out.failed_at = -1
				out.error = err.msg()
				return
			}
			other.lint_shared_globals(with_files, mut out)
			other.close()
		}
		return
	}
	again, _ := w.lint_again(plan, globals, map[string]string{}) or {
		out.failed = true
		out.failed_at = -1
		out.error = err.msg()
		return
	}
	for index, outcome in again {
		out.outcomes[index] = outcome
	}
}

// lint_group lints files with the program as it is, on several workers when they are many.
fn (mut w Worker) lint_group(plan &LintPlan, group []int, mut out map[int]FileOutcome) ! {
	count := worker_count(plan.fix, group.len, usable_cpus())
	if count <= 1 || !shares_session(plan) {
		for index in group {
			out[index] = w.lint(plan, index)!
		}
		return
	}
	files := group.map(w.files[it])
	shared := &SharedSession{
		owner: &Worker{
			client:      w.client
			snap:        w.snap
			files:       files
			tsconfigs:   w.tsconfigs
			projects:    w.projects
			parser:      w.parser
			tsx_parser:  w.tsx_parser
			modules:     w.modules
			start_ms:    w.start_ms
			snapshot_ms: w.snapshot_ms
		}
	}
	mut queue := &FileQueue{
		files: files
	}
	queue.split(count)
	mut threads := []thread WorkerResult{cap: count}
	for number in 1 .. count + 1 {
		threads << spawn run_worker(plan, queue, shared, number)
	}
	for r in threads.wait() {
		if r.failed {
			return error(r.error)
		}
		for index, outcome in r.outcomes {
			out[group[index]] = outcome
		}
	}
}

// ---- --fix ----

// take_turn gives the program the state of the turn of a file linted with --fix that shares `globals`,
// if it depends on it: the file has to be linted again then, before its fixes are applied.
fn (mut w Worker) take_turn(plan &LintPlan, index int, globals []string) !bool {
	tsconfig := w.files[index].tsconfig
	if tsconfig !in w.components {
		if !w.may_share(plan, tsconfig, globals, map[string]string{})! {
			return false
		}
		w.components[tsconfig] = w.read_components(plan, tsconfig, map[string]string{})!
	}
	mut a := w.components[tsconfig] or { return false }
	for i in 0 .. a.list.len {
		w.read_code_globals(tsconfig, mut a.list[i])!
	}
	state := w.state_of(plan, index)
	uses := w.names_with(mut a, globals)!
	if !a.differs(uses, a.boundary, state) {
		return false
	}
	w.enter(plan, mut a, state)!
	return true
}

// start_turn makes sure that the program has the code of a component before it is linted.
fn (mut w Worker) start_turn(plan &LintPlan, index int) ! {
	f := w.files[index]
	mut a := w.components[f.tsconfig] or { return }
	if (f.vue || f.svelte) && a.boundary != lint_program && a.boundary < index {
		w.enter(plan, mut a, index)!
	}
}

// keep_code keeps the code a fixed component has now.
fn (mut w Worker) keep_code(index int, code string) {
	f := w.files[index]
	w.files[index] = RuleFile{
		...f
		twin_code: code
	}
	mut a := w.components[f.tsconfig] or { return }
	for i, c in a.list {
		if c.index == index {
			a.list[i].code = code
			a.list[i].code_read = false
			a.served[c.twin] = code
			a.signatures.clear()
		}
	}
}
