module importx

import json2
import os

// A port of `Module._findPath` of node 24 (lib/internal/modules/cjs/loader.js) with the `exports` of
// packages (lib/internal/modules/esm/resolve.js), which eslint-import-resolver-alias and others use:
// what `require` finds, without the package of the file itself nor its `imports`. The errors have the
// first line of node's.

const node_extensions = ['.js', '.json', '.node']
const node_conditions = ['node', 'require', 'module-sync', 'node-addons']

// invalid_target is the code of the error of a target that is not valid: a list goes on after it.
const invalid_target = 1

// BadMain is the error of a package whose `main` is not there.
struct BadMain {
	Error
	file string
	dir  string
}

fn (e BadMain) msg() string {
	return 'Cannot find module \'${e.file}\'. Please verify that the package.json has a valid "main" entry'
}

// NodeFinder finds files as `require` does.
@[heap]
struct NodeFinder {
	extensions []string
mut:
	files &Files
}

// NodeTarget is what a target of `exports` gives: a path, `null` or, with neither, nothing.
struct NodeTarget {
	path    string
	is_null bool
}

// is_dot_relative ports isRelative.
fn is_dot_relative(request string) bool {
	if request in ['.', '..'] || request.starts_with('./') || request.starts_with('../') {
		return true
	}
	$if windows {
		return request.starts_with('.\\') || request.starts_with('..\\')
	}
	return false
}

// node_modules_paths ports Module._nodeModulePaths with the global paths after them.
fn node_modules_paths(dir string) []string {
	mut out := []string{}
	mut at := dir
	for {
		if basename(at) != 'node_modules' {
			out << child(at, 'node_modules')
		}
		at = parent(at) or { break }
	}
	out << os.getenv('NODE_PATH').split(os.path_delimiter).filter(it != '')
	home := os.getenv(if os.user_os() == 'windows' { 'USERPROFILE' } else { 'HOME' })
	if home != '' {
		out << [resolve(home, '.node_modules'), resolve(home, '.node_libraries')]
	}
	return out
}

// require_resolve ports `require.resolve(request, { paths: [dir] })` for a request that is not of node.
fn (mut n NodeFinder) require_resolve(request string, dir string) !string {
	found := n.find(request, if is_dot_relative(request) { [dir] } else { node_modules_paths(dir) })!
	return if found == '' { error("Cannot find module '${request}'") } else { found }
}

// find is Module._findPath: '' when there is no file.
fn (mut n NodeFinder) find(request string, paths []string) !string {
	absolute := is_absolute(request)
	trailing := request.ends_with('/') || request in ['.', '..'] || request.ends_with('/.')
		|| request.ends_with('/..')
	inside := !is_dot_relative(request) || !normalize(request).starts_with('..')
	for dir in if absolute { [''] } else { paths } {
		if inside && dir != '' && !n.files.is_dir(dir) {
			continue
		}
		if !absolute {
			found := n.exported(dir, request)!
			if found != '' {
				return found
			}
		}
		base := if absolute { resolve(request, '') } else { resolve(dir, request) }
		mut found := ''
		if !trailing {
			found = n.file(base)
			if found == '' {
				found = n.with_extension(base)
			}
		}
		if found == '' && n.files.is_dir(base) {
			found = n.package_main(base)!
		}
		if found != '' {
			return found
		}
	}
	return ''
}

// file ports tryFile.
fn (mut n NodeFinder) file(path string) string {
	return if n.files.is_file(path) { n.files.real_path(path) } else { '' }
}

// with_extension ports tryExtensions.
fn (mut n NodeFinder) with_extension(path string) string {
	for extension in n.extensions {
		found := n.file(path + extension)
		if found != '' {
			return found
		}
	}
	return ''
}

