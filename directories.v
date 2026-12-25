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
const only_typescript = 'veslint only reads TypeScript (.ts, .mts, .cts, .tsx), and Vue and Svelte files with TypeScript scripts (.vue, .svelte); with --rule or --config, also CSS (.css, and any other file whose language in the configuration is the one of @eslint/css)'

// DirectoryFiles is what veslint finds under a directory.
struct DirectoryFiles {
mut:
	files  []string     // the TypeScript files, sorted
	others []OtherFiles // the rest of them, in no order
}

// OtherFiles are the files of a directory that veslint lints only where a configuration says that they
// are CSS (css_files.v), by their names: there may be many, of no use, and their paths are made for the
// ones that are looked at.
struct OtherFiles {
	root  string // the directory of the command line it is under, as it was given
	dir   string // as the run writes it
	names []string
	// The closest directory from this one up to `root` that has an eslint.config.*; '' for none.
	config string
}

// FilePath is a file as the run writes it and its absolute path, with the directory of the command line
// that brought it.
struct FilePath {
	path string
	abs  string
	root string
}

// matching are the files whose name ends with one of `ends`.
fn (o &OtherFiles) matching(ends []string) []FilePath {
	mut out := []FilePath{}
	mut prefix := '' // the absolute path of the directory and a separator
	for name in o.names {
		if !ends.any(name.ends_with(it)) {
			continue
		}
		if prefix == '' {
			prefix = directory_prefix(o.dir)
		}
		out << FilePath{
			path: if o.dir == '.' { name } else { os.join_path(o.dir, name) }
			abs:  prefix + name
			root: o.root
		}
	}
	return out
}

// css_files are the .css files among `others`.
fn css_files(others []OtherFiles) []FilePath {
	mut out := []FilePath{}
	for group in others {
		if group.names.any(rules.is_css_path(it)) {
			out << group.matching([''])
		}
	}
	return out.filter(rules.is_css_path(it.path))
}

// directory_files lists the TypeScript files under `dir`, each as `dir` joined to its path inside it
// (`.` is left out: `veslint .` prints `src/a.ts`), and the names of the others. The directories
// ESLint never enters by default (`node_modules` and `.git`, its default ignores) are not entered, and
// neither are symbolic links to directories, which could make a cycle.
fn directory_files(dir string) DirectoryFiles {
	mut out := DirectoryFiles{}
	mut pending := [OtherFiles{
		root: dir
		dir:  dir
	}]
	for pending.len > 0 {
		current := pending.pop()
		entries := os.ls(current.dir) or { continue }
		mut names := []string{}
		config := if entries.any(it in flat_config_names) { current.dir } else { current.config }
		for name in entries {
			path := if current.dir == '.' { name } else { os.join_path(current.dir, name) }
			if os.is_dir(path) {
				if name !in ['node_modules', '.git'] && !os.is_link(path) {
					pending << OtherFiles{
						root:   dir
						dir:    path
						config: config
					}
				}
				continue
			}
			if is_typescript_path(name) {
				out.files << path
			} else {
				names << name
			}
		}
		if names.len > 0 {
			out.others << OtherFiles{
				...current
				names:  names
				config: config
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
// `files[start..end]` of the run.
struct FoundDirectory {
	dir   string
	start int
	end   int
}

// with_others is `files`, the ones of the run, with `others`, files of the directories that are linted in
// another language, each in its place among those of its directory.
fn with_others(files []string, found []FoundDirectory, others []FilePath, mut from_dir map[string]string) []string {
	if others.len == 0 {
		return files
	}
	mut out := []string{cap: files.len + others.len}
	mut at := 0
	// One given by name too is there already.
	mut named := map[string]bool{}
	for file in files {
		abs := os.abs_path(file)
		if abs !in from_dir {
			named[abs] = true
		}
	}
	for directory in found {
		out << files[at..directory.start]
		mut inside := files[directory.start..directory.end].clone()
		for file in others {
			if file.root == directory.dir && file.abs !in from_dir && file.abs !in named {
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

// apart is a path (of no file) next to each configuration that is the closest one of some of `others` and
// of none of `files` (absolute paths): nothing else makes ESLint load it. They are in order.
fn (mut f FlatConfigs) apart(files []string, others []OtherFiles) []string {
	if others.len == 0 {
		return []string{}
	}
	mut found := map[string]bool{}
	for file in files {
		found[f.closest(os.dir(file))] = true
	}
	mut asked := map[string]bool{}
	mut apart := []string{}
	for group in others {
		// Only a directory with a configuration may have another than the one it is in.
		at := if group.config == '' { group.root } else { group.config }
		if at in asked {
			continue
		}
		asked[at] = true
		config := f.closest(os.abs_path(at))
		if config != '' && config !in found {
			found[config] = true
			apart << directory_prefix(at) + 'file'
		}
	}
	apart.sort()
	return apart
}
