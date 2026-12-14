module importx

import json2
import sync

// Which exports of a project are used: the lists no-unused-modules makes before the first file
// (doPreparation), shared by the threads of a run.

// The keys of the ways to use a module that are not a name.
const namespace_key = '\0namespace'
const export_all_key = '\0export all'

// UsageOptions are the options of the rule the lists depend on.
pub struct UsageOptions {
pub:
	src            []string
	ignore_exports []string
}

// LintedFile is a file of the run the rule is on for. ESLint makes the lists again when a file has other
// options than the one before: the files with the same lists have the same group.
pub struct LintedFile {
pub:
	path  string
	group int
}

// ModuleUsage has the files of the project and how they use the others.
@[heap]
pub struct ModuleUsage {
mut:
	src     map[string]bool
	ignored map[string]bool
	exports map[string]map[string]bool // the names of each file
	used    map[string]map[string]bool // what the files of the project use of each one
	// What the linted files outside of the project use: ESLint sees it once they are linted.
	late   map[string]map[string][]int
	linted map[string]int
	groups []int
}

@[heap]
struct UsageEntry {
mut:
	mutex  &sync.Mutex = sync.new_mutex()
	listed bool
	made   bool
	error  string
	files  []string
	next   int
	usage  &ModuleUsage = unsafe { nil }
}

// set_linted says the files of the run the rule is on for, in their order.
pub fn (mut s FactsStore) set_linted(files []LintedFile) {
	s.linted = files
}

fn (mut s FactsStore) usage_entry(key string) &UsageEntry {
	s.mutex.lock()
	defer {
		s.mutex.unlock()
	}
	if known := s.usages[key] {
		return known
	}
	made := &UsageEntry{}
	s.usages[key] = made
	return made
}

fn is_node_module(path string) bool {
	return path.contains('/node_modules/') || path.contains('\\node_modules\\')
}

// usage gives the lists of some options, an error when one of their patterns has no files.
pub fn (mut g ModuleGraph) usage(options UsageOptions, cwd string) !&ModuleUsage {
	mut src := options.src.clone()
	mut ignore := options.ignore_exports.clone()
	src.sort()
	ignore.sort()
	mut store := g.store
	mut entry := store.usage_entry('${g.key}\0${json2.encode([src, ignore])}')
	entry.mutex.lock()
	if !entry.listed {
		entry.listed = true
		entry.usage = g.list_project(src, ignore, cwd) or {
			entry.error = err.msg()
			&ModuleUsage{}
		}
		entry.files = entry.usage.src.keys()
	}
	// Each thread that waits for the lists reads files for them.
	for entry.error == '' && entry.next < entry.files.len {
		file := entry.files[entry.next]
		entry.next++
		entry.mutex.unlock()
		g.get(file)
		entry.mutex.lock()
	}
	defer {
		entry.mutex.unlock()
	}
	if entry.error != '' {
		return error(entry.error)
	}
	if !entry.made {
		entry.made = true
		entry.usage.add_project(mut g)
		entry.usage.add_linted(mut g, store.linted)
	}
	return entry.usage
}

// list_project ports resolveFiles.
fn (mut g ModuleGraph) list_project(src []string, ignore []string, cwd string) !&ModuleUsage {
	extensions := g.resolver.extensions()
	mut usage := &ModuleUsage{}
	for file in list_files(src, extensions, cwd)! {
		if !is_node_module(file) {
			usage.src[file] = true
		}
	}
	for file in list_files(ignore, extensions, cwd)! {
		usage.ignored[file] = true
	}
	return usage
}

fn (mut u ModuleUsage) use(path string, key string) {
	u.used[path][key] = true
}

