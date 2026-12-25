module importx

import globs
import json2
import jsregexp
import os

// Ports of the other published resolvers of eslint-plugin-import whose options are data: what
// eslint-plugin-import-x asks of each one, with its errors. The ones that run the configuration of
// another tool (eslint-import-resolver-webpack, -babel-module…) are not here.
// tools/gen_other_resolver_cases.mjs compares them with the packages.

// other_resolvers are the packages and the kind of resolver each one is.
const other_resolvers = {
	'eslint-import-resolver-alias':                    ResolverKind.alias
	'eslint-import-resolver-alias-array':              ResolverKind.alias_array
	'eslint-import-resolver-custom-alias':             ResolverKind.custom_alias
	'eslint-import-resolver-jest':                     ResolverKind.jest
	'eslint-import-resolver-vite':                     ResolverKind.vite
	'eslint-import-resolver-meteor':                   ResolverKind.meteor
	'eslint-import-resolver-reactnative':              ResolverKind.reactnative
	'eslint-import-resolver-react-native':             ResolverKind.react_native
	'eslint-import-resolver-nuxt':                     ResolverKind.nuxt
	'eslint-import-resolver-jsconfig':                 ResolverKind.jsconfig
	'eslint-import-resolver-module-alias':             ResolverKind.module_alias
	'eslint-import-resolver-babel-plugin-root-import': ResolverKind.root_import
	'eslint-import-resolver-exports':                  ResolverKind.exports
	'eslint-plugin-import-exports-imports-resolver':   ResolverKind.exports_imports
	'@tophat/eslint-import-resolver-require':          ResolverKind.require
	'eslint-import-resolver-oxc':                      ResolverKind.oxc
}

// OtherResolver is one of them with the options of a setting.
@[heap]
struct OtherResolver {
	kind    ResolverKind
	value   json2.Any // the options as they are written
	given   bool      // there are options
	options map[string]json2.Any
	home    string // the directory of the package of the resolver
	cwd     string
mut:
	files    &Files
	finder   &NodeFinder = unsafe { nil }
	old      &LegacyNode = unsafe { nil }
	enhanced &Enhanced   = unsafe { nil }
	// What was read once: the directories of `packages`, and the options of babel-plugin-root-import.
	packages     []string
	has_packages bool
	roots        []RootImport
	has_roots    bool
	no_roots     bool
	base         string // the directory of the configuration of Babel with them, or cwd
}

// RootImport is a prefix of babel-plugin-root-import and its directory.
struct RootImport {
	prefix string
	suffix string
}

fn (mut r Resolver) new_other(kind ResolverKind, entry LegacyEntry, home string) &OtherResolver {
	mut o := &OtherResolver{
		kind:    kind
		value:   entry.value
		given:   entry.has_value
		options: entry.options
		home:    home
		cwd:     r.cwd
		base:    r.cwd
		files:   r.files
	}
	match kind {
		.alias, .alias_array {
			given := o.options['extensions'] or { json2.Any('') }
			extensions := if given is []json2.Any { texts_of(given) } else { []string{} }
			o.finder = &NodeFinder{
				extensions: if extensions.len == 0 { node_extensions } else { extensions }
				files:      r.files
			}
		}
		.exports_imports, .require {
			o.finder = &NodeFinder{
				extensions: node_extensions
				files:      r.files
			}
		}
		.oxc {
			o.enhanced = new_enhanced(oxc_options(o.options, r.cwd, mut r.files), mut r.files)
		}
		.jest, .exports {}
		else {
			mut values := o.options.clone()
			mut fallback := ['.js']
			mut main := true
			match kind {
				.custom_alias, .jsconfig {
					// Only `extensions` counts.
					values = {
						'extensions': o.options['extensions'] or { json2.Any(json2.null) }
					}
					if kind == .jsconfig {
						fallback = ['.js', '.jsx']
					}
				}
				.vite {
					values = {
						'extensions': object_of(object_of(o.options['viteConfig'] or { json2.Any('') })['resolve'] or {
							json2.Any('')
						})['extensions'] or { json2.Any(json2.null) }
					}
					fallback = ['.mjs', '.js', '.ts', '.jsx', '.tsx', '.json']
					main = false
				}
				.root_import {
					values.clear()
					fallback = ['.js', '.json']
				}
				.react_native, .module_alias {
					fallback = ['.js', '.json']
				}
				.reactnative {
					fallback = ['.js', '.json', '.android.js', '.ios.js']
				}
				.nuxt {
					fallback = ['.mjs', '.js', '.json', '.vue']
					main = false
				}
				else {}
			}
			o.old = new_old_resolve(values, fallback, main, mut r.files)
		}
	}
	return o
}

// new_old_resolve is `resolve.sync` 1.x with some options; `jsnext`: its packageFilter takes
// `jsnext:main` for `main`.
fn new_old_resolve(values map[string]json2.Any, fallback []string, jsnext bool, mut files Files) &LegacyNode {
	mut options := map[string]json2.Any{}
	for name, value in values {
		if name != 'exportsCategory' {
			options[name] = value
		}
	}
	if !is_truthy(options['extensions'] or { json2.Any(json2.null) }) {
		options['extensions'] = json2.Any(fallback.map(json2.Any(it)))
	}
	options['engines'] = json2.Any(false)
	// It keeps the links, unless the option is `false`.
	keeps := options['preserveSymlinks'] or { json2.Any(true) }
	options['preserveSymlinks'] = json2.Any(text_or_bool(keeps))
	mut old := new_legacy_node(options, unsafe { nil }, mut files)
	old.old = true
	old.jsnext = jsnext
	return old
}

