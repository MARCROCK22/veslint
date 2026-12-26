module importx

import globs
import json2
import os

// A port of eslint-import-resolver-typescript 4.4.6 over the port of unrs-resolver.

const ts_conditions = ['types', 'import', 'esm2020', 'es2020', 'es2015', 'require', 'node',
	'node-addons', 'browser', 'default']
const ts_extensions = ['.ts', '.tsx', '.d.ts', '.js', '.jsx', '.json', '.node']
const ts_extension_alias = {
	'.js':  ['.ts', '.tsx', '.d.ts', '.js']
	'.ts':  ['.ts', '.d.ts', '.js']
	'.jsx': ['.tsx', '.d.ts', '.jsx']
	'.tsx': ['.tsx', '.d.ts', '.jsx', '.js']
	'.cjs': ['.cts', '.d.cts', '.cjs']
	'.cts': ['.cts', '.d.cts', '.cjs']
	'.mjs': ['.mts', '.d.mts', '.mjs']
	'.mts': ['.mts', '.d.mts', '.mjs']
}
const ts_main_fields = ['types', 'typings', 'fesm2020', 'fesm2015', 'esm2020', 'es2020', 'module',
	'jsnext:main', 'main']
const ts_configs = ['tsconfig.json', 'jsconfig.json']

// Project is one of several tsconfigs the option `project` names.
struct Project {
	path     string
	matcher  &FilesMatcher
	resolver &Enhanced
}

// Resolved is what a resolver answers: whether it found the module, and its path, '' for a module of
// node.
pub struct Resolved {
pub:
	found bool
	path  string
	// undefined: it found the module and does not say where. The plugin asks no other resolver, and takes
	// the module as one that was not found.
	undefined bool
}

// TypeScriptResolver is the resolver of some options.
@[heap]
struct TypeScriptResolver {
	always_try_types bool
	bun              bool
mut:
	// resolver is the one of the single tsconfig, projects the ones of several.
	resolver &Enhanced = unsafe { nil }
	projects []Project
}

// new_typescript_resolver ports normalizeOptions and what resolve does once.
fn new_typescript_resolver(values map[string]json2.Any, cwd string, mut files Files) !&TypeScriptResolver {
	mut given := values.clone()
	mut config_file := ''
	mut references := true
	if tsconfig := values['tsconfig'] {
		if tsconfig is map[string]json2.Any {
			if file := tsconfig['configFile'] {
				path := resolve(cwd, text_of(file))
				if text_of(file) != '' && files.is_file(path) {
					config_file = path
				}
			}
			if kind := tsconfig['references'] {
				references = kind !is json2.Null
			}
		}
	}
	mut projects := []string{}
	if config_file == '' {
		if project := values['project'] {
			projects = project_files(texts_of(project).filter(it != ''), cwd, mut files)!
		}
		if projects.len == 1 {
			config_file = projects[0]
		}
		if projects.len <= 1 {
			projects = []
			if config_file == '' {
				for name in ts_configs {
					if files.is_file(resolve(cwd, name)) {
						config_file = resolve(cwd, name)
						break
					}
				}
			}
		}
	}
	for name in ['project', 'tsconfig'] {
		given.delete(name)
	}
	mut options := enhanced_options(given)
	if 'conditionNames' !in given {
		options.condition_names = ts_conditions
	}
	if 'extensions' !in given {
		options.extensions = ts_extensions
	}
	if 'extensionAlias' !in given {
		options.extension_alias = ts_extension_alias.clone()
	}
	if 'mainFields' !in given {
		options.main_fields = ts_main_fields
	}
	mut out := &TypeScriptResolver{
		always_try_types: text_or_bool(values['alwaysTryTypes'] or { json2.Any(true) })
		bun:              is_true(values['bun'] or { json2.Any(false) })
	}
	if projects.len == 0 {
		if config_file != '' {
			options.tsconfig = TsconfigOptions{
				config_file: config_file
				references:  references
			}
		}
		out.resolver = new_enhanced(options, mut files)
		return out
	}
	for path in projects {
		options.tsconfig = TsconfigOptions{
			config_file: path
			references:  references
		}
		out.projects << Project{
			path:     path
			matcher:  new_files_matcher(path, mut files)!
			resolver: new_enhanced(options, mut files)
		}
	}
	return out
}

// text_or_bool tells whether a value is anything but `false`.
fn text_or_bool(value json2.Any) bool {
	return if value is bool { value } else { true }
}

// project_files are the tsconfigs the option `project` names: paths and globs of files and directories.
fn project_files(names []string, cwd string, mut files Files) ![]string {
	mut paths := names.map(it.replace('\\', '/'))
	if paths.any(is_dynamic_pattern(it)) {
		mut found := []string{}
		for path in walk_projects(paths, cwd, mut files)! {
			if path !in found {
				found << path
			}
		}
		paths = found.clone()
	}
	mut out := []string{}
	for path in paths {
		base := resolve(cwd, path)
		for name in ['', ...ts_configs] {
			file := if name == '' { base } else { child(base, name) }
			if files.is_file(file) {
				out << file
				break
			}
		}
	}
	return out
}

// is_dynamic_pattern ports isDynamicPattern of tinyglobby.
fn is_dynamic_pattern(text string) bool {
	return text.starts_with('!') || globs.is_glob(text) || text.contains_any('*?')
		|| (text.contains('{') && text.contains('}'))
}

