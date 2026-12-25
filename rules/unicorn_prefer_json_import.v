module rules

import estree
import time

// Port of the `unicorn/prefer-json-import` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its fix and its suggestion.

const upji_messages = {
	'prefer-json-import':            'Prefer a JSON import over reading and parsing a JSON file.'
	'prefer-json-import/suggestion': 'Replace the declaration with a JSON import (changes loading time and caches the data).'
}

// UpjiPath is a JSON file that is read: its path, whether it is relative to the module, and the
// declaration of the `require` that reads it (-1 without one).
struct UpjiPath {
	value               string
	is_module_relative  bool
	require_declaration int = -1
}

fn (mut c Checker) lint_unicorn_prefer_json_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	// The statements of a Svelte file are in its `<script>` for ESLint, not in the Program.
	if c.ix_source_type() != 'module' || c.is_svelte() {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for declarator in 0 .. t.nodes.len {
		if t.typ(declarator) != .variable_declarator {
			continue
		}
		stats.checked++
		declaration := t.nodes[declarator].parent
		parent := t.nodes[declaration].parent
		is_in_program := un_is_type(t, parent, .program)
		if !is_in_program && !(un_is_type(t, parent, .export_named_declaration)
			&& un_is_type(t, t.nodes[parent].parent, .program)) {
			continue
		}
		init := t.node(declarator, .init) or { continue }
		node := un_unwrap_ts_expression(t, init)
		path := c.upji_require_path(ctx, node) or {
			c.upji_read_path(mut ctx, node) or { continue }
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-json-import'
		}
		id := t.node(declarator, .id) or { continue }
		range := unb_node_range(t, declaration)
		if !path.is_module_relative || !upji_is_relative(path.value)
			|| path.value.contains_any(if path.require_declaration >= 0 { '#%?\\' } else { '#?\\' })
			|| !is_in_program || (t.string_of(declaration, .kind) or { '' }) != 'const'
			|| (t.list(declaration, .declarations) or { continue }).len != 1
			|| t.typ(id) != .identifier || t.node(id, .type_annotation) != none
			|| unb_has_type_arguments(t, node) || init != node
			|| tokens.comments_inside(range.start, range.end).len > 0 {
			findings << finding
			continue
		}
		fix := fix_replace_range(range.start, range.end,
			"import ${t.string_of(id, .name) or { continue }} from ${unb_escape_string(path.value, "'")} with {type: 'json'};")
		findings << if upji_can_hoist(t, declaration, path.require_declaration) {
			Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		} else {
			Finding{
				...finding
				suggestions: [
					Suggestion{
						message_id: 'prefer-json-import/suggestion'
						fix:        fix
					},
				]
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn upji_is_relative(path string) bool {
	return path.starts_with('./') || path.starts_with('../')
}

// upji_can_hoist ports canHoistJsonRequire: the loader can read imported JSON before it evaluates the
// other dependencies or the body of the module.
fn upji_can_hoist(t &estree.EsTree, declaration int, require_declaration int) bool {
	if require_declaration < 0
		|| t.nodes[require_declaration].parent != t.nodes[declaration].parent
		|| t.nodes[require_declaration].start >= t.nodes[declaration].start
		|| (t.list(require_declaration, .declarations) or { []int{} }).len != 1 {
		return false
	}
	for statement in t.list(t.nodes[declaration].parent, .body) or { return false } {
		source := t.node(statement, .source) or { -1 }
		if t.nodes[statement].start >= t.nodes[declaration].start {
			if source >= 0 {
				return false
			}
		} else if statement != require_declaration && !(t.typ(statement) == .import_declaration
			&& (un_static_string_value(t, source) or { '' }) in ['module', 'node:module']) {
			return false
		}
	}
	return true
}

// ---- the readers

// upji_imported_method ports getImportedMethod: the module (without `node:`) and the path of what a
// call calls, `fs.promises.readFile` or an import of it.
fn (mut c Checker) upji_imported_method(ctx &UnCtx, call int) ?(string, string) {
	t := ctx.t
	mut callee := t.node(call, .callee)?
	mut properties := []string{}
	for un_is_member(t, callee, computed: false, optional: false) {
		properties.prepend(t.string_of(t.node(callee, .property)?, .name)?)
		callee = t.node(callee, .object)?
	}
	defs := c.unweb_definitions(ctx, callee)
	if defs.len == 0 || defs[0].kind != .import_binding {
		return none
	}
	name := c.es_index_of(t, defs[0].name)?
	specifier := t.nodes[name].parent
	if specifier < 0 || unc_is_type_import_specifier(t, specifier) {
		return none
	}
	if t.typ(specifier) == .import_specifier {
		imported := t.node(specifier, .imported)?
		imported_name := if t.typ(imported) == .identifier {
			t.string_of(imported, .name)?
		} else {
			un_static_string_value(t, imported)?
		}
		// `{'default' as fs}` has no `name`: it is taken as a method.
		if imported_name != 'default' || t.typ(imported) != .identifier {
			properties.prepend(imported_name)
		}
	}
	source := un_static_string_value(t, t.node(t.nodes[specifier].parent, .source)?)?
	return source.trim_string_left('node:'), properties.join('.')
}

// upji_require_path ports getJsonRequirePath: `require('./a.json')` with the `require` of
// `createRequire(import.meta.url)`.
fn (mut c Checker) upji_require_path(ctx &UnCtx, node int) ?UpjiPath {
	t := ctx.t
	if !un_is_call(t, node, arguments_length: 1, optional: false) {
		return none
	}
	callee := t.node(node, .callee)?
	if t.typ(callee) != .identifier {
		return none
	}
	path := un_static_string_value(t, (t.list(node, .arguments)?)[0])?
	if !path.ends_with('.json') || !upji_is_relative(path) {
		return none
	}
	binding := c.un_const_initializer(ctx.root, t, callee)?
	initializer := un_unwrap_ts_expression(t, binding)
	if !un_is_call(t, initializer, arguments_length: 1, optional: false) {
		return none
	}
	name, method := c.upji_imported_method(ctx, initializer)?
	argument := un_unwrap_ts_expression(t, (t.list(initializer, .arguments)?)[0])
	if name != 'module' || method != 'createRequire'
		|| !un_node_matches_name_or_path(t, argument, 'import.meta.url') {
		return none
	}
	return UpjiPath{
		value:               path
		is_module_relative:  true
		require_declaration: t.nodes[t.nodes[binding].parent].parent
	}
}

// upji_read_path ports getJsonReadPath: `JSON.parse(readFileSync(…))`.
fn (mut c Checker) upji_read_path(mut ctx UnCtx, node int) ?UpjiPath {
	t := ctx.t
	if !un_is_method_call(t, node,
		objects:          ['JSON']
		methods:          ['parse']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	mut read := un_unwrap_ts_expression(t, (t.list(node, .arguments)?)[0])
	is_awaited := t.typ(read) == .await_expression
	if is_awaited {
		read = un_unwrap_ts_expression(t, t.node(read, .argument)?)
	}
	if !un_is_call(t, read, minimum_arguments: 1, maximum_arguments: 2, optional: false) {
		return none
	}
	name, method := c.upji_imported_method(ctx, read)?
	reads := if is_awaited {
		(name == 'fs/promises' && method == 'readFile')
			|| (name == 'fs' && method == 'promises.readFile')
	} else {
		name == 'fs' && method == 'readFileSync'
	}
	arguments := t.list(read, .arguments)?
	if !reads || (arguments.len > 1 && !c.upji_is_supported_encoding(mut ctx, arguments[1])) {
		return none
	}
	return c.upji_json_path(mut ctx, arguments[0])
}

// upji_is_supported_encoding ports isSupportedEncoding, for an argument that is there.
fn (mut c Checker) upji_is_supported_encoding(mut ctx UnCtx, from int) bool {
	t := ctx.t
	mut node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .object_expression {
		properties := t.list(node, .properties) or { return false }
		if properties.len != 1 {
			return false
		}
		property := properties[0]
		if t.typ(property) != .property || (t.flag(property, .computed) or { false })
			|| (t.string_of(property, .kind) or { '' }) != 'init'
			|| (t.flag(property, .method) or { false }) {
			return false
		}
		key := t.node(property, .key) or { return false }
		if (t.string_of(key, .name) or { un_static_string_value(t, key) or { '' } }) != 'encoding' {
			return false
		}
		node = t.node(property, .value) or { return false }
	}
	result := c.un_static_value_for_control_flow(mut ctx, node) or { return false }
	return result.value.kind in [.null_, .undefined_, .hole_] || (result.value.kind == .string_
		&& stv_units_string(result.value.units).to_lower_ascii() in ['utf8', 'utf-8'])
}

// upji_json_path ports getJsonPath: a path, or `new URL(path, import.meta.url)`.
fn (mut c Checker) upji_json_path(mut ctx UnCtx, from int) ?UpjiPath {
	t := ctx.t
	mut node := un_unwrap_ts_expression(t, from)
	is_module_relative := un_is_new(t, node, names: ['URL'], arguments_length: 2)
	if is_module_relative {
		arguments := t.list(node, .arguments)?
		if !un_node_matches_name_or_path(t, arguments[1], 'import.meta.url') {
			return none
		}
		node = arguments[0]
	}
	value := unweb_static_string(c.un_static_value_for_control_flow(mut ctx, node)?)?
	if !value.ends_with('.json') {
		return none
	}
	return UpjiPath{
		value:              value
		is_module_relative: is_module_relative
	}
}
