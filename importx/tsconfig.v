module importx

import os
import tsgo
import json2

// The tsconfig unrs-resolver reads for `paths`: its `extends` followed, and its `references`.

// Tsconfig is a tsconfig.json with what it extends.
struct Tsconfig {
	path string
	dir  string
mut:
	base_url   ?string
	paths      ?map[string][]string
	paths_base string
	references []&Tsconfig
	// What only a `newer` resolver reads.
	reference_paths []string
	root_dirs       []string
	conditions      []string
	suffixes        []string
}

// TsconfigLoad is a tsconfig that was read, or why it was not.
struct TsconfigLoad {
	tsconfig &Tsconfig = unsafe { nil }
	failed   ?IError
}

const config_dir = '\${configDir}'
const no_list = json2.Any([]json2.Any{})

// tsconfig_paths is the file the tsconfig's `paths` and `baseUrl` give a request.
fn (mut r Enhanced) tsconfig_paths(dir string, request string, mut ctx EnhancedContext) !string {
	options := r.options.tsconfig or { return '' }
	tsconfig := r.load_tsconfig(options.config_file, options.references && !r.options.newer, '')!
	r.conditions = tsconfig.conditions
	r.suffixes = tsconfig.suffixes
	if 'node_modules' in split_names(dir) {
		return ''
	}
	if r.options.newer {
		return r.newer_paths(tsconfig, options.references, dir, request, mut ctx)!
	}
	for path in tsconfig.candidates(dir, request) {
		if found := given(r.load_path(path, '.', mut ctx)!) {
			return found
		}
	}
	return ''
}

// load_tsconfig reads a tsconfig: `references` tells whether its project references are too, and `root`
// is the directory of the tsconfig that extends it, for `${configDir}`.
fn (mut r Enhanced) load_tsconfig(path string, references bool, root string) !&Tsconfig {
	key := '${path}\n${root}\n${references}'
	if known := r.tsconfigs[key] {
		if err := known.failed {
			return err
		}
		return known.tsconfig
	}
	// The one that extends or references itself.
	r.tsconfigs[key] = TsconfigLoad{
		failed: fail(.invalid, path)
	}
	found := r.read_tsconfig(path, references, root) or {
		r.tsconfigs[key] = TsconfigLoad{
			failed: err
		}
		return err
	}
	r.tsconfigs[key] = TsconfigLoad{
		tsconfig: found
	}
	return found
}

fn (mut r Enhanced) read_tsconfig(path string, references bool, root string) !&Tsconfig {
	file := if r.files.is_file(path) {
		path
	} else if r.files.is_dir(path) {
		child(path, 'tsconfig.json')
	} else {
		path + '.json'
	}
	text := os.read_file(file) or { return fail(.tsconfig_not_found, 'Tsconfig not found ${path}') }
	data := read_jsonc(text) or { return fail(.invalid, file) }
	dir := dirname(file)
	base := if root == '' { dir } else { root }
	mut out := &Tsconfig{
		path: file
		dir:  dir
	}
	if options := data['compilerOptions'] {
		if options is map[string]json2.Any {
			if value := options['baseUrl'] {
				if value is string {
					out.base_url = if value.starts_with(config_dir) {
						resolve(base, '.' + value[config_dir.len..])
					} else {
						resolve(dir, value)
					}
				}
			}
			if value := options['paths'] {
				if value is map[string]json2.Any {
					mut paths := map[string][]string{}
					for name, targets in value {
						paths[name] = texts_of(targets).map(if it.starts_with(config_dir) {
							resolve(base, '.' + it[config_dir.len..])
						} else {
							it
						})
					}
					out.paths = paths.move()
					out.paths_base = out.base_url or { dir }
				}
			}
			if r.options.newer {
				out.root_dirs = texts_of(options['rootDirs'] or { no_list }).map(if it.starts_with(config_dir) {
					resolve(base, '.' + it[config_dir.len..])
				} else {
					resolve(dir, it)
				})
				out.conditions = texts_of(options['customConditions'] or { no_list })
				out.suffixes = texts_of(options['moduleSuffixes'] or { no_list })
			}
		}
	}
	if extends := data['extends'] {
		// The last one wins.
		for name in texts_of(extends).reverse() {
			extended := r.extended(dir, name, file, base) or {
				if r.options.newer {
					// It goes on without one it cannot read.
					continue
				}
				return err
			}
			if out.base_url == none && extended.base_url != none {
				out.base_url = extended.base_url
				if out.paths != none {
					out.paths_base = out.base_url or { dir }
				}
			}
			if out.paths == none {
				if paths := extended.paths {
					out.paths = paths.clone()
					out.paths_base = extended.paths_base
				}
			}
			if out.root_dirs.len == 0 {
				out.root_dirs = extended.root_dirs
			}
			if out.conditions.len == 0 {
				out.conditions = extended.conditions
			}
			if out.suffixes.len == 0 {
				out.suffixes = extended.suffixes
			}
		}
	}
	if r.options.newer {
		if base_url := out.base_url {
			out.paths_base = base_url
		}
		for reference in (data['references'] or { no_list }).as_array() {
			if reference is map[string]json2.Any {
				out.reference_paths << resolve(dir, text_of(reference['path'] or { continue }))
			}
		}
	}
	if references {
		if list := data['references'] {
			for reference in list.as_array() {
				if reference is map[string]json2.Any {
					target := text_of(reference['path'] or { continue })
					referenced := r.load_tsconfig(resolve(dir, target), false, '')!
					if referenced.path == file {
						return fail(.invalid, file)
					}
					out.references << referenced
				}
			}
		}
	}
	return out
}

