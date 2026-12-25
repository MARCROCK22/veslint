module importx

import json2
import os

// A port of what eslint-import-resolver-node asks of `resolve/sync` 2.0.0-next.7: the plugin still
// tries it, where it is installed, for the modules its own node resolver does not find.

// ExportsCategory gives the category of node-exports-info of a range of versions of node (the most
// restrictive one): '' when there is none, an error for a text that is not a range.
pub type ExportsCategory = fn (range string) !string

// LegacyNode is that resolver with the options of a setting.
@[heap]
struct LegacyNode {
	extensions   []string
	modules      []string
	paths        []string
	core_modules bool
	preserve     bool
	// engines: the category depends on the package.json of the file; category is the fixed one.
	engines      bool
	category     string
	broken       bool // an option it rejects: it finds nothing
	conditions   []string
	has_own      bool // conditions come from the options
	category_for ExportsCategory = unsafe { nil }
mut:
	files &Files
	// The category of each range the packages have; one that is not a range has none.
	categories map[string]string
	// old: it is `resolve` 1.x, for the resolvers of other_resolvers.v; jsnext is its packageFilter.
	old    bool
	jsnext bool
}

// LegacyPackage is a package.json as packageFilter of eslint-import-resolver-node leaves it.
struct LegacyPackage {
	found &Package
	main  json2.Any
}

fn new_legacy_node(values map[string]json2.Any, category_for ExportsCategory, mut files Files) &LegacyNode {
	mut engines := true
	mut category := ''
	mut broken := false
	if value := values['engines'] {
		if value is string {
			engines = false
			category = category_for(value) or {
				broken = true
				''
			}
			broken = broken || value == ''
		} else if value is bool {
			engines = value
		} else {
			broken = true
		}
	}
	if value := values['exportsCategory'] {
		// With `engines`, which is on by default, it is an error.
		broken = broken || engines || category != ''
		category = text_of(value)
	}
	home := os.getenv(if os.user_os() == 'windows' { 'USERPROFILE' } else { 'HOME' })
	mut extensions := list_or(values, 'extensions', ['.mjs', '.js', '.json', '.node'])
	if value := values['extensions'] {
		if value is string {
			// It goes over the characters of a string.
			extensions = value.runes().map(it.str())
		}
	}
	return &LegacyNode{
		extensions:   extensions
		modules:      list_or(values, 'moduleDirectory', ['node_modules'])
		paths:        list_or(values, 'paths', if home == '' {
			[]string{}
		} else {
			[join(home, '.node_modules'), join(home, '.node_libraries')]
		})
		core_modules: text_or_bool(values['includeCoreModules'] or { json2.Any(true) })
		preserve:     is_truthy(values['preserveSymlinks'] or { json2.Any(true) })
		engines:      engines
		category:     category
		broken:       broken
		conditions:   texts_of(values['conditions'] or { json2.Any('') })
		has_own:      'conditions' in values
		category_for: category_for
		files:        files
	}
}

fn list_or(values map[string]json2.Any, key string, fallback []string) []string {
	value := values[key] or { return fallback }
	list := texts_of(value)
	return if list.len == 0 && value !is []json2.Any { fallback } else { list }
}

// is_truthy tells whether JavaScript takes a value as true.
pub fn is_truthy(value json2.Any) bool {
	return match value {
		bool { value }
		string { value != '' }
		json2.Null { false }
		i64 { value != 0 }
		int { value != 0 }
		f64 { value != 0 }
		else { true }
	}
}

// resolve finds the module `request` of the file `file`; it never fails.
fn (mut r LegacyNode) resolve(request string, file string) Resolved {
	if is_builtin(request) {
		return Resolved{
			found: true
		}
	}
	if r.broken {
		return Resolved{}
	}
	path := r.find(request, dirname(file), true) or { return Resolved{} }
	return Resolved{
		found: path != ''
		path:  path
	}
}

