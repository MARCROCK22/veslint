module importx

import jsregexp
import json2
import os
import tsgo

// createFilesMatcher and parseTsconfig of get-tsconfig 4.14.8, for the `project` lists of
// eslint-import-resolver-typescript: which files a tsconfig has.

// FilesMatcher tells whether a tsconfig has a file.
struct FilesMatcher {
	extensions []string
	files      map[string]bool
	has_files  bool
	include    []jsregexp.JsRegex
	exclude    []jsregexp.JsRegex
}

// FilesConfig is the part of a tsconfig that tells its files.
struct FilesConfig {
mut:
	files           ?[]string
	include         ?[]string
	exclude         ?[]string
	out_dir         string
	declaration_dir string
	allow_js        ?bool
	check_js        ?bool
}

const default_excluded = '(?!(node_modules|bower_components|jspm_packages)(/|$))'

fn new_files_matcher(path string, mut files Files) !&FilesMatcher {
	config := read_files_config(path, mut files, [])!
	dir := dirname(path)
	base := dir.replace('\\', '/')
	mut extensions := ['.ts', '.tsx', '.d.ts', '.cts', '.d.cts', '.mts', '.d.mts']
	if config.allow_js or { config.check_js or { false } } {
		extensions << ['.js', '.jsx', '.cjs', '.mjs']
	}
	place := fn [base, dir] (name string) string {
		text := if name.starts_with(config_dir) {
			resolve(dir, './' + name[config_dir.len..])
		} else {
			name
		}
		absolute := text.replace('\\', '/')
		joined := if is_absolute(absolute) {
			absolute
		} else {
			base.trim_right('/') + '/' + absolute
		}
		return clean_rooted(joined)
	}
	mut listed := map[string]bool{}
	for name in config.files or { []string{} } {
		listed[tsgo.path_key(place(name))] = true
	}
	mut exclude := []jsregexp.JsRegex{}
	excluded := config.exclude or { [config.out_dir, config.declaration_dir].filter(it != '') }
	for name in excluded {
		exclude << jsregexp.js_regex_new('^${exclude_source(place(name))}($|/)', match_flags)!
	}
	mut include := []jsregexp.JsRegex{}
	has_include := config.files == none || config.include != none
	if has_include {
		for name in config.include or { ['**/*'] } {
			mut pattern := place(name)
			if pattern.ends_with('/**') {
				continue
			}
			last := pattern.all_after_last('/')
			if !last.contains_any('.*?') {
				pattern = pattern.trim_right('/') + '/**/*'
			}
			include << jsregexp.js_regex_new('^${include_source(pattern)}$', match_flags)!
		}
	}
	return &FilesMatcher{
		extensions: extensions
		files:      listed
		include:    include
		exclude:    exclude
	}
}

// match_flags: file names have no case on Windows and macOS.
const match_flags = $if linux { '' } $else { 'i' }

// exclude_source is the regular expression of a pattern of `exclude`. `**` is any directories only when
// it is a whole name.
fn exclude_source(pattern string) string {
	source := escape_regexp(pattern)
	mut out := ''
	mut i := 0
	for i < source.len {
		if i > 0 && source[i - 1] == `/` && source[i..].starts_with(r'\*\*/') {
			out += '(.+/)?'
			i += 5
		} else if source[i..].starts_with(r'\*') {
			out += '[^/]*'
			i += 2
		} else if source[i..].starts_with(r'\?') {
			out += '[^/]'
			i += 2
		} else {
			out += source[i].ascii_str()
			i++
		}
	}
	return out
}

// include_source is the regular expression of a pattern of `include`.
fn include_source(pattern string) string {
	source := escape_regexp(pattern)
	mut out := ''
	mut i := 0
	for i < source.len {
		if source[i..].starts_with(r'/\*\*/') {
			out += '(/${default_excluded}[^./][^/]*)*?'
			i += 5
		} else if source[i..].starts_with(r'/\*') {
			out += r'/' + default_excluded + r'[^./]([^./]|(\.(?!min\.js$))?)*'
			i += 3
		} else if source[i..].starts_with(r'\*') {
			out += r'([^./]|(\.(?!min\.js$))?)*'
			i += 2
		} else if source[i..].starts_with(r'/\?') {
			out += '/' + default_excluded + '[^./]'
			i += 3
		} else if source[i..].starts_with(r'\?') {
			out += '[^/]'
			i += 2
		} else {
			out += source[i].ascii_str()
			i++
		}
	}
	return out
}

fn escape_regexp(text string) string {
	mut out := []u8{}
	for c in text {
		if c in [`.`, `*`, `+`, `?`, `^`, `$`, `{`, `}`, `(`, `)`, `|`, `[`, `]`, `\\`] {
			out << `\\`
		}
		out << c
	}
	return out.bytestr()
}