const answer_core = Resolved{
	found: true
}
const answer_undefined = Resolved{
	undefined: true
}

fn answer(path string) Resolved {
	return Resolved{
		found: path != ''
		path:  path
	}
}

// sync is `resolve.sync`: '' when it throws; a module of node is its own name.
fn (mut o OtherResolver) sync(request string, file string) string {
	if is_builtin(request) {
		return request
	}
	return o.old.find(request, dirname(file), true) or { '' }
}

// type_error is the error of JavaScript that reads `name` of undefined.
fn type_error(name string) IError {
	return error("TypeError: Cannot read properties of undefined (reading '${name}')")
}

fn (mut o OtherResolver) resolve(request string, file string) !Resolved {
	match o.kind {
		.alias, .alias_array {
			return o.alias(request, file)!
		}
		.custom_alias {
			return o.custom_alias(request, file)!
		}
		.jest {
			return o.jest(request, file)!
		}
		.vite {
			return o.vite(request, file)!
		}
		.meteor {
			return o.meteor(request, file)!
		}
		.reactnative {
			return o.reactnative(request, file)
		}
		.react_native {
			return o.react_native(request, file)
		}
		.nuxt {
			return o.nuxt(request, file)
		}
		.jsconfig {
			return o.jsconfig(request, file)!
		}
		.module_alias {
			return o.module_alias(request, file)!
		}
		.root_import {
			return o.root_import(request, file)!
		}
		.exports {
			return o.exports(request, file)
		}
		.exports_imports {
			return o.exports_imports(request, file)!
		}
		.require {
			if is_builtin(request) && !request.starts_with('node:') {
				return answer_undefined
			}
			if is_builtin(request) {
				return answer(request)
			}
			return answer(o.finder.require_resolve(request, dirname(file)) or { '' })
		}
		.oxc {
			if is_builtin(request) {
				return answer_core
			}
			query := request.last_index('?') or { request.len }
			return answer(o.enhanced.resolve(dirname(file), request[..query]) or { '' })
		}
		else {
			return Resolved{}
		}
	}
}

// js_text is the text JavaScript makes of a value.
fn js_text(value json2.Any) string {
	return match value {
		string { value }
		json2.Null { 'null' }
		[]json2.Any { value.map(if it is json2.Null { '' } else { js_text(it) }).join(',') }
		map[string]json2.Any { '[object Object]' }
		else { value.str() }
	}
}

// expand_replacement ports GetSubstitution: the `$` of the second argument of `replace`. `groups` are
// the ones of the match of `text`, in UTF-16 units, or the match itself for a text that was looked for.
fn expand_replacement(replacement string, text string, start int, end int, groups []string) string {
	if !replacement.contains('$') {
		return replacement
	}
	mut out := []u8{}
	mut i := 0
	for i < replacement.len {
		c := replacement[i]
		next := if i + 1 < replacement.len { replacement[i + 1] } else { u8(0) }
		if c != `$` || next == 0 {
			out << c
			i++
			continue
		}
		match next {
			`$` {
				out << `$`
			}
			`&` {
				out << text[start..end].bytes()
			}
			`\`` {
				out << text[..start].bytes()
			}
			`'` {
				out << text[end..].bytes()
			}
			else {
				if next.is_digit() {
					mut number := int(next - `0`)
					mut length := 1
					if i + 2 < replacement.len && replacement[i + 2].is_digit() {
						two := number * 10 + int(replacement[i + 2] - `0`)
						if two >= 1 && two <= groups.len {
							number = two
							length = 2
						}
					}
					if number >= 1 && number <= groups.len {
						out << groups[number - 1].bytes()
						i += 1 + length
						continue
					}
				}
				out << c
				i++
				continue
			}
		}
		i += 2
	}
	return out.bytestr()
}

// replace_text is `text.replace(what, replacement)` with a text.
fn replace_text(text string, what string, replacement string) string {
	at := text.index(what) or { return text }
	end := at + what.len
	return text[..at] + expand_replacement(replacement, text, at, end, []string{}) + text[end..]
}

// PatternMatch is a match of a regular expression: its bytes and its groups.
struct PatternMatch {
	found  bool
	start  int
	end    int
	groups []string
}

// match_pattern is `text.match(new RegExp(source))`; the error is the one of the constructor.
fn match_pattern(source string, text string) !PatternMatch {
	wrong := jsregexp.regexp_error(source, '')
	if wrong != '' {
		return error('SyntaxError: ' + wrong)
	}
	pattern := jsregexp.js_regex_new(source, '') or { return error('SyntaxError: ' + err.msg()) }
	units := utf16_units(text)
	found, start, end, slots := pattern.exec(units, 0)!
	if !found {
		return PatternMatch{}
	}
	mut groups := []string{}
	for i := 2; i + 1 < slots.len; i += 2 {
		groups << if slots[i] < 0 || slots[i + 1] < 0 {
			''
		} else {
			units_text(units[slots[i]..slots[i + 1]])
		}
	}
	return PatternMatch{
		found:  true
		start:  units_text(units[..start]).len
		end:    units_text(units[..end]).len
		groups: groups
	}
}

