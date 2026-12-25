module importx

import json2

// The kind of an import (src/utils/import-type.ts), the package of a file (package-path.ts) and the
// files whose exports are read (ignore.ts).

// ImportKind is what importType answers.
pub enum ImportKind as u8 {
	unknown
	internal
	absolute
	builtin
	parent
	index
	sibling
	external
}

// is_word_start ports /^\w/, isModule.
fn is_word_start(name string) bool {
	return name != '' && (name[0].is_alnum() || name[0] == `_`)
}

// is_scoped ports /^@[^/]+\/?[^/]+/: the name has a scope and something after it, or two characters.
pub fn is_scoped(name string) bool {
	if !name.starts_with('@') {
		return false
	}
	scope := name[1..].all_before('/')
	units := utf16_length(scope)
	if units > 1 {
		return true
	}
	rest := name[1 + scope.len..]
	return units == 1 && rest.len > 1 && rest[1] != `/`
}

// is_scoped_main ports /^@[^/]+\/?[^/]+$/.
pub fn is_scoped_main(name string) bool {
	return is_scoped(name) && name.count('/') <= 1 && !name.ends_with('/')
}

fn utf16_length(text string) int {
	mut length := 0
	for r in text.runes() {
		length += if r > 0xffff { 2 } else { 1 }
	}
	return length
}

// is_module_main ports /^\w((?!\/).)*$/.
pub fn is_module_main(name string) bool {
	return is_word_start(name) && !name.contains_any('/\n\r') && !name.contains(' ')
		&& !name.contains(' ')
}

// is_external_looking ports isExternalLookingName.
pub fn is_external_looking(name string) bool {
	return is_word_start(name) || is_scoped(name)
}

// base_module is the name of the package of a module.
fn base_module(name string) string {
	parts := name.split('/')
	if is_scoped(name) {
		return parts[0] + '/' + if parts.len > 1 { parts[1] } else { 'undefined' }
	}
	return parts[0]
}

// is_builtin_module ports isBuiltIn: a module of node or of import-x/core-modules; `path` is where it was
// found.
pub fn (r &Resolver) is_builtin_module(name string, path string) bool {
	if path != '' || name == '' {
		return false
	}
	base := base_module(name)
	return is_builtin(base) || base in r.core_modules
}

// matches_internal ports isInternalRegexMatch.
fn (r &Resolver) matches_internal(name string) bool {
	if pattern := r.internal {
		return pattern.test(utf16_units(name)) or { false }
	}
	return false
}

fn utf16_units(text string) []u16 {
	mut out := []u16{cap: text.len}
	for r in text.runes() {
		if r > 0xffff {
			out << u16(0xd800 + ((u32(r) - 0x10000) >> 10))
			out << u16(0xdc00 + ((u32(r) - 0x10000) & 0x3ff))
		} else {
			out << u16(r)
		}
	}
	return out
}

// is_outside tells whether path.relative(dir, path) starts with `..`.
fn is_outside(dir string, path string) bool {
	return relative(dir, path).starts_with('..')
}

// package_path ports getContextPackagePath.
pub fn (mut r Resolver) package_path(file string) string {
	return r.package_directory(file) or { r.cwd }
}

// package_path_for ports getContextPackagePathFor: the real path of the package when only that one has
// `path`.
pub fn (mut r Resolver) package_path_for(file string, path string) string {
	own := r.package_path(file)
	if !is_outside(own, path) {
		return own
	}
	real := r.real_packages[own] or {
		manifest := join(own, 'package.json')
		made := if r.files.exists(manifest) {
			dirname(r.files.real_path(manifest))
		} else {
			r.files.real_path(own)
		}
		r.real_packages[own] = made
		made
	}
	return if is_outside(real, path) { own } else { real }
}

// filename_for ports getContextFilenameFor.
pub fn (mut r Resolver) filename_for(file string, path string) string {
	if r.package_path_for(file, path) == r.package_path(file) {
		return file
	}
	return if r.files.exists(file) {
		r.files.real_path(file)
	} else {
		join(r.files.real_path(dirname(file)), basename(file))
	}
}

// named_package is the closest package.json above a file that has a name; none when the one before it is
// not JSON (findNamedPackage of no-relative-packages, and getFilePackageName).
pub fn (mut r Resolver) named_package(file string) ?&Package {
	mut at := file
	for {
		found := r.manifest(at)?
		if found.name() != '' {
			return found
		}
		up := dirname(found.dir)
		if up == found.dir {
			return none
		}
		at = up
	}
	return none
}

