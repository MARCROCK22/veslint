module main

import globs
import json2
import os
import rules

// The JSON configurations veslint reads by itself: an object with a `rules` section (what
// `eslint --print-config` prints is one), its `ignores`, and `overrides`, the sections for some files.

// json_ignored_note is the message for a file the `ignores` of a JSON configuration ignores: ESLint's,
// without the options of its command line.
const json_ignored_note = 'File ignored because of a matching ignore pattern.'

// JsonOverride is an element of `overrides`, an object of an eslint.config.* in JSON: its sections
// are for the files that `files` matches and its `ignores` does not.
struct JsonOverride {
	files   []globs.Files // any of them; none: every file
	named   []globs.Files // the ones of them that are not for every file (`**/*`)
	ignores globs.Ignores
	config  map[string]json2.Any
}

// json_configuration is the configuration of the files of the run in a JSON with a `rules` section:
// its sections, with those of each element of `overrides` that is for the file merged over them in
// order, as ESLint merges the objects of its configuration. A .css file has the configuration only when
// it turns on rules that are for CSS alone there, or has their language (json_css_plugin), and any other
// file is CSS where it has that language; `others` are files of directories, looked at when some section is
// for CSS: the .css ones, and the rest where an element of `overrides` for their names (not one for every
// file) gives it to them.
fn json_configuration(root json2.Any, path string, files []string, others []OtherFiles) !LoadedConfig {
	load_config(path)!
	object := root.as_map()
	mut ignores := globs.new_ignores(json_patterns(object, 'ignores', path)!) or {
		return error('${path}: `ignores`: ${err.msg()}')
	}
	overrides := json_overrides(object, path)!
	base_dir := os.dir(os.abs_path(path))
	mut configs := [json_config_entry(object, path)!]
	// The configuration of the files that the same elements of `overrides` are for; the one of the
	// .css files among them has a name of its own, and -1 is that there is none for them.
	mut merged := {
		'': 0
	}
	mut file_config := map[string]int{}
	mut file_notes := map[string]string{}
	mut unlinted := Unlinted{}
	mut all := files.map(FilePath{ path: it, abs: os.abs_path(it) })
	by_language := json_has_css_language(object) || overrides.any(json_has_css_language(it.config))
	if by_language || json_css_plugin(object) != ''
		|| overrides.any(json_css_plugin(it.config) != '') {
		mut listed := []FilePath{}
		if by_language {
			for group in others {
				listed << group.matching([''])
			}
		} else {
			listed = css_files(others)
		}
		mut named := map[string]bool{}
		for file in all {
			named[file.abs] = true
		}
		listed = listed.filter(it.abs !in named)
		listed.sort(a.path < b.path)
		all << listed
	}
	mut found := []FilePath{}
	for position, given in all {
		file, abs := given.path, given.abs
		mut css := rules.is_css_path(file)
		mut own := false // some element of `overrides` is for its name
		mut indexes := []string{}
		// A file outside the directory of the JSON has no path its patterns could match.
		if relative := relative_to(base_dir, abs) {
			if ignores.ignores(relative) {
				if position < files.len {
					file_notes[abs] = json_ignored_note
				}
				continue
			}
			for i, override in overrides {
				if override.is_for(relative) {
					indexes << i.str()
					own = own || override.named.any(it.matches(relative))
				}
			}
		}
		if by_language && !css {
			// The last one that says the language decides; the one of the JSON itself is not for the
			// TypeScript files.
			mut language := if is_typescript_path(file) {
				json2.Any('')
			} else {
				object['language'] or { json2.Any('') }
			}
			for index in indexes {
				language = overrides[index.int()].config['language'] or { language }
			}
			css = language.str().ends_with('/css')
		}
		if !css && !is_typescript_path(file) {
			if position < files.len {
				return error('${file}: ${only_typescript}')
			}
			continue
		}
		if position >= files.len && !own && !rules.is_css_path(file) {
			continue
		}
		key := (if css { 'css ' } else { '' }) + indexes.join(',')
		if key !in merged {
			mut config := object.clone()
			for index in indexes {
				config = merge_configs(config, overrides[index.int()].config)
			}
			plugin := if css { json_css_plugin(config) } else { '' }
			if css && plugin == '' {
				merged[key] = -1
			} else {
				merged[key] = configs.len
				entry := if css {
					css_config_entry(config, path, plugin, false)!
				} else {
					json_config_entry(config, path)!
				}
				configs << entry
			}
		}
		index := merged[key]
		if index < 0 {
			if position < files.len {
				file_notes[abs] = no_configuration_note
			}
		} else if configs[index].css_problem != '' {
			unlinted.add_syntax(given, configs[index].css_problem)
		} else {
			file_config[abs] = index
			if position >= files.len {
				found << given
			}
		}
	}
	if configs.all(it.setup.rules.len == 0) {
		// The rules of the other files: there are rules, though these files have no problems.
		for override in overrides {
			configs << json_config_entry(merge_configs(object, override.config), path)!
		}
	}
	default_project := share_project_service(mut configs, all.map(it.abs), file_config)
	return LoadedConfig{
		configs:         configs
		file_config:     file_config
		file_notes:      file_notes
		default_project: default_project
		others:          found
		unlinted:        unlinted.files
		notices:         unlinted.notices
		warning:         unread_sections_warning(path, object)
	}
}