// is_relative_request ports relativePathRegex.
fn is_relative_request(x string) bool {
	if x in ['.', '..'] || x.starts_with('./') || x.starts_with('../') || x.starts_with('/')
		|| x.starts_with('\\') {
		return true
	}
	return x.len > 2 && x[0].is_letter() && x[1] == `:` && x[2] in [`/`, `\\`]
}

// find is resolve/sync itself; `filter`: with the packageFilter.
fn (mut r LegacyNode) find(x string, dir string, filter bool) !string {
	mut category := r.category
	if r.engines {
		category = r.consumer_category(dir)!
	}
	start := r.real(dir)
	if !r.old && !r.files.is_dir(start) {
		return error('not a directory')
	}
	mut found := ''
	if is_relative_request(x) {
		mut path := resolve(start, x)
		if x in ['.', '..'] || x.ends_with('/') {
			path += '/'
		}
		found = r.load_file(path)
		if found == '' {
			found = r.load_directory(path, filter)!
		}
	} else if category != '' && category != 'pre-exports' {
		info := category_info(category)
		found = r.self_reference(x, start, info, filter)!
		if found == '' {
			found = r.load_with_exports(x, start, info, filter)!
		}
	} else {
		for path in r.candidates(x, start) {
			if r.files.is_dir(dirname(path)) {
				found = r.load_file(path)
				if found == '' {
					found = r.load_directory(path, filter)!
				}
				if found != '' {
					break
				}
			}
		}
	}
	return if found == '' { '' } else { r.real(found) }
}

fn (mut r LegacyNode) real(path string) string {
	return if r.preserve { path } else { r.files.real_path(path) }
}

// consumer_category is the category of the `engines.node` of the closest package.json.
fn (mut r LegacyNode) consumer_category(dir string) !string {
	mut at := dir
	for {
		if found := r.files.package_at(child(at, 'package.json')) {
			if found.valid && !found.bom {
				if engines := found.data['engines'] {
					if engines is map[string]json2.Any {
						if node := engines['node'] {
							if node is string {
								return r.category_of(node)!
							}
							if is_truthy(node) {
								return error('not a range')
							}
						}
					}
				}
				return ''
			}
		}
		at = parent(at) or { return '' }
	}
	return ''
}

fn (mut r LegacyNode) category_of(range string) !string {
	if range == '' {
		return ''
	}
	if known := r.categories[range] {
		return known
	}
	category := r.category_for(range)!
	r.categories[range] = category
	return category
}

// candidates are the places of a package from a directory up, then the ones of `paths`.
fn (r &LegacyNode) candidates(name string, start string) []string {
	mut out := []string{}
	mut at := start
	for {
		for dir in r.modules {
			out << join(resolve(at, dir), name)
		}
		at = parent(at) or { break }
	}
	for path in r.paths {
		out << join(path, name)
	}
	return out
}

fn (mut r LegacyNode) load_file(path string) string {
	if r.files.is_file(path) {
		return path
	}
	for extension in r.extensions {
		if r.files.is_file(path + extension) {
			return path + extension
		}
	}
	return ''
}

// filtered ports the packageFilter: `module` or `jsnext:main` in the place of `main`, if they exist.
fn (mut r LegacyNode) filtered(found &Package, filter bool) !LegacyPackage {
	mut main := found.data['main'] or { json2.Any(json2.null) }
	if r.old {
		next := found.data['jsnext:main'] or { json2.Any(json2.null) }
		if r.jsnext && is_truthy(next) {
			main = next
		}
	} else if filter {
		for name in ['module', 'jsnext:main'] {
			value := found.data[name] or { continue }
			if !is_truthy(value) {
				continue
			}
			text := if value is string { value } else { value.str() }
			path := r.find('./' + text.trim_string_left('./'), found.dir, false) or { '' }
			if path != '' {
				main = value
				break
			}
		}
	}
	return LegacyPackage{
		found: found
		main:  main
	}
}