// units_text is the text of some UTF-16 units.
fn units_text(units []u16) string {
	return jsregexp.utf16_code_points(units).map(rune(it)).string()
}

// alias ports eslint-import-resolver-alias 1.1.2 and eslint-import-resolver-alias-array 1.2.2, which
// takes several targets.
fn (mut o OtherResolver) alias(request string, file string) !Resolved {
	if is_builtin_module_name(request) {
		return answer_core
	}
	dir := dirname(file)
	if request.starts_with('.') {
		return answer(o.finder.find(resolve(dir, request), []string{})!)
	}
	mut path := request
	given := o.value
	entries := if given is []json2.Any {
		json2.Any(given)
	} else {
		o.options['map'] or { json2.Any('') }
	}
	if entries is []json2.Any {
		for entry in entries {
			pair := if entry is []json2.Any { entry } else { []json2.Any{} }
			name := if pair.len > 0 { js_text(pair[0]) } else { 'undefined' }
			found := match_pattern('^${name}(\$|/)', request)!
			if !found.found {
				continue
			}
			first := if found.groups.len > 0 { found.groups[0] } else { '' }
			matched := request[found.start..found.end]
			target := if pair.len > 1 { pair[1] } else { json2.Any('undefined') }
			if o.kind == .alias_array && target is []json2.Any {
				for item in target {
					path = replace_text(request, matched, js_text(item) + first)
					if o.find_from(path, dir)! != '' {
						break
					}
				}
			} else {
				path = replace_text(request, matched, js_text(target) + first)
			}
			break
		}
	}
	return answer(o.find_from(path, dir)!)
}

// find_from looks for a module of a directory; a relative one is of the directory ESLint runs in.
fn (mut o OtherResolver) find_from(path string, dir string) !string {
	if path.starts_with('.') {
		return o.finder.find(resolve(o.cwd, path), []string{})!
	}
	return o.finder.find(path, node_modules_paths(dir))!
}

// is_builtin_module_name tells whether a name is in `builtinModules` of node:module.
fn is_builtin_module_name(name string) bool {
	return name in builtin_names || (name.starts_with('node:') && name[5..] in builtin_prefixed)
}

// glob_parent ports glob-parent 6.0.2.
fn glob_parent(pattern string) string {
	mut text := pattern
	$if windows {
		if !text.contains('/') {
			text = text.replace('\\', '/')
		}
	}
	open := if text.ends_with('}') {
		'{'
	} else if text.ends_with(']') {
		'['
	} else {
		''
	}
	if open != '' {
		if at := text.index(open) {
			if text[at + 1..text.len - 1].contains('/') {
				text += '/'
			}
		}
	}
	text += 'a'
	for {
		text = posix_dirname(text)
		if !is_globby(text) {
			break
		}
	}
	mut out := []u8{cap: text.len}
	for i := 0; i < text.len; i++ {
		if text[i] == `\\` && i + 1 < text.len && text[i + 1] in [`!`, `*`, `?`, `|`, `[`, `]`,
			`(`, `)`, `{`, `}`] {
			continue
		}
		out << text[i]
	}
	return out.bytestr()
}

fn is_globby(text string) bool {
	if open := text.last_index('(') {
		if open + 1 < text.len && !text[open + 1..].contains(')') {
			return true
		}
	}
	if text.starts_with('{') || text.starts_with('[') {
		return true
	}
	for i := 1; i < text.len; i++ {
		if text[i] in [`{`, `[`] && text[i - 1] != `\\` {
			return true
		}
	}
	return globs.is_glob(text)
}

// workspace_of is the first directory of `packages` a file is in, or the one ESLint runs in. With
// `strict`, one of their parents that is not there is an error.
fn (mut o OtherResolver) workspace_of(file string, strict bool) !string {
	if !o.has_packages {
		for pattern in texts_of(o.options['packages'] or { json2.Any([]json2.Any{}) }) {
			dir := resolve(o.cwd, glob_parent(pattern))
			if !o.files.is_dir(dir) {
				if strict {
					return error(if o.files.is_file(dir) {
						"ENOTDIR: not a directory, scandir '${dir}'"
					} else {
						"ENOENT: no such file or directory, scandir '${dir}'"
					})
				}
				continue
			}
			mut names := os.ls(dir) or { continue }
			names.sort()
			for name in names {
				path := child(dir, name)
				if !o.files.exists(path) {
					return error("ENOENT: no such file or directory, stat '${path}'")
				}
				if !o.files.is_file(path) {
					o.packages << path
				}
			}
		}
		o.has_packages = true
	}
	for path in o.packages {
		if file.len > path.len && file.starts_with(path) && is_separator(file[path.len]) {
			return path
		}
	}
	return o.cwd
}

