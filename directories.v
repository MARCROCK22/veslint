module main

import os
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
	files []string // sorted
	// The ones among them that ESLint lints only in another language (other_language_extensions), and
	// how many are not.
	others     map[string]bool
	typescript int
}

// directory_files lists the TypeScript files under `dir`, and the ones in other languages, each as
// `dir` joined to its path inside it (`.` is left out: `veslint .` prints `src/a.ts`). The directories
// ESLint never enters by default (`node_modules` and `.git`, its default ignores) are not entered, and
// neither are symbolic links to directories, which could make a cycle.
fn directory_files(dir string) DirectoryFiles {
	mut out := DirectoryFiles{}
	mut pending := [dir]
	for pending.len > 0 {
		current := pending.pop()
		entries := os.ls(current) or { continue }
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
				out.typescript++
			} else if extension in other_language_extensions {
				out.files << path
				out.others[path] = true
			}
		}
	}
	out.files.sort()
	return out
}

// flat_config_names are the configuration files ESLint 10 looks for, in its order
// (FLAT_CONFIG_FILENAMES of lib/config/config-loader.js).
const flat_config_names = ['eslint.config.js', 'eslint.config.mjs', 'eslint.config.cjs',
	'eslint.config.ts', 'eslint.config.mts', 'eslint.config.cts']

// find_flat_config is the closest ESLint configuration file from the directory `from` up, as
// ESLint looks for one; none if there is none.
fn find_flat_config(from string) ?string {
	mut dir := os.abs_path(from)
	for {
		for name in flat_config_names {
			path := os.join_path(dir, name)
			if os.is_file(path) {
				return path
			}
		}
		parent := tsgo.parent_dir(dir)
		if parent == dir || parent == '' {
			return none
		}
		dir = parent
	}
	return none
}
