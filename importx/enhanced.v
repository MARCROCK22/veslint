module importx

import os
import json2

// A port of the part of unrs-resolver 1.13.0 (a fork of oxc-resolver, which follows enhanced-resolve)
// its options reach: the resolver of `createNodeResolver` and of eslint-import-resolver-typescript.
// Yarn's Plug'n'Play is not here. tools/gen_resolver_cases.mjs compares it with the package.

// Alias replaces a request: each value is tried in order, none of them is `null` (the module is ignored).
pub struct Alias {
pub:
	key    string
	values []?string
}

// EnforceExtension tells whether a request must have its extension.
pub enum EnforceExtension {
	automatic
	enabled
	disabled
}

// Restriction is a directory the results must be in, or a regular expression they must match.
pub struct Restriction {
pub:
	path    string
	matches ?fn (string) bool
}

// TsconfigOptions is the tsconfig whose `paths` apply.
pub struct TsconfigOptions {
pub:
	config_file string
	references  bool
}

// EnhancedOptions are the options of ResolverFactory.
pub struct EnhancedOptions {
pub mut:
	tsconfig          ?TsconfigOptions
	alias             []Alias
	alias_fields      [][]string
	condition_names   []string
	enforce_extension EnforceExtension
	exports_fields    [][]string = [['exports']]
	imports_fields    [][]string = [['imports']]
	extension_alias   map[string][]string
	extensions        []string = ['.js', '.json', '.node']
	fallback          []Alias
	fully_specified   bool
	main_fields       []string = ['main']
	main_files        []string = ['index']
	modules           []string = ['node_modules']
	prefer_relative   bool
	prefer_absolute   bool
	restrictions      []Restriction
	roots             []string
	symlinks          bool = true
	node_path         bool = true
	builtin_modules   bool
	directory_exports bool // allowPackageExportsInDirectoryResolve
	newer             bool // as oxc-resolver 11 in what the fork has not taken from it (newer_paths)
}

// Enhanced resolves requests with its options.
@[heap]
pub struct Enhanced {
	options EnhancedOptions
mut:
	files     &Files
	tsconfigs map[string]TsconfigLoad
	// What the tsconfig of a `newer` resolver adds: `customConditions` and `moduleSuffixes`.
	conditions []string
	suffixes   []string
}

// new_enhanced makes a resolver with these options.
pub fn new_enhanced(options EnhancedOptions, mut files Files) &Enhanced {
	mut o := options
	if o.enforce_extension == .automatic {
		o.enforce_extension = if '' in o.extensions {
			EnforceExtension.enabled
		} else {
			EnforceExtension.disabled
		}
	}
	if o.node_path {
		extra := os.getenv('NODE_PATH')
		if extra != '' {
			o.modules = o.modules.clone()
			o.modules << extra.split(os.path_delimiter).filter(it != '')
		}
	}
	return &Enhanced{
		options: o
		files:   files
	}
}

// Failure is why a request has no module.
enum Failure {
	not_found
	alias_not_found
	ignored
	recursion
	builtin
	extension_alias
	tsconfig_not_found
	invalid
}

// fail is the error of a failure. Its message is only read for tsconfig_not_found.
fn fail(why Failure, detail string) IError {
	return error_with_code(detail, int(why))
}

// failure is the failure of an error.
fn failure(err IError) Failure {
	return unsafe { Failure(err.code()) }
}

// EnhancedContext is what changes while a request is resolved.
struct EnhancedContext {
mut:
	fully_specified bool
	query           string
	fragment        string
	alias           string // the alias of the `browser` field being resolved
	depth           int
}

// given is a path a function found: '' stands for none, as an option of a result cannot be unwrapped in
// an `if`.
fn given(path string) ?string {
	return if path == '' { none } else { path }
}

// no_package stands for a package.json that is not there, as '' for a path.
const no_package = &Package{}

// given_package is a package.json that was found.
fn given_package(found &Package) ?&Package {
	return if found.path == '' { none } else { found }
}

// resolve finds the module `request` of a file in the directory `dir`: its path with the query and the
// fragment of the request.
pub fn (mut r Enhanced) resolve(dir string, request string) !string {
	mut ctx := EnhancedContext{
		fully_specified: r.options.fully_specified
	}
	start := if r.options.symlinks { r.files.real_path(dir) } else { dir }
	found := r.require(start, request, mut ctx)!
	path := if r.options.symlinks { r.files.real_path(found) } else { found }
	r.check_package(path)!
	return path + ctx.query + ctx.fragment
}