// package_main ports tryPackage.
fn (mut n NodeFinder) package_main(dir string) !string {
	mut main := ''
	if found := given_package(n.manifest(dir)!) {
		main = text_of(found.data['main'] or { json2.Any('') })
	}
	if main != '' {
		filename := resolve(dir, main)
		for path in [n.file(filename), n.with_extension(filename),
			n.with_extension(resolve(filename, 'index')), n.with_extension(resolve(dir, 'index'))] {
			if path != '' {
				return path
			}
		}
		return BadMain{
			file: filename
			dir:  dir
		}
	}
	return n.with_extension(resolve(dir, 'index'))
}

// manifest is the package.json of a directory, no_package without one.
fn (mut n NodeFinder) manifest(dir string) !&Package {
	path := child(dir, 'package.json')
	found := n.files.package_at(path) or { return no_package }
	if !found.valid || !found.object {
		return error('Error [ERR_INVALID_PACKAGE_CONFIG]: Invalid package config ${path}.')
	}
	return found
}

// package_request splits a request in the name of a package and the rest, by EXPORTS_PATTERN.
fn package_request(request string) (string, string) {
	mut starts := []int{}
	if request.starts_with('@') {
		slash := request.index('/') or { -1 }
		if slash > 1 && !request[1..slash].contains_any('\\%') {
			starts << slash + 1
		}
	}
	starts << 0
	for start in starts {
		if start >= request.len || request[start] in [`.`, `/`, `\\`, `%`] {
			continue
		}
		mut end := start + 1
		for end < request.len && request[end] !in [`/`, `\\`, `%`] {
			end++
		}
		if end == request.len || request[end] == `/` {
			return request[..end], request[end..]
		}
	}
	return '', ''
}

// exported ports resolveExports: the file the `exports` of the package of a request give.
fn (mut n NodeFinder) exported(modules string, request string) !string {
	name, rest := package_request(request)
	if name == '' {
		return ''
	}
	dir := resolve(modules, name)
	found := given_package(n.manifest(dir)!) or { return '' }
	exports := found.data['exports'] or { return '' }
	if exports !is string && exports !is []json2.Any && exports !is map[string]json2.Any {
		return ''
	}
	path := n.exports_target(dir, '.' + rest, exports)!
	file := n.file(path)
	return if file == '' { error("Cannot find module '${path}'") } else { file }
}

// exports_target ports packageExportsResolve.
fn (n &NodeFinder) exports_target(dir string, subpath string, exports json2.Any) !string {
	manifest := child(dir, 'package.json')
	mut targets := map[string]json2.Any{}
	if exports is map[string]json2.Any {
		mut sugar := false
		for i, key in exports.keys() {
			conditional := !key.starts_with('.')
			if i == 0 {
				sugar = conditional
			} else if sugar != conditional {
				return error('Error [ERR_INVALID_PACKAGE_CONFIG]: Invalid package config ${manifest}. "exports" cannot contain some keys starting with \'.\' and some not. The exports object must either be an object of package subpath keys or an object of main entry condition name keys only.')
			}
		}
		if sugar {
			targets['.'] = exports
		} else {
			targets = exports.clone()
		}
	} else {
		targets['.'] = exports
	}
	missing := if subpath == '.' {
		'Error [ERR_PACKAGE_PATH_NOT_EXPORTED]: No "exports" main defined in ${manifest}'
	} else {
		'Error [ERR_PACKAGE_PATH_NOT_EXPORTED]: Package subpath \'${subpath}\' is not defined by "exports" in ${manifest}'
	}
	if target := targets[subpath] {
		if !subpath.contains('*') && !subpath.ends_with('/') {
			found := n.target(dir, target, subpath, none)!
			return if found.path == '' { error(missing) } else { found.path }
		}
	}
	mut best := ''
	mut matched := ''
	for key, _ in targets {
		star := key.index('*') or { continue }
		trailer := key[star + 1..]
		if subpath.starts_with(key[..star]) && subpath.len >= key.len && subpath.ends_with(trailer)
			&& compare_patterns(best, key) == 1 && !trailer.contains('*') {
			best = key
			matched = subpath[star..subpath.len - trailer.len]
		}
	}
	if best != '' {
		found := n.target(dir, targets[best] or { json2.Any(json2.null) }, best, matched)!
		if found.path != '' {
			return found.path
		}
	}
	return error(missing)
}

