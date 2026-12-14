module importx

import json2
import offsets
import os

// What the lexers read in JavaScript modules: tests/module_lexer_cases.json has what
// eslint-plugin-import-x's lexModule answers (tools/gen_module_lexer_cases.mjs).
// MODULE_LEXER_CASES=FILE checks other cases.

fn lexed_text(src string) string {
	kind, facts := lex_module(src, false)
	if kind == .unread {
		return json2.encode(if is_maybe_module(src) { 'unread' } else { 'nothing' })
	}
	if kind == .script {
		return json2.encode('nothing')
	}
	null := json2.Any(json2.null)
	mut imports := []json2.Any{}
	mut stars := facts.star_exports.len
	for item in facts.imports {
		// A star has the import before its end: the first ones of the same specifier.
		imports << json2.Any([json2.Any(item.specifier), item.line, item.column, item.dynamic])
	}
	mut out := map[string]json2.Any{}
	out['format'] = if facts.format == .es_module { 'module' } else { 'ambiguous' }
	out['own'] = facts.own_exports.map(json2.Any([json2.Any(it.name),
		if it.namespace { json2.Any(it.target) } else { null }]))
	out['reexports'] = facts.reexports.map(json2.Any([json2.Any(it.name), it.local, it.specifier]))
	out['imports'] = imports
	out['stars'] = stars
	out['default'] = if name := facts.default_name {
		json2.Any([json2.Any(name.name), name.bound])
	} else {
		null
	}
	out['count'] = facts.export_count
	return json2.encode(out)
}

fn expected_text(value json2.Any) string {
	if value is string {
		return json2.encode(value)
	}
	from := value.as_map()
	mut out := map[string]json2.Any{}
	for key in ['format', 'own', 'reexports'] {
		out[key] = from[key] or { panic(key) }
	}
	imports := (from['imports'] or { panic('imports') }).as_array()
	out['imports'] = imports.map(json2.Any(it.as_array()[..4]))
	out['stars'] = imports.filter(it.as_array()[4].bool()).len
	for key in ['default', 'count'] {
		out[key] = from[key] or { panic(key) }
	}
	return json2.encode(out)
}

fn test_lex_module() {
	file := os.getenv_opt('MODULE_LEXER_CASES') or {
		os.join_path(os.dir(os.dir(@FILE)), 'tests', 'module_lexer_cases.json')
	}
	cases := json2.decode[json2.Any](os.read_file(file)!)!.as_array()
	mut problems := 0
	for item in cases {
		pair := item.as_array()
		mut src := pair[0].str()
		mut name := json2.encode(src)
		if pair[0] is map[string]json2.Any {
			name = pair[0].as_map()['file'] or { panic('file') }.str()
			text, _ := offsets.decode_utf8(os.read_file(name)!)
			src, _ = offsets.strip_bom(text)
		}
		got := lexed_text(src)
		expected := expected_text(pair[1])
		if got != expected {
			problems++
			if problems < 30 {
				println('${name.limit(600)}:\n  ${got.limit(600)}\n  expected\n  ${expected.limit(600)}')
			}
		}
	}
	println('${cases.len} cases, ${problems} problems')
	assert problems == 0
	assert cases.len > 0
}