// manifest ports readPkgUp: the closest package.json above a file, none when it is not JSON.
pub fn (mut r Resolver) manifest(file string) ?&Package {
	dir := r.package_directory(file)?
	found := r.files.package_at(child(dir, 'package.json'))?
	return if found.valid { found } else { none }
}

// own_manifest is the closest package.json above a file as JSON.parse reads it, which takes no BOM.
pub fn (mut r Resolver) own_manifest(file string) ?&Package {
	dir := r.package_directory(file)?
	return r.strict_package(child(dir, 'package.json'))
}

// strict_package is the package.json at a path, none when JSON.parse does not read it.
pub fn (mut r Resolver) strict_package(path string) ?&Package {
	found := r.files.package_at(path)?
	return if found.valid && !found.bom { found } else { none }
}

// package_name ports getFilePackageName.
pub fn (mut r Resolver) package_name(file string) string {
	found := r.named_package(file) or { return '' }
	return found.name()
}

// is_external_path ports isExternalPath. A resolver may answer with a name (`node:fs`), which is a path of
// the directory ESLint runs in for path.relative.
fn (mut r Resolver) is_external_path(path string, file string) bool {
	if path == '' {
		return false
	}
	at := resolve(r.cwd, path)
	own := r.package_path_for(file, at)
	if is_outside(own, at) {
		return true
	}
	return r.folders.any(!is_outside(resolve(own, it), at))
}

// is_internal_path ports isInternalPath.
fn (mut r Resolver) is_internal_path(path string, file string) bool {
	if path == '' {
		return false
	}
	at := resolve(r.cwd, path)
	return !relative(r.package_path_for(file, at), at).starts_with('../')
}

// kind ports typeTest: the kind of the module `name` of `file`, which is at `path` ('' for one of node or
// one that was not found).
pub fn (mut r Resolver) kind(name string, file string, path string) ImportKind {
	if r.matches_internal(name) {
		return .internal
	}
	if is_absolute(name) {
		return .absolute
	}
	if r.is_builtin_module(name, path) {
		return .builtin
	}
	if name == '..' || name.starts_with('../') || name.starts_with('..\\') {
		return .parent
	}
	if name in ['.', './', './index', './index.js'] {
		return .index
	}
	if name.starts_with('./') || name.starts_with('.\\') {
		return .sibling
	}
	if r.is_external_path(path, file) {
		return .external
	}
	if r.is_internal_path(path, file) {
		return .internal
	}
	return if is_external_looking(name) { .external } else { .unknown }
}

// is_external_module ports isExternalModule.
pub fn (mut r Resolver) is_external_module(name string, path string, file string) bool {
	return is_external_looking(name) && r.kind(name, file, path) == .external
}

// is_external_main ports isExternalModuleMain.
pub fn (mut r Resolver) is_external_main(name string, path string, file string) bool {
	return is_module_main(name) && r.kind(name, file, path) == .external
}

// file_extensions ports getFileExtensions: the files whose exports the rules read.
fn file_extensions(settings map[string]json2.Any) []string {
	mut out := list_or(settings, 'import-x/extensions', ['.js', '.mjs', '.cjs']).clone()
	if parsers := settings['import-x/parsers'] {
		if parsers is map[string]json2.Any {
			for _, list in parsers {
				out << texts_of(list)
			}
		}
	}
	if parsers := settings['import-x/parsers-next'] {
		if parsers is []json2.Any {
			for parser in parsers {
				if parser is map[string]json2.Any {
					for extension in texts_of(parser['extensions'] or { json2.Any('') }) {
						out << if extension.starts_with('.') { extension } else { '.' + extension }
					}
				}
			}
		}
	}
	return out
}

// extensions are the ones of the files whose exports the rules read.
pub fn (r &Resolver) extensions() []string {
	return r.valid
}

// has_valid_extension ports hasValidExtension.
pub fn (r &Resolver) has_valid_extension(path string) bool {
	return extname(path) in r.valid
}

// ignores ports ignore: a file whose exports the rules do not read.
pub fn (r &Resolver) ignores(path string, any_extension bool) bool {
	if !any_extension && !r.has_valid_extension(path) {
		return true
	}
	if r.ignored.len == 0 {
		return false
	}
	units := utf16_units(path)
	return r.ignored.any(it.test(units) or { false })
}
