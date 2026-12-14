module importx

import globs
import os

// Port of src/utils/list-files-with-node-fs.ts: the files the options of no-unused-modules name.

// list_files gives the files of some paths and patterns, from the directory ESLint runs in: an error for
// the first one without any.
fn list_files(sources []string, extensions []string, cwd string) ![]string {
	wanted := extensions.map(if it.starts_with('.') { it } else { '.' + it })
	mut out := []string{}
	for entry in sources {
		mut pattern := entry
		$if windows {
			pattern = entry.replace('\\', '/')
		}
		mut known, mut found := add_literal(resolve(cwd, pattern), wanted, mut out)
		if !known && globs.is_glob(pattern) {
			for expanded in globs.brace_expand(pattern) {
				mut any := false
				known, any = add_literal(resolve(cwd, expanded), wanted, mut out)
				if !known {
					any = add_matches(resolve(cwd, expanded), wanted, mut out)!
				}
				found = found || any
			}
		}
		if !found {
			return error('No files matching the pattern "${entry}" were found.')
		}
	}
	return out
}

// add_literal adds a file, or the ones of a directory: whether the path exists, and whether it counts as
// found.
fn add_literal(path string, extensions []string, mut out []string) (bool, bool) {
	if os.is_dir(path) {
		before := out.len
		walk(path, extensions, true, mut out)
		return true, out.len > before
	}
	if !os.exists(path) {
		return false, false
	}
	if os.is_file(path) && extname(path) in extensions {
		out << path
	}
	return true, true
}

fn add_matches(pattern string, extensions []string, mut out []string) !bool {
	matcher := globs.new_minimatch(pattern.replace('\\', '/'), globs.MinimatchOptions{
		dot:        true
		match_base: true
	})!
	base, recursive := matcher.walk_start()
	mut files := []string{}
	walk(base, extensions, recursive, mut files)
	before := out.len
	for file in files {
		if matcher.matches(file.replace('\\', '/')) {
			out << file
		}
	}
	return out.len > before
}

// walk adds the files of a directory with one of the extensions, but not the hidden ones nor packages.
fn walk(dir string, extensions []string, recursive bool, mut out []string) {
	mut names := os.ls(dir) or { return }
	names.sort()
	for name in names {
		if name.starts_with('.') || name == 'node_modules' {
			continue
		}
		path := join(dir, name)
		if os.is_dir(path) {
			if recursive {
				walk(path, extensions, recursive, mut out)
			}
		} else if extname(path) in extensions && os.is_file(path) {
			out << path
		}
	}
}