fn (mut r LegacyNode) load_directory(path string, filter bool) !string {
	dir := if path.trim_right('/') == '' { path } else { path.trim_right('/') }
	if found := r.files.package_at(join(if r.files.is_dir(path) { r.real(dir) } else { dir },
		'package.json'))
	{
		if found.valid && !found.bom {
			info := r.filtered(found, filter)!
			if is_truthy(info.main) {
				mut main := text_of(info.main)
				if main == '' {
					return error('`main` must be a string')
				}
				if main in ['.', './'] {
					main = 'index'
				}
				target := resolve(dir, main)
				file := r.load_file(target)
				if file != '' {
					return file
				}
				inner := r.load_directory(target, filter) or { '' }
				if inner != '' {
					return inner
				}
				index := r.load_file(resolve(dir, 'index'))
				if index != '' {
					return index
				}
				if r.old {
					return ''
				}
				return error('no main')
			}
		}
	}
	return r.load_file(join(path, 'index'))
}

// load_subpath is the file of a package without `exports`.
fn (mut r LegacyNode) load_subpath(dir string, subpath string, filter bool) !string {
	if subpath == '.' {
		return r.load_directory(dir, filter)!
	}
	path := join(dir, subpath[1..])
	file := r.load_file(path)
	return if file != '' { file } else { r.load_directory(path, filter)! }
}

fn (mut r LegacyNode) self_reference(x string, start string, info CategoryInfo, filter bool) !string {
	name, subpath := split_specifier(x)
	mut at := start
	for {
		if basename(at) == 'node_modules' {
			return ''
		}
		if found := r.files.package_at(child(at, 'package.json')) {
			if found.valid && !found.bom {
				if found.data['name'] or { json2.Any('') } != json2.Any(name) {
					return ''
				}
				if exports := found.data['exports'] {
					return r.exported(exports, subpath, at, info)!
				}
				return r.load_subpath(at, subpath, filter)!
			}
		}
		at = parent(at) or { return '' }
	}
	return ''
}

// exported is the file an `exports` gives, '' when it does not exist.
fn (mut r LegacyNode) exported(exports json2.Any, subpath string, dir string, info CategoryInfo) !string {
	target := legacy_exports(exports, subpath, if r.has_own {
		r.conditions
	} else {
		info.conditions
	},
		info)!
	if target == '' {
		return ''
	}
	path := resolve(dir, target)
	return if r.files.is_file(path) { path } else { '' }
}

fn (mut r LegacyNode) load_with_exports(x string, start string, info CategoryInfo, filter bool) !string {
	name, subpath := split_specifier(x)
	for dir in r.candidates(name, start) {
		if !r.files.is_dir(dir) {
			continue
		}
		if found := r.files.package_at(join(dir, 'package.json')) {
			if !found.valid || found.bom {
				continue
			}
			if exports := found.data['exports'] {
				return r.exported(exports, subpath, dir, info)!
			}
			path := r.load_subpath(dir, subpath, filter)!
			if path != '' {
				return path
			}
			continue
		}
		path := join(dir, if subpath == '.' { '' } else { subpath[1..] }).trim_right('/')
		file := r.load_file(path)
		if file != '' {
			return file
		}
		inner := r.load_directory(path, filter)!
		if inner != '' {
			return inner
		}
	}
	return ''
}

// split_specifier ports parsePackageSpecifier: the name of the package and `.` or `./subpath`.
fn split_specifier(x string) (string, string) {
	mut slash := x.index('/') or { return x, '.' }
	if x.starts_with('@') {
		slash = x.index_after('/', slash + 1) or { return x, '.' }
	}
	return x[..slash], '.' + x[slash..]
}

// CategoryInfo is what the versions of node of a category know of `exports`.
struct CategoryInfo {
	conditions []string
	strings    bool // no conditions at all
	patterns   bool
	trailers   bool
	dir_slash  bool
}