// custom_alias ports eslint-import-resolver-custom-alias 1.3.2.
fn (mut o OtherResolver) custom_alias(request string, file string) !Resolved {
	if is_builtin(request) {
		return answer_core
	}
	if !o.given {
		return type_error('packages')
	}
	root := o.workspace_of(file, false)!
	mut source := request
	for prefix, target in object_of(o.options['alias'] or { json2.Any('') }) {
		matches := if prefix == '' {
			source == '' || source[0] !in [`.`, `/`]
		} else {
			source.starts_with(prefix) && source.len > prefix.len && source[prefix.len] == `/`
		}
		if !matches && source != prefix {
			continue
		}
		if target !is string {
			return Resolved{}
		}
		base := resolve(root, text_of(target))
		source = if matches { join(base, source[prefix.len..]) } else { base }
	}
	return answer(o.sync(source, file))
}

// find_root ports find-root: the directory of the closest package.json of a file.
fn (mut o OtherResolver) find_root(file string) !string {
	mut at := file
	for {
		if o.files.exists(child(at, 'package.json')) {
			return at
		}
		at = parent(at) or { return error('package.json not found in path') }
	}
	return error('package.json not found in path')
}

// jest ports eslint-import-resolver-jest 3.0.2; a configuration that is JavaScript is not read
// (is_program).
fn (mut o OtherResolver) jest(request string, file string) !Resolved {
	root := o.find_root(file)!
	mut config := map[string]json2.Any{}
	name := text_of(o.options['jestConfigFile'] or { json2.Any('') })
	if name != '' {
		path := resolve(root, name)
		found := o.files.package_at(path) or {
			return error('jestConfigFile not found in ${path}')
		}
		if !found.valid {
			return error('jestConfigFile not found in ${path}')
		}
		config = found.data.clone()
	} else {
		found := o.files.package_at(child(root, 'package.json')) or { return Resolved{} }
		value := found.data['jest'] or { return type_error('testMatch') }
		config = object_of(value)
	}
	base := text_of(config['rootDir'] or { json2.Any('') })
	placed := fn [base, root] (path string) string {
		text := replace_text(path, '<rootDir>', base)
		return if is_absolute(base) { text } else { join(root, text) }
	}
	mut path := ''
	for source, target in object_of(config['moduleNameMapper'] or { json2.Any('') }) {
		found := match_pattern(source, request)!
		if !found.found {
			continue
		}
		path = placed(request[..found.start] + expand_replacement(js_text(target), request, found.start,
			found.end, found.groups) + request[found.end..])
		break
	}
	mut modules := list_or(config, 'moduleDirectories', ['node_modules'])
	for item in list_or(config, 'modulePaths', []string{}) {
		modules << if is_absolute(item) { item } else { placed(item) }
	}
	extensions := list_or(config, 'moduleFileExtensions', ['js', 'json', 'jsx', 'node'])
	o.old = new_old_resolve({
		'extensions':      json2.Any(extensions.map(json2.Any('.' + it)))
		'moduleDirectory': json2.Any(modules.map(json2.Any(it)))
	}, []string{}, false, mut o.files)
	found := o.sync(if path == '' { request } else { path }, file)
	return if is_builtin(found) { answer_core } else { answer(found) }
}

// vite ports eslint-import-resolver-vite 2.2.0. Of `viteConfig` cross `root`, `publicDir` and the alias
// and the extensions of `resolve` (eslint_config.v).
fn (mut o OtherResolver) vite(request string, file string) !Resolved {
	if is_builtin(request) {
		return answer_core
	}
	if !o.given {
		return error("TypeError: Cannot destructure property 'viteConfig' of 'r' as it is undefined.")
	}
	value := o.options['viteConfig'] or { json2.Any(json2.null) }
	if !is_truthy(value) {
		return error("'viteConfig' option must be a vite config object.")
	}
	config := object_of(value)
	mut found := o.sync(request, file)
	if found != '' {
		return answer(found)
	}
	alias := object_of(config['resolve'] or { json2.Any('') })['alias'] or { json2.Any(json2.null) }
	path := vite_alias(alias, request)!
	mut tries := []string{}
	if path != request {
		tries << path
	}
	if is_absolute(path) {
		tries << join(resolve(o.cwd, option_text(config, 'root', '')), path)
	}
	public := config['publicDir'] or { json2.Any('public') }
	if public !is bool || public as bool {
		tries << join(resolve(o.cwd, option_text(config, 'publicDir', 'public')), path)
	}
	for item in tries {
		found = o.sync(item, file)
		if found != '' {
			return answer(found)
		}
	}
	return Resolved{}
}

// option_text is a text of the options, `fallback` without it.
fn option_text(options map[string]json2.Any, name string, fallback string) string {
	value := options[name] or { return fallback }
	return if value is string { value } else { fallback }
}