// check_package reads the package of a module that was found, as unrs-resolver does to give it: one
// that is not JSON is an error.
fn (mut r Enhanced) check_package(path string) ! {
	if r.options.symlinks || 'node_modules' !in split_names(path) {
		r.closest_manifest(path)!
		return
	}
	mut at := path
	for basename(at) != 'node_modules' {
		if r.files.is_dir(at) {
			r.manifest(at)!
		}
		at = parent(at) or { break }
	}
}

// split_request takes the query and the fragment out of a request.
fn split_request(request string) (string, string, string) {
	skip := if request != '' && request[0] in [`/`, `.`, `#`] { 1 } else { 0 }
	mut query := -1
	mut fragment := -1
	mut escaped := []int{}
	mut before := request[0]
	for i in skip .. request.len {
		c := request[i]
		if c == `?` && query < 0 {
			query = i
		}
		if c == `#` {
			if before == 0 {
				escaped << i - 1
			} else {
				fragment = i
				break
			}
		}
		before = c
	}
	mut end := request.len
	fragment_text := if fragment >= 0 { request[fragment..] } else { '' }
	if fragment >= 0 {
		end = fragment
	}
	query_text := if query >= 0 { request[query..end] } else { '' }
	if query >= 0 {
		end = query
	}
	mut path := request[..end]
	if escaped.len > 0 {
		mut bytes := []u8{}
		for i in 0 .. path.len {
			if i !in escaped {
				bytes << path[i]
			}
		}
		path = bytes.bytestr()
	}
	return path, query_text, fragment_text
}

fn (mut r Enhanced) require(dir string, request string, mut ctx EnhancedContext) !string {
	ctx.depth++
	if ctx.depth > 64 {
		return fail(.recursion, request)
	}
	if request == '' {
		return fail(.invalid, request)
	}
	path, query, fragment := split_request(request)
	if path == '' {
		return fail(.invalid, request)
	}
	if query != '' {
		ctx.query = query
	}
	if fragment != '' {
		ctx.fragment = fragment
	}
	// `./a#b` may be a file of that name.
	if ctx.fragment != '' && ctx.query == '' {
		kept := ctx.fragment
		ctx.fragment = ''
		if found := r.require_path(dir, path + kept, mut ctx) {
			return found
		}
		ctx.fragment = kept
	}
	return r.require_path(dir, path, mut ctx)!
}

fn (mut r Enhanced) require_path(dir string, request string, mut ctx EnhancedContext) !string {
	if found := given(r.tsconfig_paths(dir, request, mut ctx)!) {
		return found
	}
	if found := given(r.load_alias(dir, request, r.options.alias, mut ctx)!) {
		return found
	}
	return r.require_kind(dir, request, mut ctx) or {
		if failure(err) == .ignored {
			return err
		}
		first := err
		return given(r.load_alias(dir, request, r.options.fallback, mut ctx)!) or { return first }
	}
}

fn (mut r Enhanced) require_kind(dir string, request string, mut ctx EnhancedContext) !string {
	if is_rooted(request) {
		return r.require_absolute(dir, request, mut ctx)!
	}
	first := first_name(request)
	if first in ['.', '..'] {
		return r.require_relative(dir, request, mut ctx)!
	}
	if request[0] == `#` {
		if found := given(r.package_imports(dir, request, mut ctx)!) {
			return found
		}
		return r.self_or_modules(dir, request, mut ctx)!
	}
	if r.options.builtin_modules && is_builtin(request) {
		return fail(.builtin, request)
	}
	if r.options.prefer_relative {
		if found := r.require_relative(dir, request, mut ctx) {
			return found
		}
	}
	return r.self_or_modules(dir, request, mut ctx)!
}

// is_rooted tells whether a path begins with a root or, on Windows, a drive.
fn is_rooted(path string) bool {
	$if windows {
		return is_separator(path[0]) || (path.len > 1 && path[0].is_letter() && path[1] == `:`)
	}
	return path[0] == `/`
}

// first_name is the first name of a path.
fn first_name(path string) string {
	for i in 0 .. path.len {
		if is_separator(path[i]) {
			return path[..i]
		}
	}
	return path
}