// add_project ports prepareImportsAndExports and determineUsage.
fn (mut u ModuleUsage) add_project(mut g ModuleGraph) {
	for file, _ in u.src {
		mut names := map[string]bool{}
		if found := g.get(file) {
			mut info := unsafe { found }
			for path in info.star_paths() {
				u.use(path, export_all_key)
			}
			for reexport in info.facts.reexports {
				names[reexport.name] = true
				if target := info.reexport_target(reexport) {
					u.use(target.path, reexport.local)
				}
			}
			for name in info.own_names() {
				names[name] = true
				// `export * as ns from` uses the module as `import * as ns from` does.
				if target := info.get_export(name).namespace() {
					u.use(target.path, namespace_key)
				}
			}
			for edge in info.imports() {
				if is_node_module(edge.path) {
					continue
				}
				for declaration in edge.declarations {
					imported := info.imported(declaration) or { continue }
					for name in imported.names {
						u.use(edge.path, name)
					}
					if imported.default {
						u.use(edge.path, 'default')
					}
					if imported.namespace {
						u.use(edge.path, namespace_key)
					}
				}
			}
		}
		u.exports[file] = names.move()
	}
}

// add_linted is what updateImportUsage adds for the linted files that are not in the project. Of the ones
// that are, it adds what the lists have.
fn (mut u ModuleUsage) add_linted(mut g ModuleGraph, files []LintedFile) {
	for i, file in files {
		u.linted[file.path] = i
		u.groups << file.group
	}
	for i, file in files {
		if file.path in u.src && g.get(file.path) != none {
			continue
		}
		mut info := g.linted(file.path) or { continue }
		mut names := map[string]string{}
		for edge in info.imports() {
			for declaration in edge.declarations {
				imported := info.imported(declaration) or { continue }
				if is_node_module(edge.path) {
					continue
				}
				for name in imported.names {
					if name == 'default' {
						u.use_late(edge.path, name, i)
					} else {
						names[name] = edge.path
					}
				}
				if imported.default {
					u.use_late(edge.path, 'default', i)
				}
				if imported.namespace {
					u.use_late(edge.path, namespace_key, i)
				}
			}
		}
		for reexport in info.facts.reexports {
			path := info.path_of(reexport.specifier) or { '' }
			if reexport.local == 'default' {
				u.use_late(path, 'default', i)
			} else {
				names[reexport.local] = path
			}
		}
		for own in info.facts.own_exports {
			if own.namespace {
				u.use_late(info.path_of(own.target) or { '' }, namespace_key, i)
			}
		}
		for star in info.star_list() {
			u.use_late(star.path, export_all_key, i)
		}
		// ESLint keeps one module for each name.
		for name, path in names {
			u.use_late(path, name, i)
		}
	}
}

fn (mut u ModuleUsage) use_late(path string, key string, file int) {
	if path in u.src {
		u.late[path][key] << file
	}
}

// is_ignored tells whether `ignoreExports` names the file.
pub fn (u &ModuleUsage) is_ignored(path string) bool {
	return path in u.ignored
}

// has tells whether the file is in the project.
pub fn (u &ModuleUsage) has(path string) bool {
	return path in u.src
}

// is_used tells whether another module uses an export of the file.
pub fn (u &ModuleUsage) is_used(path string, name string) bool {
	return (name != 'default' && u.uses(path, export_all_key)) || u.uses(path, namespace_key)
		|| u.uses(path, name)
}

fn (u &ModuleUsage) uses(path string, key string) bool {
	if key in u.used[path] && (key[0] == 0 || key in u.exports[path]) {
		return true
	}
	if path !in u.late {
		return false
	}
	users := u.late[path][key] or { return false }
	at := u.linted[path] or { return false }
	return users.any(it < at && u.groups[it] == u.groups[at])
}

// is_package_entry ports fileIsInPkg: the closest package.json names the file.
pub fn (mut r Resolver) is_package_entry(file string) bool {
	found := r.manifest(file) or { return false }
	if (found.data['private'] or { json2.Any(false) }) == json2.Any(true) {
		return false
	}
	for field in ['bin', 'browser', 'main'] {
		value := found.data[field] or { continue }
		names := match value {
			string { [value] }
			[]json2.Any { texts_of(value) }
			map[string]json2.Any { value.values().filter(it is string).map(text_of(it)) }
			else { []string{} }
		}
		if names.any(it != '' && join(found.dir, it) == file) {
			return true
		}
	}
	return false
}
