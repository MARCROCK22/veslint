module importx

import json2
import jsregexp

// The resolution of the modules a file names as the settings of eslint-plugin-import-x say
// (src/utils/resolve.ts and legacy-resolver-settings.ts).

// Modules is what is known of the modules of a run: the files read, and a Resolver for each group of
// settings. It belongs to one thread.
@[heap]
pub struct Modules {
	category_for ExportsCategory = unsafe { nil }
pub mut:
	// The names of the `declare module '…'` of the declaration files, by path (no-duplicates).
	declared map[string][]string
	// The types the comments of the modules declare, by path (namespace).
	typedefs map[string]TypeNames
	// facts are the facts of the modules, which the threads of a run share.
	facts &FactsStore = unsafe { nil }
mut:
	files     &Files = &Files{}
	resolvers map[string]&Resolver
	graphs    map[string]&ModuleGraph
	interop   map[string]bool
}

// TypeNames are the names of the types of a module, or that they are not known.
pub struct TypeNames {
pub:
	names   []string
	unknown bool
}

pub fn new_modules(category_for ExportsCategory) &Modules {
	return &Modules{
		category_for: category_for
	}
}

// forget drops everything, for a server to see the changes of the files.
pub fn (mut m Modules) forget() {
	m.files.forget()
	m.resolvers.clear()
	m.declared.clear()
	m.typedefs.clear()
	m.graphs.clear()
	m.interop.clear()
	if m.facts != unsafe { nil } {
		m.facts.forget()
	}
}

// resolver is the Resolver of some settings in the directory ESLint runs in.
pub fn (mut m Modules) resolver(settings map[string]json2.Any, cwd string) &Resolver {
	own := own_settings(settings)
	return m.resolver_of(own, settings_key(own, cwd), cwd)
}

// own_settings are the settings of the plugin.
fn own_settings(settings map[string]json2.Any) map[string]json2.Any {
	mut own := map[string]json2.Any{}
	for key, value in settings {
		if key.starts_with('import-x/') {
			own[key] = value
		}
	}
	return own
}

fn settings_key(own map[string]json2.Any, cwd string) string {
	return if own.len == 0 { cwd } else { cwd + '\0' + json2.encode(own) }
}

fn (mut m Modules) resolver_of(own map[string]json2.Any, key string, cwd string) &Resolver {
	if known := m.resolvers[key] {
		return known
	}
	made := new_resolver(own, cwd, m.category_for, mut m.files)
	m.resolvers[key] = made
	return made
}

// graph gives what a rule asks of the modules of a file with some settings.
pub fn (mut m Modules) graph(settings map[string]json2.Any, cwd string, given GraphSettings, file string) &ModuleGraph {
	own := own_settings(settings)
	base := settings_key(own, cwd)
	key := '${base}\0${int(given.parser)}${int(given.jsx)}${int(given.no_parse)}${given.tsconfigs.join('\0')}'
	mut found := m.graphs[key] or {
		made := new_graph(key, own, given, m.resolver_of(own, base, cwd), m.facts, m.es_module_interop(if given.tsconfigs.len == 0 {
			[cwd]
		} else {
			given.tsconfigs
		}))
		m.graphs[key] = made
		made
	}
	found.context_file = file
	return found
}

// ResolverKind is what implements a resolver of the settings.
enum ResolverKind as u8 {
	missing    // nothing: the node resolver goes without the old package
	node       // createNodeResolver, or eslint-import-resolver-node
	typescript // eslint-import-resolver-typescript
	custom     // JavaScript veslint does not run
	invalid
	// The ones of other_resolvers.v.
	alias
	alias_array
	custom_alias
	jest
	vite
	meteor
	reactnative
	react_native
	nuxt
	jsconfig
	module_alias
	root_import
	exports
	exports_imports
	require
	oxc
}

// Step is a resolver of the settings.
struct Step {
	name    string
	kind    ResolverKind
	options map[string]json2.Any
	entry   LegacyEntry // the options as they are written
	compat  bool        // importXResolverCompat made it, of a resolver of the old setting
	// The resolvers of the options, made when they are first needed.
mut:
	node       []&Enhanced // the ones tried in order: the options, then their `paths`
	typescript &TypeScriptResolver = unsafe { nil }
	legacy     &LegacyNode         = unsafe { nil }
	other      &OtherResolver      = unsafe { nil }
}