fn vite_alias(alias json2.Any, request string) !string {
	if !is_truthy(alias) {
		return request
	}
	mut parts := normalize(request).split(os.path_separator)
	match alias {
		[]json2.Any {
			entries := alias.map(object_of(it))
			for entry in entries {
				if entry['find'] or { json2.Any(json2.null) } == json2.Any(request) {
					return js_text(entry['replacement'] or { json2.Any('undefined') })
				}
			}
			for i in 0 .. parts.len {
				for entry in entries {
					if entry['find'] or { json2.Any(json2.null) } == json2.Any(parts[i]) {
						parts[i] = js_text(entry['replacement'] or { json2.Any('') })
					}
				}
			}
		}
		map[string]json2.Any {
			if target := alias[request] {
				return js_text(target)
			}
			for i, part in parts {
				if target := alias[part] {
					parts[i] = js_text(target)
				}
			}
		}
		else {
			return error('The alias must be either an object, or an array of objects.')
		}
	}
	return parts.join(os.path_separator)
}

// meteor ports eslint-import-resolver-meteor 0.4.0.
fn (mut o OtherResolver) meteor(request string, file string) !Resolved {
	if is_builtin(request) {
		return answer_core
	}
	if request.starts_with('meteor/') {
		root := o.meteor_root(file)!
		name := request.split('/')[1]
		list := if name.contains(':') { 'packages' } else { 'versions' }
		text := os.read_file(join(join(root, '.meteor'), list)) or { return Resolved{} }
		// The class of the original is ` `, `s` and the tab.
		pattern := jsregexp.js_regex_new('^${name}(?:@.*?)?(?:[ s\t]*#.*)?$', 'm') or {
			return Resolved{}
		}
		return Resolved{
			found: pattern.test(utf16_units(text)) or { false }
		}
	}
	mut path := request
	if request.starts_with('/') {
		path = resolve(o.meteor_root(file)!, request[1..])
	}
	if request.starts_with('.') || request.starts_with('/') {
		from := file.replace(os.path_separator, '/')
		if (has_directory(request, 'server') && has_directory(from, 'client'))
			|| (has_directory(request, 'client') && has_directory(from, 'server')) {
			return Resolved{}
		}
	}
	return answer(o.sync(path, file))
}

fn has_directory(path string, name string) bool {
	return path.contains('/${name}/') || path.ends_with('/${name}')
}

fn (mut o OtherResolver) meteor_root(file string) !string {
	inner := option_text(o.options, 'meteorDir', '')
	mut at := file
	for {
		dir := join(at, inner)
		if o.files.exists(join(dir, '.meteor')) {
			return dir
		}
		at = parent(at) or { break }
	}
	return error('.meteor not found in path')
}

// reactnative ports eslint-import-resolver-reactnative 1.0.2: the package of the file by its name.
fn (mut o OtherResolver) reactnative(request string, file string) Resolved {
	mut path := request
	if root := o.find_root(file) {
		if found := o.files.package_at(child(root, 'package.json')) {
			name := found.name()
			if name != '' && request.starts_with(name + '/') {
				path = join(root, request[name.len + 1..])
			}
		}
	}
	return o.old_node(path, file)
}

// old_node ports the resolve of eslint-import-resolver-node 0.2.3.
fn (mut o OtherResolver) old_node(request string, file string) Resolved {
	return if is_builtin(request) { answer_core } else { answer(o.sync(request, file)) }
}

const image_extensions = ['.png', '.jpg', '.gif', '.jpeg']

// react_native ports eslint-import-resolver-react-native 0.2.0.
fn (mut o OtherResolver) react_native(request string, file string) Resolved {
	mut found := o.old_node(request, file)
	if found.found {
		return found
	}
	if image_extensions.any(request.ends_with(it)) {
		found = o.image(request, file, '')
		if found.found {
			return found
		}
	}
	found = o.by_platform(request, file)
	if found.found || found.undefined {
		return found
	}
	return o.by_platform(request + os.path_separator + 'index', file)
}

fn (mut o OtherResolver) by_platform(request string, file string) Resolved {
	platform := option_text(o.options, 'platform', '')
	match platform {
		'', 'both' {
			if o.of_platform(request, file, 'native').found {
				return answer_undefined
			}
			ios := o.of_platform(request, file, 'ios')
			return if ios.found && o.of_platform(request, file, 'android').found {
				ios
			} else {
				Resolved{}
			}
		}
		'any' {
			for name in ['ios', 'android', 'native'] {
				found := o.of_platform(request, file, name)
				if found.found {
					return found
				}
			}
			return Resolved{}
		}
		else {
			return o.of_platform(request, file, platform)
		}
	}
}

fn (mut o OtherResolver) of_platform(request string, file string, platform string) Resolved {
	if image_extensions.any(request.ends_with(it)) {
		return o.image(request, file, '.' + platform)
	}
	return o.old_node(request + '.' + platform, file)
}

fn (mut o OtherResolver) image(request string, file string, platform string) Resolved {
	dot := request.last_index('.') or { return Resolved{} }
	for size in ['', '@1x', '@1.5x', '@2x', '@3x', '@3.5x'] {
		found := o.old_node(request[..dot] + size + platform + request[dot..], file)
		if found.found {
			return found
		}
	}
	return Resolved{}
}

