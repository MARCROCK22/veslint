module browserslist

import json2
import os

// Port of node.js of browserslist 4.30.0: the configuration files, the ones with statistics and the
// packages with either.

// Config is what loadConfig gives: the queries, if there is a configuration.
pub struct Config {
pub:
	found   bool
	queries []string
}

// each_parent ports eachParent: the first answer for a directory or one above it.
fn each_parent(from string, find fn (string) !string) !string {
	mut directory := os.abs_path(from)
	root := os.getenv('BROWSERSLIST_ROOT_PATH')
	for {
		if root != '' && !(directory + os.path_separator).starts_with(os.abs_path(root) + os.path_separator) {
			return ''
		}
		if os.is_dir(directory) {
			found := find(directory)!
			if found != '' {
				return found
			}
		}
		parent := os.dir(directory)
		if parent == directory {
			return ''
		}
		directory = parent
	}
	return ''
}

// check_config_typo ports checkConfigTypo.
fn check_config_typo(directory string, name string) ! {
	typo := name.replace_once('browserslist', 'browserlist')
	if os.is_file(os.join_path_single(directory, typo))
		&& !os.is_file(os.join_path_single(directory, name)) {
		return error('`${typo}` instead of `${name}` in ${directory}')
	}
}

// config_file_in is what findConfigFile answers for a directory.
fn config_file_in(directory string) !string {
	config := os.join_path_single(directory, 'browserslist')
	package := os.join_path_single(directory, 'package.json')
	rc := os.join_path_single(directory, '.browserslistrc')
	in_package := os.is_file(package) && package_sections(package)!.found
	check_config_typo(directory, '.browserslistrc')!
	check_config_typo(directory, 'browserslist')!
	is_config := os.is_file(config)
	is_rc := os.is_file(rc)
	if int(is_config) + int(is_rc) + int(in_package) > 1 {
		return error('${directory} contains more than one configuration')
	}
	return if is_config {
		config
	} else if is_rc {
		rc
	} else if in_package {
		package
	} else {
		''
	}
}

struct PackageSections {
	found    bool
	invalid  bool                // the value is no string, array or object
	sections map[string][]string // `defaults` included
}

// package_sections ports parsePackage; a file that is not JSON has none (its error is a warning).
fn package_sections(file string) !PackageSections {
	text := os.read_file(file)!.trim_string_left('\ufeff')
	if !text.contains('"browserslist"') && !text.contains('"browserlist"') {
		return PackageSections{}
	}
	package := json2.decode[json2.Any](text) or { return PackageSections{} }
	if package !is map[string]json2.Any {
		return PackageSections{}
	}
	fields := package.as_map()
	list := fields['browserslist'] or {
		if typo := fields['browserlist'] {
			if is_truthy(typo) {
				return error('`browserlist` key instead of `browserslist` in ${file}')
			}
		}
		return PackageSections{}
	}
	return sections_of(list)!
}

// is_truthy is the value of a JSON as a condition.
fn is_truthy(value json2.Any) bool {
	return match value {
		json2.Null { false }
		bool { value }
		string { value != '' }
		[]json2.Any, map[string]json2.Any { true }
		else { value.f64() != 0 }
	}
}

// strings_of ports check: a string or an array of them.
fn strings_of(value json2.Any) ![]string {
	if value is string {
		return [value]
	}
	if value is []json2.Any {
		mut out := []string{}
		for item in value {
			if item is string {
				out << item
			} else {
				return error('Browserslist config should be a string or an array of strings with browser queries')
			}
		}
		return out
	}
	return error('Browserslist config should be a string or an array of strings with browser queries')
}

fn sections_of(list json2.Any) !PackageSections {
	if list is string || list is []json2.Any {
		// An empty string is no query at all, as `config[name] || config.defaults` takes it.
		if list.str() == '' {
			return PackageSections{
				found: true
			}
		}
		return PackageSections{
			found:    true
			sections: {
				'defaults': strings_of(list)!
			}
		}
	}
	if list is map[string]json2.Any {
		mut sections := map[string][]string{}
		for name, queries in list {
			strings := strings_of(queries)!
			if queries is string && strings[0] == '' {
				continue
			}
			sections[name] = strings
		}
		return PackageSections{
			found:    true
			sections: sections
		}
	}
	return PackageSections{
		found:   is_truthy(list)
		invalid: is_truthy(list)
	}
}