// Resolver finds the modules the files name, with some settings.
@[heap]
pub struct Resolver {
	cwd          string
	next         bool // import-x/resolver-next
	category_for ExportsCategory = unsafe { nil }
	entries      []LegacyEntry
	internal     ?jsregexp.JsRegex
	folders      []string
	ignored      []jsregexp.JsRegex
	valid        []string
pub:
	core_modules []string
pub mut:
	files &Files
mut:
	steps         []&Step
	steps_of      map[string]&Step        // the steps of the old setting, by the name and what implements it
	loaded        map[string]ResolverKind // what each name is for the files of a directory
	homes         map[int]string          // the directory of the package of each resolver of other_resolvers.v
	plugin        ?string                 // the directory of the plugin, '' when it is not installed
	require       &Enhanced = unsafe { nil }
	found         map[string]string
	real_packages map[string]string
}

// LegacyEntry is an entry of import-x/resolver, after the names that repeat.
struct LegacyEntry {
	name    string
	enabled bool
	options map[string]json2.Any
	// The options as they are written, and whether there are any.
	value     json2.Any = json2.Any(json2.null)
	has_value bool
	kind      ResolverKind // missing: to be loaded by its name
	given     bool         // the resolver itself is in the setting
}

fn new_resolver(settings map[string]json2.Any, cwd string, category_for ExportsCategory, mut files Files) &Resolver {
	mut steps := []&Step{}
	next := is_truthy(settings['import-x/resolver-next'] or { json2.Any(json2.null) })
	mut entries := []LegacyEntry{}
	if next {
		value := settings['import-x/resolver-next'] or { json2.Any('') }
		for i, item in if value is []json2.Any { value } else { [value] } {
			steps << next_step(item, i)
		}
	} else {
		mut setting := json2.Any(json2.null)
		for name in ['import-x/resolver-legacy', 'import-x/resolver'] {
			if !is_truthy(setting) {
				setting = settings[name] or { json2.Any(json2.null) }
			}
		}
		if !is_truthy(setting) {
			setting = json2.Any({
				'node': settings['import-x/resolve'] or { json2.Any(json2.null) }
			})
		}
		entries = legacy_entries(setting)
	}
	mut internal := ?jsregexp.JsRegex(none)
	if value := settings['import-x/internal-regex'] {
		if is_truthy(value) {
			if pattern := regexp_of(value) {
				internal = pattern
			}
		}
	}
	mut ignored := []jsregexp.JsRegex{}
	if value := settings['import-x/ignore'] {
		if value is []json2.Any {
			for item in value {
				ignored << regexp_of(item) or { continue }
			}
		}
	}
	return &Resolver{
		cwd:          cwd
		next:         next
		category_for: category_for
		entries:      entries
		steps:        steps
		internal:     internal
		ignored:      ignored
		folders:      list_or(settings, 'import-x/external-module-folders', ['node_modules'])
		valid:        file_extensions(settings)
		core_modules: texts_of(settings['import-x/core-modules'] or { json2.Any([]json2.Any{}) })
		files:        files
	}
}

// regexp_of is `new RegExp(value)` of a text, or of a RegExp of an eslint.config, which crosses as
// {"regexp", "flags"}; any other object is the text JavaScript makes of it.
pub fn regexp_of(value json2.Any) !jsregexp.JsRegex {
	mut pattern := text_of(value)
	mut flags := ''
	if value is map[string]json2.Any {
		pattern = text_of(value['regexp'] or { json2.Any('[object Object]') })
		// `g`, `y` and `d` do not change whether there is a match; the ones `search` is asked do not either.
		flags = text_of(value['flags'] or { json2.Any('') }).replace_each(['g', '', 'd', '', 'v',
			'u'])
	}
	return jsregexp.js_regex_new(pattern, flags)
}