// nuxt ports eslint-import-resolver-nuxt 1.0.1; a request with a `?` is what follows it there.
fn (mut o OtherResolver) nuxt(request string, file string) Resolved {
	mut source := request
	if at := source.last_index('!') {
		source = source[at + 1..]
	}
	if at := source.index('?') {
		source = source[at..]
	}
	root := normalize(option_text(o.options, 'rootDir', o.cwd))
	if source.starts_with('~~') || has_after(source, '@@/') {
		source = join(root, if source.len > 2 { source[2..] } else { '' })
	} else if source.starts_with('~') || has_after(source, '@/') {
		source = join(join(root, option_text(o.options, 'nuxtSrcDir', '')), source[1..])
	} else if source in ['@store', '@router'] {
		source = source[1..]
	}
	return o.old_node(source, file)
}

// has_after tells whether a text has another one with something after it.
fn has_after(text string, what string) bool {
	at := text.index(what) or { return false }
	return at + what.len < text.len
}

// jsconfig ports eslint-import-resolver-jsconfig 1.1.0; a `config` that is JavaScript is not read
// (is_program).
fn (mut o OtherResolver) jsconfig(request string, file string) !Resolved {
	if !o.given {
		return type_error('config')
	}
	given := o.options['config'] or { json2.Any('') }
	mut config := map[string]json2.Any{}
	if given is string {
		if given == '' {
			o.find_root(file)!
			return error('TypeError [ERR_INVALID_ARG_TYPE]: The "path" argument must be of type string. Received undefined')
		}
		path := resolve(o.cwd, given)
		found := o.files.package_at(path) or { return error("Cannot find module '${path}'") }
		if !found.valid {
			return error('SyntaxError: ${path}: it is not JSON')
		}
		config = found.data.clone()
	} else {
		config = object_of(given)
	}
	options := config['compilerOptions'] or { return type_error('paths') }
	root := o.workspace_of(file, true)!
	mut source := request
	for name, targets in object_of(object_of(options)['paths'] or { json2.Any('') }) {
		prefix := name.replace('/*', '')
		inside := source.starts_with(prefix) && source.len > prefix.len && source[prefix.len] == `/`
		if !inside && source != prefix {
			continue
		}
		first := if targets is []json2.Any && targets.len > 0 {
			targets[0]
		} else if targets is string && targets != '' {
			json2.Any(targets[..1])
		} else {
			json2.Any(json2.null)
		}
		if first !is string {
			return Resolved{}
		}
		base := resolve(root, text_of(first).replace('*', ''))
		source = if inside { base + source[prefix.len..] } else { base }
	}
	return answer(o.sync(source, file))
}

// module_alias ports eslint-import-resolver-module-alias 0.1.0: `_moduleAliases` of a package.json.
fn (mut o OtherResolver) module_alias(request string, file string) !Resolved {
	base := option_text(o.options, 'base', '')
	dir := if base == '' { resolve(o.home, '../..') } else { resolve(o.cwd, base) }
	path := child(dir, 'package.json')
	found := o.files.package_at(path) or { return error("Cannot find module '${path}'") }
	aliases := found.data['_moduleAliases'] or {
		return error('TypeError: Cannot convert undefined or null to object')
	}
	mut source := request
	for name, target in object_of(aliases) {
		if request.starts_with(name) && (request.len == name.len || request[name.len] == `/`) {
			if target !is string {
				return Resolved{}
			}
			source = join(join(dir, text_of(target)), request[name.len..])
		}
	}
	return answer(o.sync(source, file))
}

// root_import ports eslint-import-resolver-babel-plugin-root-import 1.1.1.
fn (mut o OtherResolver) root_import(request string, file string) !Resolved {
	if !o.has_roots {
		o.read_roots()!
		o.has_roots = true
	}
	mut source := request
	if !o.no_roots {
		for item in o.roots {
			if (request != '' && request[..1] == item.prefix) || (request.len > 1
				&& request[..2] == item.prefix + '/') {
				from := if request.starts_with('/') { 1 } else { 2 }
				rest := if request.len > from { request[from..] } else { '' }
				inner := if item.suffix == '' { '.' } else { item.suffix }
				source = resolve(o.base, inner + '/' + rest)
				break
			}
		}
	}
	return o.old_node(source, file)
}

// read_roots reads the options of the setting, or the ones the plugin has in `.babelrc` or the
// package.json of the directory ESLint runs in or of one above.
fn (mut o OtherResolver) read_roots() ! {
	mut value := o.value
	if o.value !is []json2.Any && 'rootPathPrefix' !in o.options && 'rootPathSuffix' !in o.options {
		value = o.babel_options()!
		if value is json2.Null {
			o.no_roots = true
			return
		}
	}
	items := if value is []json2.Any { value } else { [value] }
	for item in items {
		options := object_of(item)
		mut suffix := text_of(options['rootPathSuffix'] or { json2.Any('') })
		suffix = suffix.trim_string_left('/').trim_string_right('/')
		o.roots << RootImport{
			prefix: option_text(options, 'rootPathPrefix', '~')
			suffix: suffix
		}
	}
	if items.len == 0 {
		o.roots << RootImport{
			prefix: '~'
		}
	}
}