fn (mut r Enhanced) require_absolute(dir string, request string, mut ctx EnhancedContext) !string {
	if !r.options.prefer_relative && r.options.prefer_absolute {
		if found := r.self_or_modules(dir, request, mut ctx) {
			return found
		}
	}
	if found := r.load_roots(dir, request, mut ctx) {
		return found
	}
	return given(r.load_path(request, request, mut ctx)!) or { return fail(.not_found, request) }
}

fn (mut r Enhanced) load_roots(dir string, request string, mut ctx EnhancedContext) ?string {
	if r.options.roots.len == 0 || !request.starts_with('/') {
		return none
	}
	rest := request[1..]
	if rest == '' {
		if dir in r.options.roots {
			return r.require_relative(dir, './', mut ctx) or { return none }
		}
		return none
	}
	for root in r.options.roots {
		if found := r.require_relative(root, rest, mut ctx) {
			return found
		}
	}
	return none
}

fn (mut r Enhanced) require_relative(dir string, request string, mut ctx EnhancedContext) !string {
	path := resolve(dir, request)
	return given(r.load_path(path, if request == '.' { './' } else { request }, mut ctx)!) or {
		return fail(.not_found, request)
	}
}

// load_path is a path as a file, or as a directory.
fn (mut r Enhanced) load_path(path string, request string, mut ctx EnhancedContext) !string {
	if !request.ends_with('/') {
		if found := given(r.load_file(path, mut ctx)!) {
			return found
		}
	}
	if r.files.is_dir(path) {
		if found := given(r.load_directory(path, mut ctx)!) {
			return found
		}
	}
	return ''
}

fn (mut r Enhanced) load_file(path string, mut ctx EnhancedContext) !string {
	if found := given(r.load_extension_alias(path, mut ctx)!) {
		return found
	}
	if r.options.enforce_extension == .disabled {
		if found := given(r.load_alias_or_file(path, mut ctx)!) {
			return found
		}
	}
	return r.load_extensions(path, mut ctx)!
}

fn (mut r Enhanced) load_extensions(path string, mut ctx EnhancedContext) !string {
	if ctx.fully_specified {
		return ''
	}
	for extension in r.options.extensions {
		if found := given(r.load_alias_or_file(path + extension, mut ctx)!) {
			return found
		}
	}
	return ''
}

fn (mut r Enhanced) load_directory(path string, mut ctx EnhancedContext) !string {
	// What a `*` of `paths` that matched nothing leaves has a `/` at its end, and no package.json.
	found := if is_separator(path[path.len - 1]) { no_package } else { r.manifest(path)! }
	if found.path != '' {
		for main in main_fields_of(found, r.options.main_fields) {
			target := resolve(path, if main.starts_with('./') || main.starts_with('../') {
				main
			} else {
				'./' + main
			})
			if file := given(r.load_file(target, mut ctx)!) {
				return file
			}
			if file := given(r.load_index(target, mut ctx)!) {
				return file
			}
		}
		if r.options.directory_exports {
			for exports in fields_of(found, r.options.exports_fields) {
				if exports !is json2.Null {
					return r.package_exports(path, '.', exports, mut ctx)!
				}
			}
		}
	}
	return r.load_index(path, mut ctx)!
}

fn (mut r Enhanced) load_index(path string, mut ctx EnhancedContext) !string {
	for main in r.options.main_files {
		target := resolve(path, main)
		if found := given(r.load_extensions(target, mut ctx)!) {
			return found
		}
	}
	return ''
}

fn (mut r Enhanced) load_alias_or_file(path string, mut ctx EnhancedContext) !string {
	if r.suffixes.len > 0 {
		for candidate in suffixed_names(path, r.suffixes) {
			if found := given(r.load_alias_or_name(candidate, mut ctx)!) {
				return found
			}
		}
		return ''
	}
	return r.load_alias_or_name(path, mut ctx)!
}

// suffixed_names are the files `moduleSuffixes` looks for in the place of one: `./a.ios.ts` for `./a.ts`.
fn suffixed_names(path string, suffixes []string) []string {
	for extension in ['.d.ts', '.d.mts', '.d.cts', '.mjs', '.mts', '.cjs', '.cts', '.ts', '.js',
		'.tsx', '.jsx', '.json'] {
		if path.ends_with(extension) {
			stem := path[..path.len - extension.len]
			return suffixes.map(stem + it + extension)
		}
	}
	return [path]
}

