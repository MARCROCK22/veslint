module importx

import json2
import os

// What the resolvers find in random trees of packages: tests/resolver_cases.json has unrs-resolver's
// answers (tools/gen_resolver_cases.mjs) and tests/module_cases.json the ones of the plugin itself
// with its settings (tools/gen_module_cases.mjs); tests/other_resolver_cases.json has the ones with the
// other published resolvers (tools/gen_other_resolver_cases.mjs). RESOLVER_CASES, MODULE_CASES and
// OTHER_RESOLVER_CASES name other files.

fn case_map(value json2.Any) map[string]json2.Any {
	return if value is map[string]json2.Any { value.clone() } else { map[string]json2.Any{} }
}

fn case_placed(value json2.Any, root string) json2.Any {
	return match value {
		string {
			json2.Any(value.replace('<root>', root))
		}
		[]json2.Any {
			json2.Any(value.map(case_placed(it, root)))
		}
		map[string]json2.Any {
			mut out := map[string]json2.Any{}
			for key, item in value {
				out[key] = case_placed(item, root)
			}
			json2.Any(out)
		}
		else {
			value
		}
	}
}

fn write_case_tree(tree map[string]json2.Any, root string) {
	for name, text in case_map(tree['files'] or { panic('no files') }) {
		path := os.join_path(root, name)
		os.mkdir_all(os.dir(path)) or { panic(err) }
		os.write_file(path, text.str().replace('<root>', root)) or { panic(err) }
	}
	for name, target in case_map(tree['links'] or { panic('no links') }) {
		path := os.join_path(root, name)
		os.mkdir_all(os.dir(path)) or { panic(err) }
		os.symlink(target.str(), path) or { panic(err) }
	}
}

// case_problems are the problems of a tree, one for each case that differs.
fn case_problems(tree map[string]json2.Any, root string) []string {
	write_case_tree(tree, root)
	mut problems := []string{}
	mut resolvers := []&Enhanced{}
	options := tree['options'] or { panic('no options') }
	for item in options.as_array() {
		mut values := case_map(case_placed(item, root))
		if tsconfig := values['tsconfig'] {
			mut object := case_map(tsconfig)
			object['configFile'] = json2.Any(os.join_path(root, text_of(object['configFile'] or {
				''
			})))
			values['tsconfig'] = json2.Any(object)
		}
		mut files := &Files{}
		resolvers << new_enhanced(enhanced_options(values), mut files)
	}
	cases := tree['cases'] or { panic('no cases') }
	for item in cases.as_array() {
		values := item.as_array()
		set := values[0].int()
		from := values[1].str()
		request := values[2].str().replace('<root>', root)
		dir := if from == '' { root } else { os.join_path(root, from) }
		expected := if values[3] is string { values[3].str() } else { 'nothing' }
		found := if path := resolvers[set].resolve(dir, request) {
			relative(root, path).replace('\\', '/')
		} else {
			'nothing'
		}
		if found != expected {
			problems << '${os.file_name(root)}: `${values[2].str()}` from `${from}`: ${found}, expected ${expected}' +
				if values.len > 4 { ' (${values[4].str()})' } else { '' } +
				' with ${json2.encode(options.as_array()[set])}'
		}
	}
	return problems
}

// module_problems are the problems of a tree with the settings of the plugin.
fn module_problems(tree map[string]json2.Any, root string) []string {
	write_case_tree(tree, root)
	os.chdir(root) or { panic(err) }
	mut problems := []string{}
	categories := case_map(tree['categories'] or { panic('no categories') })
	mut modules := new_modules(fn [categories] (range string) !string {
		return (categories[range] or { return error('invalid range') }).str()
	})
	sets := (tree['settings'] or { panic('no settings') }).as_array()
	cases := tree['cases'] or { panic('no cases') }
	for item in cases.as_array() {
		values := item.as_array()
		settings := case_map(case_placed(sets[values[0].int()], root))
		file := os.join_path(root, values[1].str())
		request := values[2].str().replace('<root>', root)
		mut resolver := modules.resolver(settings, root)
		mut path := ''
		mut found := 'nothing'
		if answer := resolver.resolve(request, file, file) {
			path = answer.path
			if path != '' {
				found = './' + relative(root, path).replace('\\', '/')
			} else if answer.found {
				found = 'builtin'
			}
		} else {
			found = 'Resolve error: ' + err.msg().all_before('\n').replace(root, '<root>')
		}
		kind := resolver.kind(request, file, path).str()
		if found != values[3].str() || kind != values[4].str() {
			problems << '${os.file_name(root)}: `${values[2].str()}` from `${values[1].str()}`: ${found} (${kind}), expected ${values[3].str()} (${values[4].str()}) with ${json2.encode(sets[values[0].int()])}'
		}
	}
	return problems
}

fn check_trees(variable string, name string, problems_of fn (map[string]json2.Any, string) []string) ! {
	$if windows {
		// Links need a permission there.
		return
	}
	file := os.getenv_opt(variable) or { os.join_path(os.dir(os.dir(@FILE)), 'tests', name) }
	trees := json2.decode[json2.Any](os.read_file(file)!)!.as_array()
	base := os.join_path(os.real_path(os.getenv_opt('WORK_DIR') or { os.temp_dir() }),
		'importx-${variable}-${os.getpid()}')
	from := os.getwd()
	defer {
		os.chdir(from) or {}
		os.rmdir_all(base) or {}
	}
	mut problems := []string{}
	mut count := 0
	for i, tree in trees {
		object := tree.as_map()
		problems << problems_of(object, os.join_path(base, i.str()))
		count += (object['cases'] or { panic('no cases') }).as_array().len
	}
	for problem in problems {
		println(problem.limit(1500))
	}
	println('${count} cases, ${problems.len} problems')
	assert problems.len == 0
	assert count > 0
}

fn test_enhanced_resolver() {
	check_trees('RESOLVER_CASES', 'resolver_cases.json', case_problems)!
}

fn test_settings() {
	check_trees('MODULE_CASES', 'module_cases.json', module_problems)!
}

fn test_other_resolvers() {
	check_trees('OTHER_RESOLVER_CASES', 'other_resolver_cases.json', module_problems)!
}
