module importx

import os
import json2

// Kind is what a path is.
enum Kind as u8 {
	missing
	file
	dir
}

// Package is a package.json: its path, the directory it is in and its values.
@[heap]
pub struct Package {
pub:
	path string
	dir  string
	// data is the object of the file, empty for another value (object is false); valid is false when it is
	// not JSON, and bom tells of a BOM, which only some readers take.
	data   map[string]json2.Any
	object bool
	valid  bool
	bom    bool
}

// name is the `name` of the package, '' when it has no string there.
pub fn (p &Package) name() string {
	return text_of(p.data['name'] or { return '' })
}

// Files remembers what the resolvers ask of the file system: the kind of each path, the real paths and
// the package.json files. The files do not change while veslint lints; a server calls forget before
// each lint.
@[heap]
pub struct Files {
mut:
	kinds    map[string]Kind
	reals    map[string]string
	packages map[string]?&Package
}

// forget drops what was read.
pub fn (mut f Files) forget() {
	f.kinds.clear()
	f.reals.clear()
	f.packages.clear()
}

// kind is what `path` is, symbolic links followed.
fn (mut f Files) kind(path string) Kind {
	if known := f.kinds[path] {
		return known
	}
	mut kind := Kind.missing
	if stat := os.stat(path) {
		kind = match stat.get_filetype() {
			.directory { Kind.dir }
			.regular, .fifo { Kind.file }
			else { Kind.missing }
		}
	}
	f.kinds[path] = kind
	return kind
}

// is_file tells whether there is a file at `path`.
pub fn (mut f Files) is_file(path string) bool {
	return f.kind(path) == .file
}

// is_dir tells whether there is a directory at `path`.
pub fn (mut f Files) is_dir(path string) bool {
	return f.kind(path) == .dir
}

// exists tells whether there is something at `path`.
pub fn (mut f Files) exists(path string) bool {
	return f.kind(path) != .missing
}

// real_path is fs.realpathSync of a path, and the path itself when it does not exist.
pub fn (mut f Files) real_path(path string) string {
	if known := f.reals[path] {
		return known
	}
	real := if os.exists(path) { os.real_path(path) } else { path }
	f.reals[path] = real
	return real
}

// package_at is the package.json at the path `file`.
pub fn (mut f Files) package_at(file string) ?&Package {
	if file in f.packages {
		return f.packages[file] or { none }
	}
	mut found := ?&Package(none)
	if f.is_file(file) {
		text := os.read_file(file) or { '' }
		mut data := map[string]json2.Any{}
		mut object := false
		mut valid := false
		// json2 takes an empty text as an empty object.
		if text.trim_space() != '' {
			if value := json2.decode[json2.Any](text.trim_string_left('\xef\xbb\xbf')) {
				valid = true
				if value is map[string]json2.Any {
					data = value.clone()
					object = true
				}
			}
		}
		found = &Package{
			path:   file
			dir:    dirname(file)
			data:   data
			object: object
			valid:  valid
			bom:    text.starts_with('\xef\xbb\xbf')
		}
	}
	f.packages[file] = found
	return found
}

// closest_package is the first package.json of a directory or of one above it.
pub fn (mut f Files) closest_package(dir string) ?&Package {
	mut at := dir
	for {
		if found := f.package_at(child(at, 'package.json')) {
			return found
		}
		up := parent(at) or { return none }
		at = up
	}
	return none
}

// parent is the directory a path is in; none for the root.
fn parent(path string) ?string {
	up := dirname(path)
	return if up == path || up == '.' { none } else { up }
}

// child is the path of `name` in the directory `dir`, not normalized.
fn child(dir string, name string) string {
	return if dir != '' && is_separator(dir[dir.len - 1]) {
		dir + name
	} else {
		dir + os.path_separator + name
	}
}

// text_of is a value that is a string, '' otherwise.
fn text_of(value json2.Any) string {
	return if value is string { value } else { '' }
}

// texts_of are the strings of a value: itself, or the ones of a list.
fn texts_of(value json2.Any) []string {
	return match value {
		string { [value] }
		[]json2.Any { value.filter(it is string).map(it as string) }
		else { []string{} }
	}
}