fn (mut r Enhanced) load_alias_or_name(path string, mut ctx EnhancedContext) !string {
	if r.options.alias_fields.len > 0 {
		if found := given_package(r.closest_manifest(path)!) {
			if target := given(r.load_browser_field(path, none, found, mut ctx)!) {
				return target
			}
		}
	}
	if r.options.alias.len > 0 {
		if found := given(r.load_alias(path, path, r.options.alias, mut ctx)!) {
			return found
		}
	}
	return if r.files.is_file(path) && r.is_allowed(path) { path } else { '' }
}

// is_allowed checks the restrictions.
fn (r &Enhanced) is_allowed(path string) bool {
	for restriction in r.options.restrictions {
		if matches := restriction.matches {
			if !matches(path) {
				return false
			}
		} else if !r.options.newer || !is_inside(path, restriction.path) {
			// unrs-resolver 1.13.0 finds nothing with a restriction to a directory.
			return false
		}
	}
	return true
}

// is_inside tells whether a path is a directory or one in it.
fn is_inside(path string, dir string) bool {
	rest := relative(dir, path)
	return rest == '' || (first_name(rest) != '..' && !is_absolute(rest))
}

// manifest is the package.json of a directory. One that is not JSON is an error.
fn (mut r Enhanced) manifest(dir string) !&Package {
	mut file := child(dir, 'package.json')
	if r.options.symlinks && r.files.is_file(file) {
		file = r.files.real_path(file)
	}
	found := r.files.package_at(file) or { return no_package }
	if !found.valid {
		return fail(.invalid, found.path)
	}
	return found
}

// closest_manifest is the package.json of the first directory from a path up that has one.
fn (mut r Enhanced) closest_manifest(path string) !&Package {
	mut at := path
	for !r.files.is_dir(at) {
		at = parent(at) or { break }
	}
	for {
		if found := given_package(r.manifest(at)!) {
			return found
		}
		at = parent(at) or { return no_package }
	}
	return no_package
}

fn (mut r Enhanced) load_extension_alias(path string, mut ctx EnhancedContext) !string {
	if r.options.extension_alias.len == 0 {
		return ''
	}
	extension := extname(path)
	if extension.len < 2 {
		return ''
	}
	extensions := r.options.extension_alias[extension] or {
		r.options.extension_alias[extension[1..]] or { return '' }
	}
	stem := path[..path.len - extension.len]
	ctx.fully_specified = true
	for other in extensions {
		target := stem + if other == '' || other.starts_with('.') { other } else { '.' + other }
		if found := given(r.load_alias_or_file(target, mut ctx)!) {
			ctx.fully_specified = false
			return found
		}
	}
	// `ipaddr.js` may be a directory.
	if !r.files.is_file(path) || !r.is_allowed(path) {
		ctx.fully_specified = false
		return ''
	}
	return fail(.extension_alias, path)
}

// load_alias tries the aliases of a request.
fn (mut r Enhanced) load_alias(dir string, request string, aliases []Alias, mut ctx EnhancedContext) !string {
	for alias in aliases {
		mut key := alias.key
		mut wildcard := false
		mut prefix, mut suffix := '', ''
		if key.ends_with('$') {
			key = key[..key.len - 1]
			if key != request {
				continue
			}
		} else if key.contains('*') {
			// Only the first character of the key counts for a module to ignore.
			if request[0] != key[0] && key[0] != `*` {
				continue
			}
			wildcard = true
			prefix, suffix = key.before('*'), key.all_after_first('*')
		} else if !starts_with_package(request, key) {
			continue
		}
		mut stop := false
		for value in alias.values {
			text := value or { return fail(.ignored, request) }
			if wildcard && (!request.starts_with(prefix)
				|| !request[prefix.len..].ends_with(suffix)) {
				continue
			}
			if request == text || request.starts_with(text + '/') {
				continue
			}
			mut target := text
			if wildcard {
				target = text.replace_once('*', request[prefix.len..request.len - suffix.len])
			} else {
				tail := request[key.len..]
				if tail != '' {
					path := clean(text)
					if r.files.is_file(path) {
						continue
					}
					rest := tail.trim_left(slashes)
					if rest != '' {
						target = join_clean(path, rest)
					}
				}
			}
			stop = true
			ctx.fully_specified = false
			return r.require(dir, target, mut ctx) or {
				if failure(err) in [.not_found, .alias_not_found] {
					continue
				}
				return err
			}
		}
		if stop {
			return fail(.alias_not_found, request)
		}
	}
	return ''
}