// extended is the tsconfig `name` that the one of `file`, in `dir`, extends.
fn (mut r Enhanced) extended(dir string, name string, file string, root string) !&Tsconfig {
	path := r.extended_tsconfig(dir, name)!
	if path == file {
		return fail(.invalid, file)
	}
	return r.load_tsconfig(path, false, root)!
}

// extended_tsconfig is the path of a tsconfig another one extends.
fn (mut r Enhanced) extended_tsconfig(dir string, name string) !string {
	if name == '' {
		return fail(.invalid, name)
	}
	if is_rooted(name) {
		return name
	}
	if name[0] == `.` {
		return resolve(dir, name)
	}
	mut resolver := new_enhanced(EnhancedOptions{
		extensions:      ['.json']
		main_files:      ['tsconfig']
		condition_names: ['node', 'import']
		main_fields:     r.options.main_fields
		symlinks:        r.options.symlinks
	}, mut r.files)
	mut ctx := EnhancedContext{}
	return resolver.self_or_modules(dir, name, mut ctx) or {
		if failure(err) == .not_found {
			return fail(.tsconfig_not_found, 'Tsconfig not found ${name}')
		}
		return err
	}
}

// candidates are the paths a request of a file in `dir` may be at.
fn (t &Tsconfig) candidates(dir string, request string) []string {
	for reference in t.references {
		if is_inside(dir, reference.base_url or { reference.dir }) {
			found := reference.paths_of(request, true)
			if found.len > 0 {
				return found
			}
			break
		}
	}
	return t.paths_of(request, false)
}

// paths_of are the paths `paths` gives a request and the one of `baseUrl`, which a `referenced` tsconfig
// only gives to a request without a pattern.
fn (t &Tsconfig) paths_of(request string, referenced bool) []string {
	if request.starts_with('.') {
		return []
	}
	mut out := t.mapped(request)
	if base := t.base_url {
		if out.len == 0 || !referenced {
			out << resolve(base, request)
		}
	}
	return out
}

// mapped are the paths `paths` gives a request.
fn (t &Tsconfig) mapped(request string) []string {
	mut out := []string{}
	if paths := t.paths {
		if targets := paths[request] {
			out << targets.map(t.target_path(it))
		} else {
			mut best := ''
			mut longest := -1
			for key, _ in paths {
				star := key.index('*') or { continue }
				if star > longest && request.starts_with(key[..star])
					&& request.ends_with(key[star + 1..]) && request.len >= key.len - 1 {
					longest = star
					best = key
				}
			}
			if longest >= 0 {
				matched := request[longest..request.len - (best.len - longest - 1)]
				for target in paths[best] or { []string{} } {
					out << t.target_path(target.replace('*', matched))
				}
			}
		}
	}
	return out
}

// newer_paths ports resolve_tsconfig_compiler_options of oxc-resolver 11.25.1: the `paths` of the
// projects a tsconfig references, however deep, come before its own, only for the files each one has them
// for; then its `baseUrl`; and `rootDirs` for a relative request.
fn (mut r Enhanced) newer_paths(tsconfig &Tsconfig, references bool, dir string, request string, mut ctx EnhancedContext) !string {
	if first_name(request) in ['.', '..'] {
		return r.in_root_dirs(tsconfig.root_dirs, dir, request, mut ctx)!
	}
	mut paths := []string{}
	mut seen := [tsconfig.path]
	mut waiting := if references { tsconfig.reference_paths.clone() } else { []string{} }
	for i := 0; i < waiting.len && paths.len == 0; i++ {
		referenced := r.load_tsconfig(waiting[i], false, '') or { continue }
		if referenced.path in seen {
			continue
		}
		seen << referenced.path
		waiting << referenced.reference_paths
		if is_inside(dir, referenced.paths_base) {
			paths = referenced.mapped(request)
		}
	}
	if paths.len == 0 {
		paths = tsconfig.mapped(request)
	}
	if base := tsconfig.base_url {
		paths << resolve(base, request)
	}
	for path in paths {
		if found := given(r.load_path(path, '.', mut ctx)!) {
			return found
		}
	}
	return ''
}