// json_has_css_language: the sections give files the language of @eslint/css.
fn json_has_css_language(config map[string]json2.Any) bool {
	language := config['language'] or { return false }
	return language.str().ends_with('/css')
}

fn (o &JsonOverride) is_for(relative string) bool {
	return (o.files.len == 0 || o.files.any(it.matches(relative))) && !o.ignores.matches(relative)
}

// json_config_entry is the configuration its sections give. No ESLint reads such a file: its sections
// count as those of a configuration object do in ESLint, whose `--print-config` prints them normalized.
// The value of each rule is normalized the same way (a number for the severity, and the options over
// the default ones of the rule, which veslint has for the rules of ESLint and of typescript-eslint):
// what a configuration comment is compared with.
fn json_config_entry(config map[string]json2.Any, path string) !ConfigEntry {
	if language := config['language'] {
		if language.str().ends_with('/css') {
			// It is for .css files alone (css_config_entry).
			return ConfigEntry{}
		}
	}
	linter := (config['linterOptions'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	// A copy: `config` keeps the rules that are for .css files alone (css_config_entry).
	mut section := (config['rules'] or { json2.Any(map[string]json2.Any{}) }).as_map().clone()
	for key in section.keys().filter(rules.uncss_is_only_rule(it)) {
		section.delete(key)
	}
	mut all_rules := map[string]json2.Any{}
	for key, value in section {
		id, normalized := rules.normalized_rule_config(key, value)
		// A ported rule under its bare name, unless it is there with the prefix too.
		if id == key || id !in section {
			all_rules[id] = normalized
		}
	}
	// The output of `eslint --print-config` lists the plugins of the configuration, each as its
	// namespace, or as `namespace:name@version`.
	mut plugins := []string{}
	if listed := config['plugins'] {
		if listed is []json2.Any {
			plugins = listed.map(it.str().all_before(':'))
		}
	}
	// veslint gets the types of such a configuration as the project service does.
	typing := type_options(config, os.getwd(), .implicit)
	return ConfigEntry{
		setup:                 rule_setup(section, path)!
		types:                 typing.types
		tsconfig_root:         typing.root
		allow_default_project: typing.allow_default_project
		default_project:       typing.default_project
		default_project_limit: typing.default_project_limit
		language:              language_options(config)
		plugins:               plugins
		project_programs:      uses_project_programs(config)
		service_program_root:  single_run_program_root(config, os.getwd())
		service_problem:       typing.problem
		projects:              named_projects_of(config, tsconfig_root_dir(config))
		extra_extensions:      extra_extensions_of(config)
		report_unused:         linter_severity(linter['reportUnusedDisableDirectives'] or {
			json2.Any(i64(1))
		})
		no_inline_config:      (linter['noInlineConfig'] or { json2.Any(false) }).bool()
		report_unused_inline:  linter_severity(linter['reportUnusedInlineConfigs'] or {
			json2.Any(i64(0))
		})
		all_rules:             all_rules
		settings:              config_settings(config)
	}
}

// json_overrides reads the `overrides` of a JSON with a `rules` section. The rules of every element
// are checked, whatever files there are.
fn json_overrides(root map[string]json2.Any, path string) ![]JsonOverride {
	given := root['overrides'] or { return []JsonOverride{} }
	if given !is []json2.Any || given.as_array().any(it !is map[string]json2.Any) {
		return error('${path}: `overrides` must be a list of objects')
	}
	mut out := []JsonOverride{}
	for i, item in given.as_array() {
		config := item.as_map()
		at := '${path}: `overrides[${i}]`'
		if section := config['rules'] {
			if section !is map[string]json2.Any {
				return error('${at}: `rules` must be an object')
			}
			rule_setup(section.as_map(), at)!
		}
		files, named := json_files(config, at)!
		out << JsonOverride{
			files:   files
			named:   named
			ignores: globs.new_ignores(json_patterns(config, 'ignores', at)!) or {
				return error('${at}: `ignores`: ${err.msg()}')
			}
			config:  config
		}
	}
	return out
}

// json_files reads the `files` of an element of `overrides`: patterns, and lists of patterns that a
// file must match all; the second result is the ones that are not for every file, without which ESLint
// lints no file of a directory (the universal patterns of @eslint/config-array).
fn json_files(config map[string]json2.Any, at string) !([]globs.Files, []globs.Files) {
	given := config['files'] or { return []globs.Files{}, []globs.Files{} }
	mut out := []globs.Files{}
	mut named := []globs.Files{}
	for item in given.as_array() {
		all := if given is []json2.Any && item is []json2.Any { item.as_array() } else { [item] }
		if given !is []json2.Any || all.any(it !is string) {
			break
		}
		files := globs.new_files(all.map(it.str())) or {
			return error('${at}: `files`: ${err.msg()}')
		}
		out << files
		text := item.str()
		if item is []json2.Any || !(text == '*' || text.starts_with('!') || text.ends_with('/*')
			|| text.ends_with('/**')) {
			named << files
		}
	}
	if given !is []json2.Any || out.len == 0 || out.len != given.as_array().len {
		return error('${at}: `files` must be a list of patterns (strings)')
	}
	return out, named
}

// json_patterns reads the `ignores` of a JSON with a `rules` section or of an element of its
// `overrides`: patterns as those of an eslint.config.* file, relative to the directory of the JSON. A
// file outside it is not ignored.
fn json_patterns(config map[string]json2.Any, name string, at string) ![]string {
	given := config[name] or { return []string{} }
	if given !is []json2.Any || given.as_array().any(it !is string) {
		return error('${at}: `${name}` must be a list of patterns (strings)')
	}
	return given.as_array().map(it.str())
}

// merge_configs merges the sections of `second` over those of `first` as ESLint does
// (flat-config-schema.js): `languageOptions` and `settings` deeply, each of `linterOptions`, and
// `rules`, where a severity without options keeps the options the rule had.
fn merge_configs(first map[string]json2.Any, second map[string]json2.Any) map[string]json2.Any {
	mut out := first.clone()
	for name in ['languageOptions', 'settings', 'linterOptions'] {
		if given := second[name] {
			out[name] = deep_merge(first[name] or { json2.Any(map[string]json2.Any{}) }, given)
		}
	}
	mut section := (first['rules'] or { json2.Any(map[string]json2.Any{}) }).as_map().clone()
	for name, value in (second['rules'] or { json2.Any(map[string]json2.Any{}) }).as_map() {
		severity := if value is []json2.Any {
			if value.len > 1 {
				section[name] = value
				continue
			}
			value.as_array()[0]
		} else {
			value
		}
		mut kept := [severity]
		if before := section[name] {
			if before is []json2.Any {
				for option in before.as_array()[1..] {
					kept << option
				}
			}
		}
		section[name] = json2.Any(kept)
	}
	out['rules'] = json2.Any(section)
	if language := second['language'] {
		out['language'] = language
	}
	return out
}

// deep_merge ports deepMerge: the members of `second` over those of `first`, deeply where both are
// objects.
fn deep_merge(first json2.Any, second json2.Any) json2.Any {
	if first !is map[string]json2.Any || second !is map[string]json2.Any {
		return second
	}
	mut out := first.as_map().clone()
	for key, value in second.as_map() {
		out[key] = if before := out[key] { deep_merge(before, value) } else { value }
	}
	return json2.Any(out)
}

// relative_to is the path of a file from a directory above it, with `/`; none for a file that is not
// under it. Both are absolute.
fn relative_to(dir string, file string) ?string {
	base := if dir.ends_with(os.path_separator) { dir } else { dir + os.path_separator }
	if !file.starts_with(base) {
		return none
	}
	return portable_relative(file[base.len..])
}

// json_config_sections are the sections of a JSON with a `rules` section: the ones veslint reads, the
// `$schema` of the editor, and the rest of what `eslint --print-config` prints.
const json_config_sections = ['\$schema', 'rules', 'ignores', 'overrides', 'languageOptions',
	'linterOptions', 'settings', 'plugins', 'language', 'processor']

// json_override_sections are those of an element of `overrides`.
const json_override_sections = ['name', 'files', 'ignores', 'rules', 'language', 'languageOptions',
	'linterOptions', 'settings']

// unread_sections_warning names the sections of such a JSON, and of its `overrides`, that veslint does
// not read (`files` outside `overrides`, or a name with a mistake, as `ignore`), which would seem to
// work; '' when there are none.
fn unread_sections_warning(path string, root map[string]json2.Any) string {
	mut unread := root.keys().filter(it !in json_config_sections)
	for i, item in (root['overrides'] or { json2.Any([]json2.Any{}) }).as_array() {
		unread << item.as_map().keys().filter(it !in json_override_sections).map('overrides[${i}].${it}')
	}
	if unread.len == 0 {
		return ''
	}
	names := unread.map('`' + tsv_field(it) + '`').join(', ')
	return 'warning: ${path}: veslint does not read ${names}: a JSON configuration has `rules`, `ignores`, `languageOptions`, `linterOptions` and `settings`, for every file of the run, and `overrides`, a list of objects with those sections for the `files` of each'
}