// slashes are the separators a request may have.
const slashes = $if windows { '/\\' } $else { '/' }

// clean is a path without its `.` and its `..` that go back over a name; '' for `.`.
fn clean(path string) string {
	out := normalize(path)
	return if out == '.' { '' } else { out.trim_right(slashes) }
}

// join_clean is a relative path from another path, which may be relative too.
fn join_clean(path string, rest string) string {
	return if path == '' { clean(rest) } else { clean(path + os.path_separator + rest) }
}

// starts_with_package tells whether a request is a module of the package `name`.
fn starts_with_package(request string, name string) bool {
	return request.starts_with(name) && (request.len == name.len || is_separator(request[name.len])
		|| request[name.len] == `/`)
}

// load_browser_field follows the alias a package gives, in its alias fields, to one of its files or to a
// request of one of them.
fn (mut r Enhanced) load_browser_field(path string, request ?string, found &Package, mut ctx EnhancedContext) !string {
	target := given(r.browser_field(path, request, found)!) or { return '' }
	if text := request {
		if text == target {
			return ''
		}
	}
	if ctx.alias != '' && ctx.alias == target {
		// `{"./a.js": "./a.js"}`
		if target.starts_with('./') && (path == target[2..]
			|| path.ends_with(os.path_separator + target[2..])) {
			if r.files.is_file(path) {
				return if r.is_allowed(path) { path } else { '' }
			}
			return fail(.not_found, target)
		}
		return fail(.recursion, target)
	}
	ctx.alias = target
	ctx.fully_specified = false
	return r.require(found.dir, target, mut ctx)!
}

fn (mut r Enhanced) browser_field(path string, request ?string, found &Package) !string {
	for field in fields_of(found, r.options.alias_fields) {
		if field !is map[string]json2.Any {
			continue
		}
		object := field as map[string]json2.Any
		mut value := json2.Any(json2.null)
		mut has := false
		if text := request {
			if text in object {
				value = object[text] or { json2.Any(json2.null) }
				has = true
			}
		} else {
			for key, other in object {
				if resolve(found.dir, key) == path {
					value = other
					has = true
					break
				}
			}
		}
		if has {
			if value is string {
				return value
			}
			if value is bool {
				if !value {
					return fail(.ignored, path)
				}
			}
			return ''
		}
	}
	return ''
}

// split_package splits a request in the name of its package and the rest (`/b` of `a/b`).
fn split_package(request string) (string, string) {
	mut end := request.index_u8(`/`)
	if request.starts_with('@') && end >= 0 {
		end = request.index_after('/', end + 1) or { -1 }
	}
	return if end < 0 { request, '' } else { request[..end], request[end..] }
}

fn (mut r Enhanced) self_or_modules(dir string, request string, mut ctx EnhancedContext) !string {
	name, rest := split_package(request)
	if rest == '' {
		ctx.fully_specified = false
	}
	if found := given(r.package_self(dir, request, mut ctx)!) {
		return found
	}
	return given(r.load_modules(dir, request, name, rest, mut ctx)!) or { return fail(.not_found, request) }
}

// package_self is a request of the package the directory is in by its own name.
fn (mut r Enhanced) package_self(dir string, request string, mut ctx EnhancedContext) !string {
	found := given_package(r.closest_manifest(dir)!) or { return '' }
	name := found.name()
	if name != '' && starts_with_package(request, name) {
		for exports in fields_of(found, r.options.exports_fields) {
			if target := given(r.package_exports(found.dir, '.' + request[name.len..], exports, mut ctx)!) {
				return r.load_match(request, target, mut ctx)!
			}
		}
	}
	return r.load_browser_field(dir, request, found, mut ctx)!
}

// module_directory is the directory of modules `name` in a directory.
fn (mut r Enhanced) module_directory(dir string, name string) ?string {
	if name != 'node_modules' && basename(dir) == name {
		return dir
	}
	path := if is_absolute(name) { name } else { child(dir, name) }
	return if r.files.is_dir(path) { path } else { none }
}