// in_root_dirs ports load_tsconfig_root_dirs: a relative request in each of the `rootDirs`.
fn (mut r Enhanced) in_root_dirs(roots []string, dir string, request string, mut ctx EnhancedContext) !string {
	if roots.len == 0 {
		return ''
	}
	mut path := resolve(dir, request)
	mut own := longest_root(roots, path)
	if own == '' {
		path = resolve(r.files.real_path(dir), request)
		own = longest_root(roots, path)
		if own == '' {
			return ''
		}
	}
	if found := given(r.load_path(path, '.', mut ctx)!) {
		return found
	}
	rest := relative(own, path)
	for root in roots {
		if root != own {
			if found := given(r.load_path(resolve(root, rest), '.', mut ctx)!) {
				return found
			}
		}
	}
	return ''
}

// longest_root is the longest of some directories a path is in, '' for none.
fn longest_root(roots []string, path string) string {
	mut longest := ''
	for root in roots {
		if root.len >= longest.len && is_inside(path, root) {
			longest = root
		}
	}
	return longest
}

// target_path is the path of a target of `paths`, with the `/` it ends with.
fn (t &Tsconfig) target_path(target string) string {
	path := resolve(t.paths_base, target)
	return if target.ends_with('/') { path + os.path_separator } else { path }
}

// read_jsonc reads an object of JSON with comments and trailing commas.
fn read_jsonc(text string) !map[string]json2.Any {
	source := tsgo.strip_jsonc(text.trim_string_left('\xef\xbb\xbf'))
	if source.trim_space() == '' {
		return map[string]json2.Any{}
	}
	value := json2.decode[json2.Any](source)!
	if value is map[string]json2.Any {
		return value.clone()
	}
	return error('not an object')
}

// InteropOptions are the options of a tsconfig that decide `esModuleInterop`, with the ones it extends.
struct InteropOptions {
mut:
	given   bool
	interop bool
	module  string
}

// es_module_interop ports what the plugin asks of getTsconfigWithContext (eslint-import-context, over
// get-tsconfig 4.14.8): `esModuleInterop` of the first tsconfig.json found from one of the paths up.
fn (mut m Modules) es_module_interop(paths []string) bool {
	for path in paths {
		if known := m.interop[path] {
			return known
		}
		mut at := path
		for {
			file := child(at, 'tsconfig.json')
			if m.files.exists(file) {
				options := m.interop_options(file, []) or { InteropOptions{} }
				found := if options.given {
					options.interop
				} else {
					options.module.to_lower() in ['node16', 'node18', 'node20', 'nodenext', 'preserve']
				}
				m.interop[path] = found
				return found
			}
			at = parent(at) or { break }
		}
	}
	return false
}

fn (mut m Modules) interop_options(file string, seen []string) !InteropOptions {
	if file in seen {
		return error('circular')
	}
	data := read_jsonc(os.read_file(file)!)!
	mut out := InteropOptions{}
	own := object_of(data['compilerOptions'] or { json2.Any('') })
	if value := own['esModuleInterop'] {
		out.given = value !is json2.Null
		out.interop = is_truthy(value)
	}
	out.module = text_of(own['module'] or { json2.Any('') })
	if extends := data['extends'] {
		for name in texts_of(extends).reverse() {
			mut inside := seen.clone()
			inside << file
			mut path := m.extended_path(dirname(file), name)!
			if !m.files.is_file(path) && !path.ends_with('.json') {
				path += '.json'
			}
			extended := m.interop_options(path, inside)!
			if !out.given && extended.given {
				out.given = true
				out.interop = extended.interop
			}
			if out.module == '' {
				out.module = extended.module
			}
		}
	}
	return out
}

fn (mut m Modules) extended_path(dir string, name string) !string {
	mut resolver := new_enhanced(EnhancedOptions{}, mut m.files)
	return resolver.extended_tsconfig(dir, if name == '..' { '../tsconfig.json' } else { name })!
}
