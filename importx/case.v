module importx

import os

// fileExistsWithCaseSync of the plugin (src/utils/resolve.ts), for no-unresolved where the names of the
// files have no case.

// case_sensitive ports CASE_SENSITIVE_FS: whether a name in another case is another file.
pub fn case_sensitive(dir string) bool {
	$if linux {
		return true
	}
	other := dir.to_upper()
	return !os.exists(if other == dir { dir.to_lower() } else { other })
}

// exists_with_case tells whether the names of a path are the ones of the file system, up to the directory
// ESLint runs in (not with `strict`).
pub fn exists_with_case(path string, cwd string, strict bool) bool {
	return same_case(path, cwd, strict, true)
}

fn same_case(path string, cwd string, strict bool, leaf bool) bool {
	if path == '' || (!strict && path.to_lower() == cwd.to_lower()) {
		return true
	}
	dir := dirname(path)
	if dir == '.' || dir == path {
		return true
	}
	names := os.ls(dir) or { return true }
	name := basename(path)
	if name in names {
		return same_case(dir, cwd, strict, false)
	}
	if names.any(it.to_lower() == name.to_lower()) {
		return false
	}
	if !leaf {
		return true
	}
	mut at := path.last_index('?') or { -1 }
	hash := path.last_index('#') or { -1 }
	if hash > at {
		at = hash
	}
	return at > 0 && same_case(path[..at], cwd, strict, true)
}