fn (mut r Enhanced) load_modules(dir string, request string, name string, rest string, mut ctx EnhancedContext) !string {
	for modules in r.options.modules {
		mut at := ?string(dir)
		for {
			here := at or { break }
			at = parent(here)
			if !r.files.is_dir(here) {
				continue
			}
			root := r.module_directory(here, modules) or { continue }
			if name != '' {
				path := resolve(root, name)
				if r.files.is_dir(path) {
					if found := given_package(r.manifest(path)!) {
						for exports in fields_of(found, r.options.exports_fields) {
							if target := given(r.package_exports(path, '.' + rest, exports, mut ctx)!) {
								return r.load_match(request, target, mut ctx)!
							}
						}
					}
				} else {
					if rest != '' {
						continue
					}
					if name.starts_with('@') {
						if up := parent(path) {
							if !r.files.is_dir(up) {
								continue
							}
						}
					}
				}
			}
			if found := given(r.load_path(resolve(root, request), request, mut ctx)!) {
				return found
			}
		}
	}
	return ''
}

// load_match is the file of what the `exports` or the `imports` of a package gave.
fn (mut r Enhanced) load_match(request string, path string, mut ctx EnhancedContext) !string {
	return given(r.load_path(path, '', mut ctx)!) or { return fail(.not_found, request) }
}

fn (mut r Enhanced) package_imports(dir string, request string, mut ctx EnhancedContext) !string {
	found := given_package(r.closest_manifest(dir)!) or { return '' }
	mut has_imports := false
	for imports in fields_of(found, r.options.imports_fields) {
		if imports !is map[string]json2.Any {
			continue
		}
		if !has_imports {
			has_imports = true
			if request == '#' {
				return fail(.invalid, request)
			}
		}
		if target := given(r.match_key(request, imports as map[string]json2.Any, found.dir, true, mut ctx)!) {
			return r.load_match(request, target, mut ctx)!
		}
	}
	if has_imports {
		return fail(.invalid, request)
	}
	return ''
}

// package_exports ports PACKAGE_EXPORTS_RESOLVE.
fn (mut r Enhanced) package_exports(dir string, subpath string, exports json2.Any, mut ctx EnhancedContext) !string {
	if exports is map[string]json2.Any {
		mut paths := false
		mut conditions := false
		for key, _ in exports {
			if key.starts_with('.') || key.starts_with('#') {
				paths = true
			} else {
				conditions = true
			}
		}
		if paths && conditions {
			return fail(.invalid, dir)
		}
	}
	if subpath == '.' {
		mut main := exports
		mut has_main := true
		if exports is map[string]json2.Any {
			if '.' in exports {
				main = exports['.'] or { json2.Any(json2.null) }
			} else {
				for key, _ in exports {
					if key.starts_with('./') || key.starts_with('#') {
						has_main = false
						break
					}
				}
			}
		} else if exports !is string && exports !is []json2.Any {
			has_main = false
		}
		if has_main {
			if found := given(r.package_target(dir, '.', main, none, false, mut ctx)!) {
				return found
			}
		}
	}
	if exports is map[string]json2.Any {
		if found := given(r.match_key(subpath, exports, dir, false, mut ctx)!) {
			return found
		}
	}
	return fail(.invalid, dir)
}

// match_key ports PACKAGE_IMPORTS_EXPORTS_RESOLVE.
fn (mut r Enhanced) match_key(key string, object map[string]json2.Any, dir string, imports bool, mut ctx EnhancedContext) !string {
	if key.ends_with('/') {
		return ''
	}
	if !key.contains('*') {
		if key in object {
			target := object[key] or { json2.Any(json2.null) }
			return r.package_target(dir, key, target, none, imports, mut ctx)!
		}
	}
	mut best := ''
	mut best_match := ''
	mut target := json2.Any(json2.null)
	for pattern, value in object {
		if !pattern.starts_with('./') && !pattern.starts_with('#') {
			continue
		}
		if star := pattern.index('*') {
			base := pattern[..star]
			trailer := pattern[star + 1..]
			if key.starts_with(base) && !trailer.contains('*') && (trailer == ''
				|| (key.len >= pattern.len && key.ends_with(trailer)))
				&& compare_patterns(best, pattern) > 0 {
				target = value
				best_match = key[base.len..key.len - trailer.len]
				best = pattern
			}
		} else if pattern.ends_with('/') && key.starts_with(pattern)
			&& compare_patterns(best, pattern) > 0 {
			target = value
			best_match = key[pattern.len..]
			best = pattern
		}
	}
	if best == '' {
		return ''
	}
	return r.package_target(dir, best, target, best_match, imports, mut ctx)!
}