// has_invalid_segment ports deprecatedInvalidSegmentRegEx.
fn has_invalid_segment(path string) bool {
	return path.split_any('/\\').any(unescape_url(it).to_lower_ascii() in ['.', '..', 'node_modules'])
}

// unescape_url undoes the `%xx` of a text.
fn unescape_url(text string) string {
	if !text.contains('%') {
		return text
	}
	mut out := []u8{cap: text.len}
	for i := 0; i < text.len; i++ {
		if text[i] == `%` && i + 2 < text.len && text[i + 1].is_hex_digit()
			&& text[i + 2].is_hex_digit() {
			out << ((hex_digit(text[i + 1]) << 4) | hex_digit(text[i + 2]))
			i += 2
		} else {
			out << text[i]
		}
	}
	return out.bytestr()
}

fn hex_digit(c u8) u8 {
	return if c <= `9` { c - `0` } else { (c | 0x20) - `a` + 10 }
}

// target ports resolvePackageTarget; `matched` is what the `*` of the key `key` stands for.
fn (n &NodeFinder) target(dir string, target json2.Any, key string, matched ?string) !NodeTarget {
	manifest := child(dir, 'package.json')
	match target {
		string {
			if !target.starts_with('./') || has_invalid_segment(target[2..]) {
				return invalid_target_error(dir, key, json2.encode(json2.Any(target)), target != ''
					&& !target.starts_with('./'))
			}
			mut path := target[2..]
			if text := matched {
				if has_invalid_segment(text) {
					request := key.replace_once('*', text)
					return error('TypeError [ERR_INVALID_MODULE_SPECIFIER]: Invalid module "${request}" request is not a valid match in pattern "${key}" for the "exports" resolution of ${manifest}')
				}
				path = path.replace('*', text)
			}
			// It is a URL: a `?` or a `#` ends the path.
			end := path.index_any('?#')
			return NodeTarget{
				path: dir + '/' + unescape_url(if end < 0 { path } else { path[..end] })
			}
		}
		[]json2.Any {
			mut failed := ''
			mut is_null := false
			for item in target {
				found := n.target(dir, item, key, matched) or {
					if err.code() != invalid_target {
						return err
					}
					failed = err.msg()
					is_null = false
					continue
				}
				if found.path != '' {
					return found
				}
				if found.is_null {
					failed = ''
					is_null = true
				}
			}
			if failed != '' {
				return error_with_code(failed, invalid_target)
			}
			return NodeTarget{
				is_null: is_null || target.len == 0
			}
		}
		map[string]json2.Any {
			for condition, _ in target {
				if condition == condition.int().str() && condition.int() >= 0 {
					return error('Error [ERR_INVALID_PACKAGE_CONFIG]: Invalid package config ${manifest}. "exports" cannot contain numeric property keys.')
				}
			}
			for condition, value in target {
				if condition == 'default' || condition in node_conditions {
					found := n.target(dir, value, key, matched)!
					if found.path != '' || found.is_null {
						return found
					}
				}
			}
			return NodeTarget{}
		}
		json2.Null {
			return NodeTarget{
				is_null: true
			}
		}
		else {
			return invalid_target_error(dir, key, json2.encode(json2.Any(target.str())), true)
		}
	}
}

fn invalid_target_error(dir string, key string, target string, relative bool) IError {
	name := if key == '.' {
		'"exports" main target ${target} defined'
	} else {
		'"exports" target ${target} defined for \'${key}\''
	}
	manifest := child(dir, 'package.json')
	end := if relative { '; targets must start with "./"' } else { '' }
	return error_with_code('Error [ERR_INVALID_PACKAGE_TARGET]: Invalid ${name} in the package config ${manifest}${end}',
		invalid_target)
}