// next_step is an entry of import-x/resolver-next: the object createNodeResolver or
// createTypeScriptImportResolver made, with its options (eslint_config.v), or another one.
fn next_step(item json2.Any, index int) &Step {
	mut name := "settings['import-x/resolver-next'][${index}]"
	mut kind := ResolverKind.invalid
	mut options := map[string]json2.Any{}
	if item is map[string]json2.Any {
		own := text_of(item['name'] or { json2.Any('') })
		if own != '' {
			name = own
		}
		if (item['interfaceVersion'] or { json2.Any(0) }).int() == 3 {
			kind = .custom
			if given := item['options'] {
				options = object_of(given)
				entry := LegacyEntry{
					name:      name
					value:     given
					has_value: true
					options:   options
				}
				if of := item['package'] {
					return &Step{
						name:    name
						kind:    if entry.has_functions() {
							ResolverKind.custom
						} else {
							package_kind(text_of(of))
						}
						options: options
						entry:   entry
						compat:  true
					}
				}
				kind = match own {
					'eslint-plugin-import-x:node' { ResolverKind.node }
					'eslint-import-resolver-typescript' { ResolverKind.typescript }
					'eslint-import-resolver-oxc' { ResolverKind.oxc }
					'eslint-import-resolver-vite' { ResolverKind.vite }
					else { ResolverKind.custom }
				}
				return &Step{
					name:    name
					kind:    kind
					options: options
					entry:   entry
				}
			}
		}
	}
	return &Step{
		name:    name
		kind:    kind
		options: options
	}
}

// package_kind is the resolver a package has.
fn package_kind(name string) ResolverKind {
	return match name {
		'eslint-import-resolver-node' { ResolverKind.node }
		'eslint-import-resolver-typescript' { ResolverKind.typescript }
		else { other_resolvers[name] or { ResolverKind.custom } }
	}
}

fn object_of(value json2.Any) map[string]json2.Any {
	return if value is map[string]json2.Any { value.clone() } else { map[string]json2.Any{} }
}

// legacy_entries ports normalizeConfigResolvers: the last entry with a name counts, in the place of
// the first one.
fn legacy_entries(setting json2.Any) []LegacyEntry {
	mut out := []LegacyEntry{}
	for item in if setting is []json2.Any { setting } else { [setting] } {
		mut found := []LegacyEntry{}
		match item {
			string {
				found << LegacyEntry{
					name:    item
					enabled: true
				}
			}
			map[string]json2.Any {
				name := text_of(item['name'] or { json2.Any('') })
				resolver := item['resolver'] or { json2.Any(json2.null) }
				if name != '' && is_truthy(resolver) {
					mut kind := ResolverKind.custom
					if resolver is map[string]json2.Any {
						kind = package_kind(text_of(resolver['package'] or { json2.Any('') }))
					}
					found << LegacyEntry{
						name:      name
						enabled:   is_truthy(item['enable'] or { json2.Any(true) })
						options:   object_of(item['options'] or { json2.Any('') })
						value:     item['options'] or { json2.Any(json2.null) }
						has_value: 'options' in item
						kind:      kind
						given:     true
					}
				} else {
					for key, value in item {
						found << LegacyEntry{
							name:      key
							enabled:   value !is bool || value as bool
							options:   object_of(value)
							value:     value
							has_value: value !is bool
						}
					}
				}
			}
			else {
				found << LegacyEntry{
					name:  ''
					kind:  .invalid
					given: true
				}
			}
		}
		for entry in found {
			mut at := -1
			for i, other in out {
				if other.name == entry.name {
					at = i
				}
			}
			if at < 0 {
				out << entry
			} else {
				out[at] = entry
			}
		}
	}
	return out
}

// unsupported is the name of a resolver for the file that veslint cannot run, '' when there is none.
pub fn (mut r Resolver) unsupported(file string) string {
	if r.next {
		for step in r.steps {
			if step.kind == .custom || r.is_program(step.kind, step.entry) {
				return step.name
			}
		}
		return ''
	}
	for entry in r.entries {
		if entry.enabled && r.kind_of(entry, file) or { ResolverKind.missing } == .custom {
			return entry.name
		}
	}
	return ''
}

// legacy_node_names are the names of the node resolver in the old setting.
const legacy_node_names = ['node', 'eslint-import-resolver-node']

// has_functions tells whether an option is JavaScript (`packageFilter`…), as eslint_config.v writes it.
fn (e &LegacyEntry) has_functions() bool {
	for _, value in e.options {
		if value is map[string]json2.Any && 'javascript' in value {
			return true
		}
	}
	return false
}