fn category_info(name string) CategoryInfo {
	addons := ['node-addons', 'node', 'require', 'default']
	return match name {
		'broken' {
			CategoryInfo{
				strings: true
			}
		}
		'experimental' {
			CategoryInfo{
				conditions: ['default']
			}
		}
		'conditions' {
			CategoryInfo{
				conditions: ['node', 'require', 'default']
			}
		}
		'broken-dir-slash-conditions' {
			CategoryInfo{
				conditions: ['node', 'require', 'default']
				dir_slash:  true
			}
		}
		'patterns' {
			CategoryInfo{
				conditions: ['node', 'require', 'default']
				patterns:   true
				dir_slash:  true
			}
		}
		'pattern-trailers', 'pattern-trailers+json-imports' {
			CategoryInfo{
				conditions: addons
				patterns:   true
				trailers:   true
				dir_slash:  true
			}
		}
		'pattern-trailers-no-dir-slash', 'pattern-trailers-no-dir-slash+json-imports' {
			CategoryInfo{
				conditions: addons
				patterns:   true
				trailers:   true
			}
		}
		else {
			CategoryInfo{
				conditions: ['node-addons', 'node', 'require', 'module-sync', 'default']
				patterns:   true
				trailers:   true
			}
		}
	}
}

// legacy_exports ports exports-resolve.js: the target of a subpath; '' for an `exports` that is not one.
fn legacy_exports(exports json2.Any, subpath string, conditions []string, info CategoryInfo) !string {
	mut targets := map[string]json2.Any{}
	match exports {
		string, []json2.Any {
			targets['.'] = exports
		}
		map[string]json2.Any {
			if exports.len > 0 {
				if exports.keys().any(it.starts_with('.')) {
					targets = exports.clone()
				} else {
					targets['.'] = exports
				}
			}
		}
		else {
			return ''
		}
	}
	if value := targets[subpath] {
		return checked_target(legacy_target(value, conditions, info.strings, none) or { '' })!
	}
	if info.patterns {
		mut best := ''
		mut longest := -1
		mut matched := ''
		for key in targets.keys() {
			if key.count('*') != 1 {
				continue
			}
			prefix := key.all_before('*')
			suffix := key.all_after('*')
			if (suffix == '' || info.trailers) && subpath.len >= prefix.len + suffix.len
				&& subpath.starts_with(prefix) && subpath.ends_with(suffix) && prefix.len > longest {
				longest = prefix.len
				best = key
				matched = subpath[prefix.len..subpath.len - suffix.len]
			}
		}
		if best != '' {
			if value := targets[best] {
				if target := legacy_target(value, conditions, info.strings, matched) {
					return checked_target(target)!
				}
			}
		}
	}
	if info.dir_slash {
		mut best := ''
		for key in targets.keys() {
			if key.ends_with('/') && subpath.starts_with(key) && key.len > best.len {
				best = key
			}
		}
		if best != '' {
			if value := targets[best] {
				if target := legacy_target(value, conditions, info.strings, none) {
					return checked_target(target + subpath[best.len..])!
				}
			}
		}
	}
	return error('not exported')
}

// legacy_target ports resolveTarget; `matched` goes in the place of each `*`.
fn legacy_target(target json2.Any, conditions []string, strings bool, matched ?string) ?string {
	match target {
		string {
			return if text := matched { target.replace('*', text) } else { target }
		}
		[]json2.Any {
			for item in target {
				if found := legacy_target(item, conditions, strings, matched) {
					return found
				}
			}
		}
		map[string]json2.Any {
			if !strings {
				for key, value in target {
					if key in conditions {
						if found := legacy_target(value, conditions, strings, matched) {
							return found
						}
					}
				}
			}
		}
		else {}
	}
	return none
}

// checked_target ports validateTarget.
fn checked_target(target string) !string {
	if !target.starts_with('./') || target.contains('/node_modules/') || '..' in target.split('/') {
		return error('invalid target')
	}
	return target
}
