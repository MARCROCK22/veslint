module main

import os
import rules
import tsgo

// Directories on the command line (`veslint .`, `veslint src`): veslint lists the TypeScript, Vue
// and Svelte files under each one as ESLint walks a directory, and ESLint's configuration then drops the
// ones it does not lint (see parse_args). It also lists the ones a configuration may lint in another
// language (css_files.v).

// typescript_extensions are the extensions of the files a directory brings: TypeScript, and Vue
// single-file components and Svelte components, whose TypeScript scripts are linted (vue_files.v,
// svelte_files.v).
const typescript_extensions = ['.ts', '.mts', '.cts', '.tsx', '.vue', '.svelte']

// is_typescript_path tells whether veslint lints a file of that name: a JavaScript file or any
// other is rejected when given by name. A .vue or .svelte file whose script is JavaScript is
// skipped later, with a warning (vue_files.v, svelte_files.v).
fn is_typescript_path(path string) bool {
	return os.file_ext(path).to_lower() in typescript_extensions
}

// only_typescript is the error for a file veslint does not read.
const only_typescript = 'veslint only reads TypeScript (.ts, .mts, .cts, .tsx), and Vue and Svelte files with TypeScript scripts (.vue, .svelte); with --rule or --config, also CSS (.css)'

// DirectoryFiles is what veslint finds under a directory.
struct DirectoryFiles {
mut:
	files []string // the TypeScript files, sorted
	// The files that ESLint lints only in another language (other_language_extensions), in no order.
	others []FilePath
}

// FilePath is a file as the run writes it and its absolute path.
struct FilePath {
	path string
	abs  string
}

// directory_files lists the TypeScript files under `dir`, and the ones in other languages, each as
// `dir` joined to its path inside it (`.` is left out: `veslint .` prints `src/a.ts`). The directories
// ESLint never enters by default (`node_modules` and `.git`, its default ignores) are not entered, and
// neither are symbolic links to directories, which could make a cycle. The absolute paths of the files
// in other languages, which may be many and of no use, come from the one of their directory.
fn directory_files(dir string) DirectoryFiles {
	mut out := DirectoryFiles{}
	mut pending := [dir]
	for pending.len > 0 {
		current := pending.pop()
		entries := os.ls(current) or { continue }
		mut prefix := '' // the absolute path of `current` and a separator
		for name in entries {
			path := if current == '.' { name } else { os.join_path(current, name) }
			if os.is_dir(path) {
				if name !in ['node_modules', '.git'] && !os.is_link(path) {
					pending << path
				}
				continue
			}
			extension := os.file_ext(name).to_lower()
			if extension in typescript_extensions {
				out.files << path
			} else if extension in other_language_extensions {
				if prefix == '' {
					prefix = directory_prefix(current)
				}
				out.others << FilePath{path, prefix + name}
			}
		}
	}
	out.files.sort()
	return out
}

// directory_prefix is what the absolute paths of the files under `dir` start with.
fn directory_prefix(dir string) string {
	abs := os.abs_path(dir)
	return if abs.ends_with(os.path_separator) { abs } else { abs + os.path_separator }
}

// is_inside tells whether a file is under a directory.
fn is_inside(file string, dir string) bool {
	return os.abs_path(file).starts_with(directory_prefix(dir))
}

// FoundDirectory is a directory of the command line: the TypeScript files it brought are
// `files[start..end]` of the run, and `others` the ones that a configuration may lint in another
// language.
struct FoundDirectory {
	dir    string
	start  int
	end    int
	others []FilePath
}

// has_any tells whether one of `others` is in `paths` (absolute paths).
fn (d &FoundDirectory) has_any(paths map[string]bool) bool {
	return d.others.any(it.abs in paths)
}

// with_others is `files`, the ones of the run, with the ones of `others` whose absolute path is in
// `kept`, each in its place among those of its directory.
fn with_others(files []string, found []FoundDirectory, kept map[string]bool, mut from_dir map[string]string) []string {
	if kept.len == 0 {
		return files
	}
	mut out := []string{cap: files.len + kept.len}
	mut at := 0
	for directory in found {
		out << files[at..directory.start]
		mut inside := files[directory.start..directory.end].clone()
		for file in directory.others {
			if file.abs in kept {
				inside << file.path
				from_dir[file.abs] = directory.dir
			}
		}
		inside.sort()
		out << inside
		at = directory.end
	}
	out << files[at..]
	return out
}

// flat_config_names are the configuration files ESLint 10 looks for, in its order
// (FLAT_CONFIG_FILENAMES of lib/config/config-loader.js).
const flat_config_names = ['eslint.config.js', 'eslint.config.mjs', 'eslint.config.cjs',
	'eslint.config.ts', 'eslint.config.mts', 'eslint.config.cts']

// find_flat_config is the closest ESLint configuration file from the directory `from` up, as
// ESLint looks for one; none if there is none.
fn find_flat_config(from string) ?string {
	mut configs := FlatConfigs{}
	config := configs.closest(os.abs_path(from))
	if config == '' {
		return none
	}
	return config
}

// FlatConfigs finds the closest configurations of many directories, and looks at each directory once.
struct FlatConfigs {
mut:
	found map[string]string
}

// closest is the closest configuration from a directory (its absolute path) up; '' if there is none.
fn (mut f FlatConfigs) closest(dir string) string {
	if config := f.found[dir] {
		return config
	}
	mut config := ''
	for name in flat_config_names {
		path := os.join_path(dir, name)
		if os.is_file(path) {
			config = path
			break
		}
	}
	if config == '' {
		parent := tsgo.parent_dir(dir)
		if parent != dir && parent != '' {
			config = f.closest(parent)
		}
	}
	f.found[dir] = config
	return config
}

// css_apart are the .css files among `others` whose closest configuration is not that of any of
// `files` (absolute paths), sorted.
fn (mut f FlatConfigs) css_apart(files []string, others []string) []string {
	mut found := map[string]bool{}
	for file in files {
		found[f.closest(os.dir(file))] = true
	}
	mut apart := []string{}
	for file in others {
		if rules.is_css_path(file) && f.closest(os.dir(file)) !in found {
			apart << file
		}
	}
	apart.sort()
	return apart
}