// walk_projects are the files and the directories some patterns match, none in a node_modules, in the
// order of their names.
fn walk_projects(patterns []string, cwd string, mut files Files) ![]string {
	mut matchers := []globs.Minimatch{}
	mut negated := []globs.Minimatch{}
	mut roots := []string{}
	options := globs.MinimatchOptions{
		dot: true
	}
	for pattern in patterns {
		text := pattern.trim_left('!')
		absolute := resolve(cwd, text.all_before_last('/') + '/').replace('\\', '/').trim_right('/') + '/' +
			text.all_after_last('/')
		full := if text.contains('/') { absolute } else { resolve(cwd, text).replace('\\', '/') }
		matcher := globs.new_minimatch(full.trim_right('/'), options)!
		if pattern.starts_with('!') {
			negated << matcher
			continue
		}
		matchers << matcher
		// The directory before the first name with a glob.
		mut root := []string{}
		for name in full.split('/') {
			if is_dynamic_pattern(name) {
				break
			}
			root << name
		}
		roots << if root.len == 1 && root[0] == '' { '/' } else { root.join('/') }
	}
	mut out := []string{}
	mut seen := map[string]bool{}
	for root in roots {
		if root != '' {
			walk_directory(root, matchers, negated, mut seen, mut out)
		}
	}
	return out
}

fn walk_directory(dir string, matchers []globs.Minimatch, negated []globs.Minimatch, mut seen map[string]bool, mut out []string) {
	if dir in seen {
		return
	}
	seen[dir] = true
	mut names := os.ls(dir) or {
		if project_matches(dir, matchers, negated) {
			out << dir
		}
		return
	}
	names.sort()
	if project_matches(dir, matchers, negated) {
		out << dir
	}
	for name in names {
		if name == 'node_modules' {
			continue
		}
		path := dir.trim_right('/') + '/' + name
		if os.is_dir(path) && !os.is_link(path) {
			walk_directory(path, matchers, negated, mut seen, mut out)
		} else if project_matches(path, matchers, negated) {
			out << path
		}
	}
}

fn project_matches(path string, matchers []globs.Minimatch, negated []globs.Minimatch) bool {
	for matcher in negated {
		if matcher.matches(path) {
			return false
		}
	}
	for matcher in matchers {
		if matcher.matches(path) {
			return true
		}
	}
	return false
}

// resolve finds the module `request` of the file `file`.
fn (mut r TypeScriptResolver) resolve(request string, file string) !Resolved {
	builtin := if r.bun { is_bun_builtin(request) } else { is_builtin(request) }
	if builtin {
		return Resolved{
			found: true
		}
	}
	source := request.all_before_last('?')
	if r.projects.len == 0 {
		return r.resolve_with(mut r.resolver, source, file)!
	}
	order := r.by_affinity(file)
	for i in order {
		if r.projects[i].matcher.matches(file) {
			// Once it has found a module, only the resolver of the first tsconfig with the file counts.
			mut resolver := r.projects[i].resolver
			return r.resolve_with(mut resolver, source, file)!
		}
	}
	// It asks itself again for each one, with the query gone.
	if is_builtin(source) {
		return Resolved{
			found: true
		}
	}
	for i in order {
		mut resolver := r.projects[i].resolver
		found := r.resolve_with(mut resolver, source, file)!
		if found.found {
			return found
		}
	}
	return Resolved{}
}

// by_affinity ports sortProjectsByAffinity: the projects from the closest to the file on.
fn (r &TypeScriptResolver) by_affinity(file string) []int {
	target := dirname(file).split(os.path_separator)
	mut distances := []int{}
	for project in r.projects {
		names := dirname(project.path).split(os.path_separator)
		mut common := 0
		for common < names.len && common < target.len && names[common] == target[common] {
			common++
		}
		distances << names.len + target.len - 2 * common
	}
	mut out := []int{len: r.projects.len, init: index}
	out.sort_with_compare(fn [distances] (a &int, b &int) int {
		return if distances[*a] != distances[*b] { distances[*a] - distances[*b] } else { *a - *b }
	})
	return out
}

fn (r &TypeScriptResolver) resolve_with(mut resolver Enhanced, source string, file string) !Resolved {
	dir := dirname(file)
	found := unrs_resolve(mut resolver, source, dir)!
	wants_types := if found.found { is_js_file(found.path) } else { r.always_try_types }
	if wants_types && !source.starts_with('@types/') && !source.starts_with('@types\\')
		&& !is_absolute(source) && !source.starts_with('.') {
		name := if source.starts_with('@') && source.contains('/') {
			source.replace_once('/', '__')[1..]
		} else {
			source
		}
		typed := unrs_resolve(mut resolver, '@types/' + name, dir)!
		if typed.found {
			return typed
		}
	}
	return found
}

// is_js_file ports JS_EXT_PATTERN.
fn is_js_file(path string) bool {
	return path.ends_with('.js') || path.ends_with('.cjs') || path.ends_with('.mjs')
		|| path.ends_with('.jsx')
}

// unrs_resolve only lets a tsconfig that is missing be an error.
fn unrs_resolve(mut resolver Enhanced, source string, dir string) !Resolved {
	path := resolver.resolve(dir, source) or {
		if failure(err) == .tsconfig_not_found {
			return err
		}
		return Resolved{}
	}
	return Resolved{
		found: true
		path:  path
	}
}

// is_bun_builtin ports isBunBuiltin of is-bun-module 2.0.0 for its last version of bun.
fn is_bun_builtin(name string) bool {
	return name in ['bun', 'bun:ffi', 'bun:jsc', 'bun:sqlite', 'bun:test', 'bun:wrap'] || is_builtin(name)
}
