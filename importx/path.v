// What eslint-plugin-import-x 4.20.4 knows of the modules a file names: node:path, the resolvers of
// its settings (the node one and eslint-import-resolver-typescript), the packages of a file and the
// kind of each import. It only reads files when a rule asks it something.
module importx

import os

// is_absolute ports path.isAbsolute.
pub fn is_absolute(path string) bool {
	$if windows {
		return path != '' && (path[0] in [`/`, `\\`] || (path.len > 2 && path[0].is_letter()
			&& path[1] == `:` && path[2] in [`/`, `\\`]))
	}
	return path.starts_with('/')
}

// is_separator: `/` and, on Windows, `\`.
fn is_separator(c u8) bool {
	$if windows {
		return c in [`/`, `\\`]
	}
	return c == `/`
}

// split_names are the names of a path between its separators, without the empty ones.
fn split_names(path string) []string {
	mut out := []string{}
	mut start := 0
	for i := 0; i <= path.len; i++ {
		if i == path.len || is_separator(path[i]) {
			if i > start {
				out << path[start..i]
			}
			start = i + 1
		}
	}
	return out
}

// split_root splits the root of a path (`/`, `C:\`, `\\server\share\`, `C:` or nothing) from the rest.
fn split_root(path string) (string, string) {
	$if windows {
		if path.len > 1 && path[1] == `:` && path[0].is_letter() {
			if path.len > 2 && is_separator(path[2]) {
				return path[..2] + '\\', path[3..]
			}
			return path[..2], path[2..]
		}
		if path.len > 2 && is_separator(path[0]) && is_separator(path[1]) && !is_separator(path[2]) {
			names := split_names(path)
			if names.len > 1 {
				return '\\\\' + names[0] + '\\' + names[1] + '\\', names[2..].join('\\')
			}
		}
	}
	if path != '' && is_separator(path[0]) {
		return os.path_separator, path[1..]
	}
	return '', path
}

// normalize_names takes the `.` and `..` out of a list of names; `rooted`: there is nothing above the
// first one.
fn normalize_names(names []string, rooted bool) []string {
	mut out := []string{}
	for name in names {
		if name == '.' {
			continue
		}
		if name == '..' {
			if out.len > 0 && out[out.len - 1] != '..' {
				out.pop()
				continue
			}
			if rooted {
				continue
			}
		}
		out << name
	}
	return out
}

// resolve ports path.resolve(base, path), where `base` is absolute.
pub fn resolve(base string, path string) string {
	mut root, mut rest := split_root(path)
	$if windows {
		if root == '\\' {
			// A path without a drive is of the drive of the base.
			base_root, _ := split_root(base)
			root = base_root
		} else if root.len == 2 {
			// `C:a`: of the base when it is in that drive.
			base_root, base_rest := split_root(base)
			if base_root[..2].to_lower_ascii() == root.to_lower_ascii() {
				rest = base_rest + '\\' + rest
			}
			root += '\\'
		}
	}
	if root == '' {
		base_root, base_rest := split_root(base)
		root = base_root
		rest = base_rest + os.path_separator + path
	}
	return root + normalize_names(split_names(rest), true).join(os.path_separator)
}

// normalize ports path.normalize.
pub fn normalize(path string) string {
	if path == '' {
		return '.'
	}
	root, rest := split_root(path)
	names := normalize_names(split_names(rest), root != '')
	ends := is_separator(path[path.len - 1])
	if names.len == 0 {
		if root != '' {
			return root
		}
		return if ends { '.' + os.path_separator } else { '.' }
	}
	return root + names.join(os.path_separator) + if ends { os.path_separator } else { '' }
}

// join ports path.join of two paths.
pub fn join(a string, b string) string {
	if a == '' {
		return normalize(b)
	}
	if b == '' {
		return normalize(a)
	}
	return normalize(a + os.path_separator + b)
}

// relative ports path.relative for two absolute paths.
pub fn relative(from string, to string) string {
	from_root, from_rest := split_root(from)
	to_root, to_rest := split_root(to)
	if from_root.to_lower_ascii() != to_root.to_lower_ascii() {
		return to
	}
	a := normalize_names(split_names(from_rest), true)
	b := normalize_names(split_names(to_rest), true)
	mut common := 0
	for common < a.len && common < b.len && same_name(a[common], b[common]) {
		common++
	}
	mut out := []string{len: a.len - common, init: '..'}
	out << b[common..]
	return out.join(os.path_separator)
}

// same_name compares two names as path.relative does.
fn same_name(a string, b string) bool {
	$if windows {
		return a.to_lower_ascii() == b.to_lower_ascii()
	}
	return a == b
}

// dirname ports path.dirname.
pub fn dirname(path string) string {
	root, rest := split_root(path)
	mut end := rest.len
	for end > 0 && is_separator(rest[end - 1]) {
		end--
	}
	for end > 0 && !is_separator(rest[end - 1]) {
		end--
	}
	for end > 0 && is_separator(rest[end - 1]) {
		end--
	}
	if end == 0 {
		return if root == '' { '.' } else { root }
	}
	return root + rest[..end]
}

// basename ports path.basename.
pub fn basename(path string) string {
	names := split_names(path)
	return if names.len == 0 { '' } else { names[names.len - 1] }
}

// extname ports path.extname.
pub fn extname(path string) string {
	name := basename(path)
	dot := name.last_index('.') or { return '' }
	return if dot == 0 || name == '..' { '' } else { name[dot..] }
}

// posix_normalize ports path.posix.normalize.
pub fn posix_normalize(path string) string {
	if path == '' {
		return '.'
	}
	rooted := path.starts_with('/')
	names := normalize_names(path.split('/').filter(it != ''), rooted)
	ends := path.ends_with('/')
	if names.len == 0 {
		return if rooted {
			'/'
		} else if ends {
			'./'
		} else {
			'.'
		}
	}
	return (if rooted { '/' } else { '' }) + names.join('/') + if ends { '/' } else { '' }
}

// posix_dirname ports path.posix.dirname.
pub fn posix_dirname(path string) string {
	trimmed := path.trim_right('/')
	if trimmed == '' {
		return if path == '' { '.' } else { '/' }
	}
	slash := trimmed.last_index('/') or { return '.' }
	up := trimmed[..slash].trim_right('/')
	return if up == '' { '/' } else { up }
}

// posix_basename ports path.posix.basename.
pub fn posix_basename(path string) string {
	return path.trim_right('/').all_after_last('/')
}

// posix_relative ports path.posix.relative; `to` is absolute, and so is `from`, as paths of the system:
// one of Windows (`C:\a`) is a name of the current directory for path.posix, whose path has no drive.
pub fn posix_relative(from string, to string) string {
	mut start := from
	$if windows {
		if !from.starts_with('/') {
			cwd := os.getwd().replace('\\', '/')
			start = cwd[cwd.index('/') or { 0 }..] + '/' + from
		}
	}
	a := normalize_names(start.split('/').filter(it != ''), true)
	b := normalize_names(to.split('/').filter(it != ''), true)
	mut common := 0
	for common < a.len && common < b.len && a[common] == b[common] {
		common++
	}
	mut out := []string{len: a.len - common, init: '..'}
	out << b[common..]
	return out.join('/')
}