// parse_config ports parseConfig: the lines of a `.browserslistrc`.
fn parse_config(text string) !map[string][]string {
	mut result := map[string][]string{}
	mut names := ['defaults']
	for whole in text.split('\n') {
		for part in whole.all_before('#').split(',') {
			line := trim(part.runes())
			if line.len == 0 {
				continue
			}
			if line.len > 2 && line[0] == `[` && line.last() == `]` && `\r` !in line {
				inner := trim(line[1..line.len - 1])
				names = words(inner)
				for name in names {
					if name in result {
						return error('Duplicate section ${name} in Browserslist config')
					}
					result[name] = []string{}
				}
				continue
			}
			for name in names {
				result[name] << line.string()
			}
		}
	}
	if 'defaults' !in result {
		result['defaults'] = []string{}
	}
	return result
}

// words is `text.split(/\s+/)`.
fn words(text []rune) []string {
	mut out := []string{}
	mut start := 0
	mut i := 0
	for i < text.len {
		if is_space(text[i]) {
			out << text[start..i].string()
			for i < text.len && is_space(text[i]) {
				i++
			}
			start = i
		} else {
			i++
		}
	}
	out << text[start..].string()
	return out
}

// pick_env ports pickEnv: the queries of the environment, or the default ones.
fn pick_env(sections map[string][]string, env string) Config {
	mut name := env
	for variable in ['BROWSERSLIST_ENV', 'NODE_ENV'] {
		if name == '' {
			name = os.getenv(variable)
		}
	}
	if name == '' {
		name = 'production'
	}
	queries := sections[name] or { sections['defaults'] or { return Config{} } }
	return Config{
		found:   true
		queries: queries
	}
}

// load_config ports loadConfig: the queries of the configuration of a directory or one above it.
pub fn (mut db Database) load_config(options Options) !Config {
	from_environment := os.getenv('BROWSERSLIST')
	if from_environment != '' {
		return Config{
			found:   true
			queries: [from_environment]
		}
	}
	mut file := os.getenv('BROWSERSLIST_CONFIG')
	if file == '' {
		file = each_parent(if options.path == '' { os.getwd() } else { options.path }, config_file_in)!
	}
	if file == '' {
		return Config{}
	}
	if os.file_name(file) == 'package.json' {
		package := package_sections(file)!
		if package.invalid {
			return error('Browser queries must be an array or string.')
		}
		return pick_env(package.sections, options.env)
	}
	if !os.is_file(file) {
		return error("Can't read ${file} config")
	}
	return pick_env(parse_config(os.read_file(file)!)!, options.env)
}

// --- Statistics --------------------------------------------------------------------------------

fn stats_file_in(directory string) !string {
	file := os.join_path_single(directory, 'browserslist-stats.json')
	return if os.is_file(file) { file } else { '' }
}

// usage_of_file ports getStat: the `browserslist-stats.json` of a directory or one above it, and
// whether there is one.
fn (db &Database) usage_of_file(path string) !(Usage, bool) {
	mut file := os.getenv('BROWSERSLIST_STATS')
	if file == '' {
		file = each_parent(path, stats_file_in)!
	}
	if file == '' {
		return Usage{}, false
	}
	text := os.read_file(file) or { return error("Can't read ${file}") }
	stats := json2.decode[json2.Any](text) or { return error("Can't read ${file}") }
	usage, found := db.normalize_stats(stats)!
	return usage, found
}

// normalize_stats ports normalizeStats: the percentages by browser and version, and whether there are.
fn (db &Database) normalize_stats(value json2.Any) !(Usage, bool) {
	stats := if value is map[string]json2.Any {
		value['dataByBrowser'] or { value }
	} else {
		value
	}
	if value !is map[string]json2.Any && value !is []json2.Any && is_truthy(value) {
		return error('the statistics are not an object')
	}
	if stats is json2.Null || stats is []json2.Any {
		return Usage{}, true
	}
	if stats !is map[string]json2.Any {
		return Usage{}, false
	}
	browsers := stats.as_map()
	names := browsers.keys()
	mut usage := Usage{}
	for at in js_key_order(names) {
		table := browsers[names[at]] or { continue }
		if table !is map[string]json2.Any {
			return error('the statistics of ${names[at]} are not an object')
		}
		percentages := table.as_map()
		versions := percentages.keys()
		known := db.browsers[names[at]] or { Browser{} }
		for index in js_key_order(versions) {
			percentage := percentages[versions[index]] or { continue }
			if percentage is json2.Null {
				continue
			}
			version := if versions.len == 1 && known.versions.len == 1 {
				known.versions[0]
			} else {
				versions[index]
			}
			usage.names << names[at] + ' ' + version
			usage.values << percentage.f64()
		}
	}
	return usage, true
}