// clean_rooted is an absolute path with `/` and without its `.` and `..`; the `/` at its end goes too.
fn clean_rooted(path string) string {
	root := if path.len > 1 && path[1] == `:` { path[..2] } else { '' }
	return root + '/' + normalize_names(path[root.len..].split('/').filter(it != ''), true).join('/')
}

// matches tells whether the tsconfig has the file.
fn (m &FilesMatcher) matches(file string) bool {
	path := file.replace('\\', '/')
	if tsgo.path_key(path) in m.files {
		return true
	}
	if !m.extensions.any(path.ends_with(it)) {
		return false
	}
	units := path.runes().map(u16(it))
	for pattern in m.exclude {
		if pattern.test(units) or { false } {
			return false
		}
	}
	for pattern in m.include {
		if pattern.test(units) or { false } {
			return true
		}
	}
	return false
}

// read_files_config reads a tsconfig and what it extends.
fn read_files_config(path string, mut files Files, above []string) !FilesConfig {
	if path in above {
		return error('Circularity detected while resolving configuration: ${path}')
	}
	text := os.read_file(path) or { return error('Cannot resolve tsconfig at path: ${path}') }
	data := read_jsonc(text) or { map[string]json2.Any{} }
	dir := dirname(path)
	mut out := FilesConfig{}
	if value := data['files'] {
		out.files = texts_of(value)
	}
	if value := data['include'] {
		out.include = texts_of(value)
	}
	if value := data['exclude'] {
		out.exclude = texts_of(value)
	}
	if value := data['compilerOptions'] {
		if value is map[string]json2.Any {
			out.out_dir = text_of(value['outDir'] or { json2.Any('') })
			out.declaration_dir = text_of(value['declarationDir'] or { json2.Any('') })
			if option := value['allowJs'] {
				out.allow_js = is_true(option)
			}
			if option := value['checkJs'] {
				out.check_js = is_true(option)
			}
		}
	}
	if value := data['extends'] {
		for name in texts_of(value).reverse() {
			mut seen := above.clone()
			seen << path
			target := find_extended(dir, name, mut files) or {
				return error("File '${name}' not found.")
			}
			base := read_files_config(target, mut files, seen)!
			from := dirname(target)
			place := fn [from] (name string) string {
				return if name.starts_with(config_dir) || is_absolute(name) {
					name
				} else {
					child(from, name)
				}
			}
			if out.files == none {
				if list := base.files {
					out.files = list.map(place(it))
				}
			}
			if out.include == none {
				if list := base.include {
					out.include = list.map(place(it))
				}
			}
			if out.exclude == none {
				if list := base.exclude {
					out.exclude = list.map(place(it))
				}
			}
			if out.out_dir == '' && base.out_dir != '' {
				out.out_dir = place(base.out_dir)
			}
			if out.declaration_dir == '' && base.declaration_dir != '' {
				out.declaration_dir = place(base.declaration_dir)
			}
			if out.allow_js == none {
				out.allow_js = base.allow_js
			}
			if out.check_js == none {
				out.check_js = base.check_js
			}
		}
	}
	return out
}

// find_extended ports resolveExtendsPath.
fn find_extended(dir string, name string, mut files Files) ?string {
	if name == '..' || name.starts_with('.') || is_absolute(name) {
		path := resolve(dir, if name == '..' { '../tsconfig.json' } else { name })
		if files.is_file(path) {
			return path
		}
		if !files.exists(path) && !path.ends_with('.json') && files.exists(path + '.json') {
			return path + '.json'
		}
		return none
	}
	package_name, rest := split_package(name)
	subpath := rest.trim_left('/')
	mut at := dir
	mut root := ''
	for {
		candidate := child(child(at, 'node_modules'), package_name)
		if files.exists(candidate) {
			root = candidate
			break
		}
		at = parent(at) or { return none }
	}
	if !files.is_dir(root) {
		return none
	}
	root = files.real_path(root)
	if found := files.package_at(child(root, 'package.json')) {
		mut target := if subpath == '' { 'tsconfig.json' } else { subpath }
		if exports := found.data['exports'] {
			mut resolver := new_enhanced(EnhancedOptions{
				condition_names: ['require', 'types']
			}, mut files)
			mut ctx := EnhancedContext{}
			target = resolver.package_exports(root, if subpath == '' { '.' } else { './' + subpath },
				exports, mut ctx) or { return none }
			if target == '' {
				return none
			}
		} else {
			if subpath == '' {
				own := text_of(found.data['tsconfig'] or { json2.Any('') })
				if own != '' {
					target = own
				}
			}
			target = join(root, target)
		}
		if files.is_file(target) {
			return target
		}
	}
	path := join(root, subpath)
	if !path.ends_with('.json') && files.exists(path + '.json') {
		return path + '.json'
	}
	if files.is_dir(path) {
		file := child(path, 'tsconfig.json')
		return if files.exists(file) { file } else { none }
	}
	return if path.ends_with('.json') && files.exists(path) { path } else { none }
}
