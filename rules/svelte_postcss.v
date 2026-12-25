module rules

import estree
import json2
import jsregexp
import os
import tsgo
import treesitter
import tsparse

// <style lang="postcss"> (and `pcss`) for svelte/valid-compile: eslint-plugin-svelte 3.24.1 processes
// it with the project's PostCSS (shared/svelte-compile-warns/transform/postcss.ts), whose
// configuration postcss-load-config 3.1.4 finds. The plugins of a configuration are JavaScript, which
// veslint does not run: such a <style> is stripped, as eslint-plugin-svelte does without a
// configuration. Without plugins PostCSS gives the text it gets, with a source map that has nothing but
// its first character.

// svpc_no_plugin_mappings is the source map of PostCSS's NoWorkResult: one segment, 1:0 to 1:0.
const svpc_no_plugin_mappings = 'AAAA'

const svpc_config_files = ['package.json', '.postcssrc', '.postcssrc.json', '.postcssrc.yaml',
	'.postcssrc.yml', '.postcssrc.ts', '.postcssrc.js', '.postcssrc.cjs', 'postcss.config.ts',
	'postcss.config.js', 'postcss.config.cjs']

// svpc_transform is what PostCSS makes of the contents of a <style>; none when the <style> is stripped.
fn (c &Checker) svpc_transform(css string) ?string {
	mut from := os.getwd()
	if settings := c.settings['svelte'] {
		if given := sv_json_path(settings, ['compileOptions', 'postcss']) {
			if given is bool && !given {
				return none
			}
			if path := sv_json_path(given, ['configFilePath']) {
				if path is string && path != '' {
					from = os.real_path(path)
				}
			}
		}
	}
	// A source map the CSS already has would go before PostCSS's own.
	if css.contains('sourceMappingURL=') || !svpc_config_without_plugins(from) {
		return none
	}
	return css + if css.contains('\r\n') { '\r\n' } else { '\n' } + '/*# sourceMappingURL=to.css.map */'
}

// svpc_config_without_plugins is lilconfig 2.1.0's search from a path up to the home directory: whether
// the first configuration there says that PostCSS has no plugins, parser, syntax nor stringifier.
fn svpc_config_without_plugins(from string) bool {
	home := os.home_dir()
	mut dir := from
	for {
		for name in svpc_config_files {
			path := os.join_path_single(dir, name)
			if !os.is_file(path) {
				continue
			}
			src := os.read_file(path) or { return false }
			if name == 'package.json' {
				fields := json2.decode[json2.Any](src) or { return false }
				config := sv_json_path(fields, ['postcss']) or { continue }
				if config is json2.Null {
					continue
				}
				return svpc_plain(svpc_json_value(config))
			}
			if js_trim(src) == '' {
				continue
			}
			return match os.file_ext(name) {
				'.js', '.cjs' {
					svpc_plain(svpc_module_value(path, src) or { return false })
				}
				'.ts' {
					// ts-node, which is seldom there.
					false
				}
				else {
					// YAML has JSON in it; the rest of YAML is not read.
					config := json2.decode[json2.Any](src) or { return false }
					svpc_plain(svpc_json_value(config))
				}
			}
		}
		if dir == home {
			return false
		}
		parent := tsgo.parent_dir(dir)
		if parent == dir || parent == '' {
			return false
		}
		dir = parent
	}
	return false
}

// svpc_plain tells whether a configuration has nothing PostCSS needs to run.
fn svpc_plain(config SvcfgValue) bool {
	if config.kind == .string {
		// Object.assign({}, 'text'): its characters.
		return true
	}
	for name in ['parser', 'syntax', 'stringifier'] {
		if value := config.get(name) {
			if value.truthy() {
				return false
			}
		}
	}
	plugins := config.get('plugins') or { return true }
	if !plugins.truthy() {
		return true
	}
	// An array without the falsy ones, or an object without those that are `false`.
	return plugins.kind == .object && plugins.values.all(it.kind == .boolean && !it.b)
}

fn svpc_json_value(value json2.Any) SvcfgValue {
	return match value {
		map[string]json2.Any {
			mut keys := []string{}
			mut values := []SvcfgValue{}
			for key, item in value {
				keys << key
				values << svpc_json_value(item)
			}
			SvcfgValue{
				kind:   .object
				keys:   keys
				values: values
			}
		}
		[]json2.Any {
			svpc_array(value.map(svpc_json_value(it)))
		}
		string {
			SvcfgValue{
				kind: .string
				s:    value
			}
		}
		bool {
			SvcfgValue{
				kind: .boolean
				b:    value
			}
		}
		json2.Null {
			SvcfgValue{
				kind: .null
			}
		}
		else {
			SvcfgValue{
				kind: .number
				n:    value.f64()
			}
		}
	}
}