// babel_options are the options of babel-plugin-root-import in the configuration of Babel, null when it
// does not name the plugin.
fn (mut o OtherResolver) babel_options() !json2.Any {
	mut at := o.cwd
	for {
		mut config := map[string]json2.Any{}
		mut has := false
		rc := child(at, '.babelrc')
		if o.files.exists(rc) {
			config = read_jsonc(os.read_file(rc)!)!
			has = true
		} else if found := o.files.package_at(child(at, 'package.json')) {
			babel := found.data['babel'] or { json2.Any(json2.null) }
			has = babel is map[string]json2.Any
			config = object_of(babel)
		}
		if has {
			plugins := config['plugins'] or { json2.Any('') }
			for plugin in if plugins is []json2.Any { plugins } else { []json2.Any{} } {
				entry := if plugin is []json2.Any { plugin } else { [plugin] }
				if entry.len > 0
					&& text_of(entry[0]) in ['babel-plugin-root-import', 'root-import'] {
					options := if entry.len > 1 { entry[1] } else { json2.Any(json2.null) }
					// The original goes to that directory.
					o.base = at
					return if is_truthy(options) { options } else { json2.Any([]json2.Any{}) }
				}
			}
			return json2.Any(json2.null)
		}
		at = parent(at) or { return json2.Any([]json2.Any{}) }
	}
	return json2.Any([]json2.Any{})
}

// exports ports eslint-import-resolver-exports 1.0.0-beta.5.
fn (mut o OtherResolver) exports(request string, file string) Resolved {
	if request.starts_with('.') || request.starts_with('/') {
		return Resolved{}
	}
	names := request.split('/')
	mut name := names[0]
	if name.starts_with('@') {
		name += '/' + if names.len > 1 { names[1] } else { 'undefined' }
	}
	mut at := dirname(file)
	for {
		path := join(at, 'node_modules/${name}/package.json')
		if o.files.exists(path) {
			found := o.files.package_at(path) or { return Resolved{} }
			if !found.object {
				return Resolved{}
			}
			target := package_entry(found, request, o.options, true) or { return Resolved{} }
			return answer(if target == '' { '' } else { resolve(dirname(path), target) })
		}
		at = parent(at) or { return Resolved{} }
	}
	return Resolved{}
}

// exports_imports ports eslint-plugin-import-exports-imports-resolver 1.0.1.
fn (mut o OtherResolver) exports_imports(request string, file string) !Resolved {
	mut source := request
	for name, options in object_of(o.options['alias'] or { json2.Any('') }) {
		if !request.contains(name) {
			continue
		}
		if options is string {
			source = options
			break
		}
		if options is map[string]json2.Any {
			if file.contains(js_text(options['fromModuleDirectory'] or { json2.Any('undefined') })) {
				source = js_text(options['alias'] or { json2.Any('undefined') })
				break
			}
		}
	}
	if is_builtin(source) {
		return if is_builtin_module_name(source) { Resolved{} } else { answer(source) }
	}
	path := o.finder.require_resolve(source, dirname(file)) or {
		if source.starts_with('#') {
			if found := o.files.package_at(child(o.cwd, 'package.json')) {
				target := package_import(found, source)
				if target != '' {
					return answer(target)
				}
			}
		}
		if err is BadMain {
			dir := err.dir
			found := o.files.package_at(child(dir, 'package.json')) or { return Resolved{} }
			target := package_entry(found, source, map[string]json2.Any{}, false)!
			if target == '' {
				return error('TypeError [ERR_INVALID_ARG_TYPE]: The "path" argument must be of type string. Received undefined')
			}
			return answer(join(dir, target))
		}
		return Resolved{}
	}
	return answer(path)
}

// package_import ports resolve.imports 1.2.6 without conditions.
fn package_import(found &Package, request string) string {
	imports := object_of(found.data['imports'] or { json2.Any('') })
	if request in ['#', '#/'] {
		return ''
	}
	if target := imports[request] {
		if is_truthy(target) {
			return import_target(target)
		}
	}
	mut keys := imports.keys()
	keys.sort_with_compare(fn (a &string, b &string) int {
		return compare_patterns(*a, *b)
	})
	for key in keys {
		parts := key.split('*')
		suffix := if parts.len > 1 { parts[1] } else { '' }
		if !request.starts_with(parts[0]) {
			continue
		}
		target := import_target(imports[key] or { json2.Any(json2.null) })
		if target != '' {
			kept := if suffix == '' {
				request[parts[0].len..]
			} else {
				request#[parts[0].len..-suffix.len]
			}
			return target.replace('*', kept)
		}
	}
	return ''
}

fn import_target(target json2.Any) string {
	text := text_of(if target is map[string]json2.Any {
		target['default'] or { json2.Any('') }
	} else {
		target
	})
	return if text.starts_with('#') { '' } else { text }
}