// --- Packages ----------------------------------------------------------------------------------

// check_extend ports checkExtend: the names a package with a configuration can have.
fn check_extend(name string) ! {
	if os.getenv('BROWSERSLIST_DANGEROUS_EXTEND') != '' {
		return
	}
	mut rest := name
	mut valid := name.starts_with('browserslist-config-')
	if name.starts_with('@') && name.contains('/') {
		rest = name.all_after_first('/')
		for candidate in [rest, rest.all_after_first('/')] {
			after := candidate.all_after_first('browserslist-config')
			if candidate.starts_with('browserslist-config') && (after == '' || after[0] in [
				`-`,
				`/`,
			]) {
				valid = true
			}
		}
	}
	if !valid {
		return error('Browserslist config needs `browserslist-config-` prefix.')
	}
	if name.contains('\\') || rest.contains('.') || name.contains('node_modules') {
		return error('`${name}` is not allowed as the name of a Browserslist config.')
	}
}

// resolve_package is the path of a package or a file of it, in the `node_modules` of some
// directories and the ones above them.
fn resolve_package(name string, directories []string) ?string {
	for from in directories {
		mut directory := os.abs_path(from)
		for {
			if os.file_name(directory) != 'node_modules' {
				path := os.join_path(directory, 'node_modules', name)
				if file := resolve_file(path) {
					return file
				}
			}
			parent := os.dir(directory)
			if parent == directory {
				break
			}
			directory = parent
		}
	}
	return none
}

// resolve_file is the file `require` takes for a path.
fn resolve_file(path string) ?string {
	for suffix in ['', '.js', '.json'] {
		if os.is_file(path + suffix) {
			return path + suffix
		}
	}
	if !os.is_dir(path) {
		return none
	}
	manifest := os.join_path_single(path, 'package.json')
	if os.is_file(manifest) {
		package := json2.decode[json2.Any](os.read_file(manifest) or { '' }) or { json2.Any(json2.null) }
		if package is map[string]json2.Any {
			mut main := (package['main'] or { json2.Any('') }).str()
			if exports := package['exports'] {
				main = exported_file(exports) or { main }
			}
			for suffix in ['', '.js', '.json', '/index.js', '/index.json'] {
				file := os.join_path_single(path, main + suffix)
				if main != '' && os.is_file(file) {
					return file
				}
			}
		}
	}
	for file in ['index.js', 'index.json'] {
		if os.is_file(os.join_path_single(path, file)) {
			return os.join_path_single(path, file)
		}
	}
	return none
}

// exported_file is the file of `.` in the `exports` of a package, for `require`.
fn exported_file(exports json2.Any) ?string {
	if exports is string {
		return exports
	}
	if exports is map[string]json2.Any {
		for key, value in exports {
			if key in ['.', 'node', 'require', 'module-sync', 'default'] {
				if file := exported_file(value) {
					return file
				}
			}
		}
	}
	return none
}

// load_queries ports loadQueries: the queries a package exports.
fn load_queries(ctx &Context, name string) ![]string {
	check_extend(name)!
	file := resolve_package(name, ['.', ctx.path]) or { return error("Cannot find module '${name}'") }
	text := os.read_file(file)!
	value := if file.ends_with('.json') {
		json2.decode[json2.Any](text)!
	} else {
		read_module(text) or { return error('`${name}` is not a module veslint can read') }
	}
	if value is []json2.Any {
		return strings_of(value)!
	}
	if value is map[string]json2.Any {
		return pick_env(sections_of(value)!.sections, ctx.env).queries
	}
	return error('`${name}` config exports not an array of queries or an object of envs')
}

// usage_of_config ports loadStat: the statistics of a package.
fn (db &Database) usage_of_config(name string) !Usage {
	check_extend(name)!
	file := resolve_package(name + '/browserslist-stats.json', ['.']) or {
		return error("Cannot find module '${name}'")
	}
	usage, found := db.normalize_stats(json2.decode[json2.Any](os.read_file(file)!)!)!
	if !found {
		return error('Custom usage statistics was not provided')
	}
	return usage
}