// svpc_array is an array of a configuration as svpc_plain reads it: its falsy items, which are the ones
// it skips, are `false`.
fn svpc_array(items []SvcfgValue) SvcfgValue {
	return SvcfgValue{
		kind:   .object
		keys:   []string{len: items.len, init: index.str()}
		values: items.map(if it.truthy() {
			it
		} else {
			SvcfgValue{
				kind: .boolean
			}
		})
	}
}

// svpc_module_value is what a module exports (`module.exports = …` or `export default …`) when it only
// has that and declarations, and its `plugins`, `parser`, `syntax` and `stringifier` are literals.
fn svpc_module_value(path string, src string) ?SvcfgValue {
	parser := treesitter.new_parser() or { return none }
	defer {
		parser.close()
	}
	parsed := tsparse.parse(parser.ts_parser(), src, 'the file') or { return none }
	tree := parsed.rows
	defer {
		treesitter.rows_free(tree)
	}
	if parsed.rejected {
		return none
	}
	mut t := estree.convert_with(treesitter.root_node(tree), src, false, estree.Options{
		module:          true
		typescript_rows: parsed.typescript
		regexp_valid:    fn (pattern string, flags string) bool {
			return jsregexp.regexp_new(estree.utf16_units(pattern), flags) != none
		}
	}) or { return none }
	mut exported := -1
	for st in t.list(t.root, .body)? {
		match t.typ(st) {
			.variable_declaration, .import_declaration, .function_declaration {}
			.export_default_declaration {
				if exported >= 0 {
					return none
				}
				exported = t.node(st, .declaration)?
			}
			.expression_statement {
				expression := t.node(st, .expression)?
				if t.typ(expression) == .literal {
					continue
				}
				// A module of a package of ES modules has no `module`.
				if exported >= 0 || t.typ(expression) != .assignment_expression
					|| svpc_source(t, t.node(expression, .left)?) != 'module.exports'
					|| (path.ends_with('.js') && svpc_is_es_package(path)) {
					return none
				}
				exported = t.node(expression, .right)?
			}
			else {
				return none
			}
		}
	}
	mut ev := SvcfgEvaluator{
		t: &t
	}
	config := ev.expression(exported)?
	if !config.is_object {
		// `module.exports = null` is `{}`.
		return if config.value.truthy() { none } else { config.value }
	}
	mut keys := []string{}
	mut values := []SvcfgValue{}
	for name in ['plugins', 'parser', 'syntax', 'stringifier'] {
		found := ev.find_property(config, name)
		value := match found.state {
			.absent {
				continue
			}
			.found {
				ev.static_of(found.value)?
			}
			.maybe {
				return none
			}
			.unknown {
				svpc_array_value(mut ev, config.node, name)?
			}
		}
		keys << name
		values << value
	}
	return SvcfgValue{
		kind:   .object
		keys:   keys
		values: values
	}
}

// svpc_array_value is the array literal of a property, of literals.
fn svpc_array_value(mut ev SvcfgEvaluator, object int, name string) ?SvcfgValue {
	t := ev.t
	properties := t.list(object, .properties)?
	for k := properties.len - 1; k >= 0; k-- {
		if t.typ(properties[k]) != .property || (ev.key_of(properties[k]) or { '' }) != name {
			continue
		}
		value := t.node(properties[k], .value)?
		if t.typ(value) != .array_expression {
			return none
		}
		mut items := []SvcfgValue{}
		for item in t.list(value, .elements)? {
			if item < 0 {
				items << SvcfgValue{}
				continue
			}
			items << ev.static_of(ev.expression(item)?)?
		}
		return svpc_array(items)
	}
	return none
}

fn svpc_source(t &estree.EsTree, node int) string {
	return t.src[t.nodes[node].start..t.nodes[node].end]
}

// svpc_is_es_package tells whether the nearest package.json of a file says `"type": "module"`.
fn svpc_is_es_package(path string) bool {
	manifest := unc_read_package_json(os.dir(path)) or { return false }
	kind := manifest.fields['type'] or { return false }
	return kind is string && kind == 'module'
}