// compare_patterns ports PATTERN_KEY_COMPARE: which of two keys goes first.
fn compare_patterns(a string, b string) int {
	if a == '' {
		return 1
	}
	star_a := a.index_u8(`*`)
	star_b := b.index_u8(`*`)
	base_a := if star_a < 0 { a.len } else { star_a + 1 }
	base_b := if star_b < 0 { b.len } else { star_b + 1 }
	if base_a != base_b {
		return if base_a > base_b { -1 } else { 1 }
	}
	if star_a < 0 {
		return 1
	}
	if star_b < 0 {
		return -1
	}
	return if a.len > b.len {
		-1
	} else if b.len > a.len {
		1
	} else {
		0
	}
}

// package_target ports PACKAGE_TARGET_RESOLVE.
fn (mut r Enhanced) package_target(dir string, key string, target json2.Any, matched ?string, imports bool, mut ctx EnhancedContext) !string {
	if target is string {
		text := fill_target(dir, key, target, matched)!
		if !target.starts_with('./') {
			if !imports || target.starts_with('../') || target.starts_with('/') {
				return fail(.invalid, target)
			}
			return r.package_resolve(dir, text, mut ctx)!
		}
		for name in text.split_any(slashes) {
			if name == '..' || name.to_lower_ascii() == 'node_modules' {
				return fail(.invalid, text)
			}
		}
		return resolve(dir, text)
	}
	if target is map[string]json2.Any {
		for condition, value in target {
			if condition == 'default' || condition in r.options.condition_names
				|| condition in r.conditions {
				if found := given(r.package_target(dir, key, value, matched, imports, mut ctx)!) {
					return found
				}
			}
		}
		return ''
	}
	if target is []json2.Any {
		if target.len == 0 {
			return fail(.invalid, key)
		}
		for value in target {
			found := r.package_target(dir, key, value, matched, imports, mut ctx) or { continue }
			if found != '' {
				return found
			}
		}
	}
	return ''
}

// fill_target puts what matched the pattern of a key in its target.
fn fill_target(dir string, key string, target string, matched ?string) !string {
	text := matched or { return target }
	if !key.contains('*') && !target.contains('*') {
		if key.ends_with('/') && target.ends_with('/') {
			return target + text
		}
		return fail(.invalid, dir)
	}
	return target.replace('*', text)
}

// package_resolve ports PACKAGE_RESOLVE, for the targets of `imports` that name a package.
fn (mut r Enhanced) package_resolve(dir string, request string, mut ctx EnhancedContext) !string {
	name, rest := split_package(request)
	if r.options.builtin_modules && is_builtin(name) {
		return fail(.builtin, request)
	}
	for modules in r.options.modules {
		mut at := ?string(dir)
		for {
			here := at or { break }
			at = parent(here)
			root := r.module_directory(here, modules) or { continue }
			path := resolve(root, name)
			if !r.files.is_dir(path) {
				continue
			}
			if found := given_package(r.manifest(path)!) {
				for exports in fields_of(found, r.options.exports_fields) {
					if target := given(r.package_exports(path, '.' + rest, exports, mut ctx)!) {
						return target
					}
				}
				if rest == '.' {
					for main in main_fields_of(found, r.options.main_fields) {
						target := resolve(path, main)
						if r.files.is_file(target) && r.is_allowed(target) {
							return target
						}
					}
				}
			}
			ctx.fully_specified = false
			return r.require(path, '.' + rest, mut ctx)!
		}
	}
	return fail(.not_found, request)
}

// fields_of are the values of the fields a package has.
fn fields_of(found &Package, fields [][]string) []json2.Any {
	mut out := []json2.Any{}
	for field in fields {
		mut value := json2.Any(found.data.clone())
		mut has := true
		for name in field {
			if value is map[string]json2.Any {
				value = value[name] or {
					has = false
					break
				}
			} else {
				has = false
				break
			}
		}
		if has {
			out << value
		}
	}
	return out
}

// main_fields_of are the main files a package names.
fn main_fields_of(found &Package, fields []string) []string {
	mut out := []string{}
	for field in fields {
		value := found.data[field] or { continue }
		if value is string {
			out << value
		}
	}
	return out
}