// kind_of is what implements an entry for a file: an error when ESLint reports one.
fn (mut r Resolver) kind_of(entry LegacyEntry, file string) !ResolverKind {
	if entry.given {
		if entry.kind == .invalid {
			return error('invalid resolver config')
		}
		return if entry.has_functions() || r.is_program(entry.kind, entry) {
			ResolverKind.custom
		} else {
			entry.kind
		}
	}
	if entry.has_functions() {
		return .custom
	}
	dir := dirname(file)
	key := entry.name + '\0' + dir
	kind := r.loaded[key] or {
		made := r.load(entry.name, file)
		r.loaded[key] = made
		made
	}
	if kind == .invalid {
		return error('unable to load resolver "${entry.name}".')
	}
	return if r.is_program(kind, entry) { ResolverKind.custom } else { kind }
}

// load ports loadResolver: which module has the name for a file.
fn (mut r Resolver) load(name string, file string) ResolverKind {
	plugin := r.plugin_directory()
	dir := dirname(file)
	mut path := ''
	for target in ['eslint-import-resolver-${name}', name] {
		path = r.required(dir, target)
		if path == '' && plugin != '' {
			path = r.required(plugin, target)
		}
		if path != '' {
			break
		}
	}
	if path == '' {
		base := r.package_directory(file) or { r.cwd }
		path = r.required(r.cwd, resolve(base, name))
	}
	if path == '' {
		if name in legacy_node_names {
			return .missing
		}
		// Without the plugin, which veslint does not need, its best known resolver is not asked for either.
		if plugin == '' && name in ['typescript', 'eslint-import-resolver-typescript'] {
			return .typescript
		}
		return .invalid
	}
	found := r.files.closest_package(dirname(path)) or { return .custom }
	kind := package_kind(found.name())
	if kind == .custom && name == 'node' {
		return .missing
	}
	r.homes[int(kind)] = found.dir
	return kind
}

// required is the file `require(target)` loads from a directory, '' when there is none.
fn (mut r Resolver) required(dir string, target string) string {
	if r.require == unsafe { nil } {
		r.require = new_enhanced(EnhancedOptions{
			extensions:      ['.js', '.json', '.node']
			condition_names: ['node', 'require', 'module-sync', 'node-addons']
			main_fields:     ['main']
		}, mut r.files)
	}
	return r.require.resolve(dir, target) or { '' }
}

// entry_point is the file the package of a file is loaded from, '' without one.
pub fn (mut r Resolver) entry_point(file string) string {
	dir := r.package_directory(file) or { return '' }
	return r.required(r.cwd, dir)
}

// plugin_directory is where eslint-plugin-import-x is, for what it requires itself.
fn (mut r Resolver) plugin_directory() string {
	if known := r.plugin {
		return known
	}
	mut found := ''
	mut at := r.cwd
	for {
		path := join(join(at, 'node_modules'), 'eslint-plugin-import-x')
		if r.files.is_dir(path) {
			found = r.files.real_path(path)
			break
		}
		at = parent(at) or { break }
	}
	r.plugin = found
	return found
}

// package_directory ports pkgDir: the directory of the closest package.json above a file.
pub fn (mut r Resolver) package_directory(file string) ?string {
	mut at := file
	for {
		if r.files.exists(child(at, 'package.json')) {
			return at
		}
		at = parent(at) or { return none }
	}
	return none
}

// resolve ports the resolve of the plugin: the module `request` of `file`; `context_file` is the file
// being linted when `file` is another one. The error is the text of ESLint's `Resolve error`.
pub fn (mut r Resolver) resolve(request string, file string, context_file string) !Resolved {
	if request in r.core_modules {
		return Resolved{
			found: true
		}
	}
	key := dirname(file) + '\0' + request
	if path := r.found[key] {
		return Resolved{
			found: true
			path:  path
		}
	}
	mut found := Resolved{}
	if r.next {
		for mut step in r.steps {
			if step.kind == .invalid {
				return error('${step.name} is not a valid import resolver for eslint-plugin-import-x!')
			}
			found = r.ask(mut step, step.kind == .node && !step.compat, request, file)!
			if found.found || found.undefined {
				break
			}
		}
	} else {
		mut files := [file]
		if context_file != file && is_external_looking(request) {
			files << context_file
		}
		for source_file in files {
			found = r.resolve_legacy(request, source_file)!
			if found.found || found.undefined {
				break
			}
		}
	}
	if found.found {
		r.found[key] = found.path
	}
	return found
}