// package_entry ports `resolve` of resolve.exports: 2.0.3 when `modern`, 1.1.1 otherwise; '' for a
// package without `exports`.
fn package_entry(found &Package, request string, options map[string]json2.Any, modern bool) !string {
	name := js_text(found.data['name'] or { json2.Any('undefined') })
	exports := found.data['exports'] or { return '' }
	if !is_truthy(exports) {
		return ''
	}
	mut entry := if request == name || request == '.' {
		'.'
	} else if request.starts_with(name + '/') {
		request[name.len + 1..]
	} else {
		request
	}
	if entry != '.' && !entry.starts_with('./') {
		entry = './' + entry
	}
	mut targets := object_of(exports)
	if targets.len == 0 || !targets.keys()[0].starts_with('.') {
		targets = {
			'.': exports
		}
	}
	mut conditions := texts_of(options['conditions'] or { json2.Any([]json2.Any{}) })
	conditions << 'default'
	if !is_truthy(options['unsafe'] or { json2.Any(false) }) {
		conditions << if is_truthy(options['require'] or { json2.Any(false) }) {
			'require'
		} else {
			'import'
		}
		conditions << if is_truthy(options['browser'] or { json2.Any(false) }) {
			'browser'
		} else {
			'node'
		}
	}
	mut target := targets[entry] or { json2.Any(json2.null) }
	mut kept := ''
	if !is_truthy(target) && (!modern || entry !in targets) {
		mut longest := ''
		for key, _ in targets {
			if key.len < longest.len {
				continue
			}
			if key.ends_with('/') && entry.starts_with(key) {
				kept = entry[key.len..]
				longest = key
			} else if key.len > 1 {
				star := key.index_after('*', 1) or { continue }
				matched := match_pattern('^' + key[..star] + '(.*)' + key[star + 1..] +
					if modern { '$' } else { '' }, entry)!
				if matched.groups.len > 0 && matched.groups[0] != '' {
					kept = matched.groups[0]
					longest = key
				}
			}
		}
		target = targets[longest] or { json2.Any(json2.null) }
		if !modern && kept == '' {
			target = json2.Any(json2.null)
		}
	}
	if !is_truthy(target) {
		return error('Missing "${entry}" specifier in "${name}" package')
	}
	path := entry_target(target, conditions)
	if path == '' {
		return error('No known conditions for "${entry}" specifier in "${name}" package')
	}
	if kept == '' {
		return path
	}
	return if path.contains('*') {
		path.replace('*', kept)
	} else if !modern || path.ends_with('/') {
		path + kept
	} else {
		path
	}
}

fn entry_target(target json2.Any, conditions []string) string {
	if target is string {
		return target
	}
	if target is []json2.Any {
		for item in target {
			found := entry_target(item, conditions)
			if found != '' {
				return found
			}
		}
	}
	if target is map[string]json2.Any {
		for condition, value in target {
			if condition in conditions {
				return entry_target(value, conditions)
			}
		}
	}
	return ''
}

const oxc_conditions = ['default', 'types', 'import', 'require', 'node', 'node-addons', 'browser',
	'esm2020', 'es2020', 'es2015']
const oxc_extension_alias = {
	'.js':  ['.ts', '.tsx', '.d.ts', '.js']
	'.jsx': ['.tsx', '.d.ts', '.jsx']
	'.cjs': ['.cts', '.d.cts', '.cjs']
	'.mjs': ['.mts', '.d.mts', '.mjs']
}
const oxc_main_fields = ['types', 'typings', 'fesm2020', 'fesm2015', 'esm2020', 'es2020', 'main',
	'module', 'browser', 'jsnext:main']

// oxc_options are the options of eslint-import-resolver-oxc 0.15.0, without its `bundlerConfig`.
fn oxc_options(values map[string]json2.Any, cwd string, mut files Files) EnhancedOptions {
	mut options := enhanced_options(values)
	options.newer = true
	if 'aliasFields' !in values {
		options.alias_fields = [['browser']]
	}
	if 'conditionNames' !in values {
		options.condition_names = oxc_conditions
	}
	if 'extensionAlias' !in values {
		options.extension_alias = oxc_extension_alias.clone()
	}
	if 'extensions' !in values {
		options.extensions = ts_extensions
	}
	if 'mainFields' !in values {
		options.main_fields = oxc_main_fields
	}
	if 'roots' !in values {
		options.roots = [cwd]
	}
	if !is_truthy(values['tsconfig'] or { json2.Any(json2.null) }) {
		for name in ts_configs {
			if files.exists(resolve(cwd, name)) {
				options.tsconfig = TsconfigOptions{
					config_file: resolve(cwd, name)
					references:  true
				}
				break
			}
		}
	}
	return options
}

// is_program tells whether a resolver with these options runs JavaScript of the project.
fn (mut r Resolver) is_program(kind ResolverKind, entry LegacyEntry) bool {
	match kind {
		.jest {
			name := text_of(entry.options['jestConfigFile'] or { json2.Any('') })
			return name != '' && extname(name) != '.json'
		}
		.jsconfig {
			name := text_of(entry.options['config'] or { json2.Any('') })
			return name != '' && extname(name) != '.json'
		}
		.oxc {
			return 'bundlerConfig' in entry.options
		}
		.module_alias {
			return 'base' !in entry.options && int(kind) !in r.homes
		}
		.root_import {
			// A `.babelrc` that is JSON5 and not JSON with comments.
			mut at := r.cwd
			for {
				rc := child(at, '.babelrc')
				if r.files.exists(rc) {
					read_jsonc(os.read_file(rc) or { '' }) or { return true }
					return false
				}
				at = parent(at) or { return false }
			}
			return false
		}
		else {
			return false
		}
	}
}