fn (mut r Resolver) resolve_legacy(request string, file string) !Resolved {
	mut kinds := []ResolverKind{}
	for entry in r.entries {
		kinds << r.kind_of(entry, file)!
	}
	for i, entry in r.entries {
		if !entry.enabled {
			continue
		}
		key := '${i}\0${int(kinds[i])}'
		mut step := r.steps_of[key] or {
			made := &Step{
				name:    entry.name
				kind:    kinds[i]
				options: entry.options
				entry:   entry
			}
			r.steps_of[key] = made
			made
		}
		if r.is_node_name(entry.name) {
			found := r.ask_node(mut step, request, file)
			if found.found {
				return found
			}
			if kinds[i] == .missing {
				continue
			}
		}
		found := r.ask(mut step, false, request, file)!
		if found.found || found.undefined {
			return found
		}
	}
	return Resolved{}
}

// is_node_name tells whether a name of the old setting is one of the node resolver.
fn (mut r Resolver) is_node_name(name string) bool {
	return name in legacy_node_names || (is_absolute(name) && r.plugin_directory() != ''
		&& name == r.required(r.plugin_directory(), 'eslint-import-resolver-node'))
}

// ask asks a resolver; `next`: the node one is createNodeResolver, not the old package.
fn (mut r Resolver) ask(mut step Step, next bool, request string, file string) !Resolved {
	match step.kind {
		.node {
			if next {
				if step.node.len == 0 {
					step.node << new_enhanced(node_options(step.options), mut r.files)
				}
				return ask_enhanced(mut step.node[0], request, file)
			}
			if step.legacy == unsafe { nil } {
				step.legacy = new_legacy_node(step.options, r.category_for, mut r.files)
			}
			return step.legacy.resolve(request, file)
		}
		.typescript {
			if step.typescript == unsafe { nil } {
				step.typescript = new_typescript_resolver(step.options, r.cwd, mut r.files)!
			}
			return step.typescript.resolve(request, file)!
		}
		.missing, .custom, .invalid {
			return Resolved{}
		}
		else {
			if step.other == unsafe { nil } {
				step.other = r.new_other(step.kind, step.entry, r.homes[int(step.kind)])
			}
			return step.other.resolve(request, file)!
		}
	}
}

// node_options are the options of createNodeResolver with its defaults.
fn node_options(values map[string]json2.Any) EnhancedOptions {
	mut options := enhanced_options(values)
	if 'extensions' !in values {
		options.extensions = ['.mjs', '.cjs', '.js', '.json', '.node']
	}
	if 'conditionNames' !in values {
		options.condition_names = ['import', 'require', 'default']
	}
	if 'mainFields' !in values {
		options.main_fields = ['module', 'main']
	}
	return options
}

// ask_enhanced ports the resolve of createNodeResolver.
fn ask_enhanced(mut resolver Enhanced, request string, file string) Resolved {
	if is_builtin(request) || request.starts_with('data:') {
		return Resolved{
			found: true
		}
	}
	path := resolver.resolve(dirname(file), request) or { return Resolved{} }
	return Resolved{
		found: path != ''
		path:  path
	}
}

// ask_node ports legacyNodeResolve: the options of eslint-import-resolver-node for the new resolver.
fn (mut r Resolver) ask_node(mut step Step, request string, file string) Resolved {
	if step.node.len == 0 {
		mut values := step.options.clone()
		modules := texts_of(values['moduleDirectory'] or { json2.Any([]json2.Any{}) })
		paths := texts_of(values['paths'] or { json2.Any([]json2.Any{}) }).filter(it !in modules)
		preserve := values['preserveSymlinks'] or { json2.Any(true) }
		core := text_or_bool(values['includeCoreModules'] or { json2.Any(true) })
		if extensions := values['extensions'] {
			values['extensions'] = json2.Any(texts_of(extensions).map(json2.Any(it)))
		}
		if 'moduleDirectory' in values && 'modules' !in values {
			values['modules'] = json2.Any(modules.map(json2.Any(it)))
		}
		if 'symlinks' !in values {
			values['symlinks'] = json2.Any(preserve is bool && !(preserve as bool))
		}
		if 'builtinModules' !in values {
			values['builtinModules'] = json2.Any(core)
		}
		step.node << new_enhanced(node_options(values), mut r.files)
		if paths.len > 0 {
			if 'modules' !in step.options {
				values['modules'] = json2.Any(paths.map(json2.Any(it)))
			}
			step.node << new_enhanced(node_options(values), mut r.files)
		}
	}
	for mut resolver in step.node {
		found := ask_enhanced(mut resolver, request, file)
		if found.found {
			return found
		}
	}
	return Resolved{}
}
