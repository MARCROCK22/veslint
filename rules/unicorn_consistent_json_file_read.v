module rules

import estree
import time
import x.json2

// Port of the `unicorn/consistent-json-file-read` rule of eslint-plugin-unicorn 81.0.2, with its option
// and its fixes.

const ucjfr_messages = {
	'consistent-json-file-read/string': 'Prefer reading the JSON file as a string.'
	'consistent-json-file-read/buffer': 'Prefer reading the JSON file as a buffer.'
}

const ucjfr_import_sources = ['fs', 'node:fs', 'fs/promises', 'node:fs/promises']

// ucjfr_options reads the option: 'string' (the default) or 'buffer'.
fn ucjfr_options(options []json2.Any) !string {
	if options.len == 0 {
		return 'string'
	}
	value := options[0]
	if value is string && value in ['string', 'buffer'] {
		return value
	}
	return error('${unicorn_consistent_json_file_read}: the option must be "string" or "buffer"')
}

fn (mut c Checker) lint_unicorn_consistent_json_file_read(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	reads_string := ucjfr_options(c.rule_options(unicorn_consistent_json_file_read))! == 'string'
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			objects:          ['JSON']
			methods:          ['parse']
			arguments_length: 1
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		argument := (t.list(node, .arguments) or { continue })[0]
		read := c.ucjfr_declaration(ctx, argument, c.unb_scope_of(root, t, argument), 0) or { continue }
		if !c.ucjfr_is_read(ctx, read.node, read.scope) {
			continue
		}
		arguments := t.list(read.node, .arguments) or { continue }
		if reads_string && arguments.len == 1 {
			findings << Finding{
				stmt:       c.es_tree_position(t, read.node)
				message_id: 'consistent-json-file-read/string'
				has_fix:    true
				fix:        c.ucjfr_add_encoding(ctx, arguments[0]) or { continue }
			}
			continue
		}
		if arguments.len != 2 {
			continue
		}
		options := arguments[1]
		if reads_string {
			if !c.ucjfr_is_buffer_encoding(mut ctx, options) {
				continue
			}
			range := unb_node_range(t, options)
			// The options become a literal: a comment inside them would be lost.
			can_fix := tokens.comments_inside(range.start, range.end).len == 0
			findings << Finding{
				stmt:       c.es_tree_position(t, options)
				message_id: 'consistent-json-file-read/string'
				has_fix:    can_fix
				fix:        if can_fix {
					fix_replace_range(range.start, range.end, "'utf8'")
				} else {
					Fix{}
				}
			}
		} else if c.ucjfr_is_utf8_encoding(mut ctx, options) {
			findings << Finding{
				stmt:       c.es_tree_position(t, options)
				message_id: 'consistent-json-file-read/buffer'
				has_fix:    true
				fix:        c.unb_remove_argument(t, tokens, options) or { continue }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// UcjfrRead is what an argument is, and the scope it is looked for in.
struct UcjfrRead {
	node  int
	scope int
}

// ucjfr_declaration ports getIdentifierDeclaration: the node, or the initializer of the variable it
// names when nothing else uses it.
fn (mut c Checker) ucjfr_declaration(ctx &UnCtx, from int, scope int, depth int) ?UcjfrRead {
	t := ctx.t
	mut node := from
	for t.typ(node) == .await_expression {
		node = t.node(node, .argument)?
	}
	if t.typ(node) != .identifier {
		return UcjfrRead{node, scope}
	}
	tree := c.scope_tree(ctx.root)
	v := tree.find_variable(scope, t.string_of(node, .name)?, t.nodes[node].start)
	if v < 0 || depth > 1000 {
		return none
	}
	variable := &tree.variables[v]
	if variable.identifiers.len != 1 || variable.references.len != 2 {
		return none
	}
	identifier := c.es_index_of(t, variable.identifiers[0])?
	declarator := t.nodes[identifier].parent
	if !un_is_type(t, declarator, .variable_declarator)
		|| (t.node(declarator, .id) or { -1 }) != identifier {
		return none
	}
	return c.ucjfr_declaration(ctx, t.node(declarator, .init)?, variable.scope, depth + 1)
}

// ucjfr_is_read ports isJsonReadFileCall.
fn (mut c Checker) ucjfr_is_read(ctx &UnCtx, node int, scope int) bool {
	t := ctx.t
	if t.typ(node) != .call_expression || (t.flag(node, .optional) or { false }) {
		return false
	}
	arguments := t.list(node, .arguments) or { return false }
	if arguments.len !in [1, 2] || arguments.any(t.typ(it) == .spread_element) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	method := if name := c.ucjfr_named_import(ctx, callee, scope) {
		name
	} else {
		if t.typ(callee) != .member_expression || (t.flag(callee, .optional) or { false }) {
			return false
		}
		c.un_property_name_in(t, callee) or { return false }
	}
	return method in ['readFile', 'readFileSync']
}

// ucjfr_named_import ports getNamedReadFileImport: `import {readFileSync} from 'node:fs'`.
fn (mut c Checker) ucjfr_named_import(ctx &UnCtx, node int, scope int) ?string {
	t := ctx.t
	if t.typ(node) != .identifier {
		return none
	}
	tree := c.scope_tree(ctx.root)
	v := tree.find_variable(scope, t.string_of(node, .name)?, t.nodes[node].start)
	if v < 0 {
		return none
	}
	for def in tree.variables[v].defs {
		if def.kind != .import_binding {
			continue
		}
		name := c.es_index_of(t, def.name) or { continue }
		specifier := t.nodes[name].parent
		if !un_is_type(t, specifier, .import_specifier) {
			continue
		}
		source := t.node(t.nodes[specifier].parent, .source) or { continue }
		if (un_static_string_value(t, source) or { '' }) in ucjfr_import_sources {
			return t.string_of(t.node(specifier, .imported)?, .name)
		}
	}
	return none
}

// ucjfr_add_encoding ports addUtf8Encoding: after the parentheses of the argument.
fn (c &Checker) ucjfr_add_encoding(ctx &UnCtx, argument int) ?Fix {
	parentheses := c.un_parentheses(ctx.t, ctx.tokens, argument)
	end := if parentheses.len > 0 { parentheses.last().end } else { ctx.t.nodes[argument].end }
	after := ctx.tokens.after(end, false)?
	return if c.token_is(after, ',') {
		fix_insert_at(after.end, " 'utf8'")
	} else {
		fix_insert_at(end, ", 'utf8'")
	}
}

// ---- the encoding

// ucjfr_is_utf8_encoding ports isUtf8Encoding.
fn (mut c Checker) ucjfr_is_utf8_encoding(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if c.ucjfr_has_encoding_accessor(mut ctx, node, []) {
		return false
	}
	if t.typ(node) == .object_expression {
		properties := t.list(node, .properties) or { []int{} }
		if properties.len == 1 && t.typ(properties[0]) == .property
			&& (c.un_property_name_in(t, properties[0]) or { '' }) == 'encoding' {
			if value := t.node(properties[0], .value) {
				if ucjfr_is_utf8(c.un_static_value_if_no_side_effects(mut ctx, value) or {
					StaticValue{}
				}.value) {
					return true
				}
			}
		}
	}
	result := c.un_static_value_if_no_side_effects(mut ctx, node) or { return false }
	return ucjfr_is_utf8(result.value)
		|| ucjfr_is_utf8(ucjfr_single_encoding(result.value) or { return false })
}

// ucjfr_is_buffer_encoding ports isBufferEncoding.
fn (mut c Checker) ucjfr_is_buffer_encoding(mut ctx UnCtx, node int) bool {
	if c.ucjfr_has_encoding_accessor(mut ctx, node, []) {
		return false
	}
	result := c.un_static_value_if_no_side_effects(mut ctx, node) or { return false }
	return ucjfr_is_nullish(result.value)
		|| ucjfr_is_nullish(ucjfr_single_encoding(result.value) or { return false })
}

fn ucjfr_is_nullish(value JsAny) bool {
	return value.kind in [.undefined_, .null_, .hole_]
}

fn ucjfr_is_utf8(value JsAny) bool {
	return value.kind == .string_
		&& unweb_js_lower(js_string_text(value)) in ['utf8', 'utf-8']
}

// ucjfr_single_encoding is the encoding of an object that only has that.
fn ucjfr_single_encoding(value JsAny) ?JsAny {
	if !stv_is_object(value) || value.kind == .function_ {
		return none
	}
	mut r := JsRealm{}
	keys, _ := r.enumerable(value)?
	r.own(js_ref(value), 'encoding')?
	return if keys.len == 1 { r.get(value, 'encoding')? } else { none }
}

// ucjfr_has_encoding_accessor ports hasEncodingAccessor: `Object.defineProperty(options, 'encoding',
// {get…})` for the options an identifier names, or for a constant that is them.
fn (mut c Checker) ucjfr_has_encoding_accessor(mut ctx UnCtx, node int, visited []int) bool {
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, node)
	if v < 0 || v in visited {
		return false
	}
	mut variables := visited.clone()
	variables << v
	tree := c.scope_tree(ctx.root)
	for r in tree.variables[v].references {
		if tree.references[r].virtual {
			continue
		}
		identifier := c.es_index_of(t, tree.references[r].identifier) or { continue }
		parent := t.nodes[identifier].parent
		if parent < 0 {
			continue
		}
		if t.typ(parent) == .call_expression {
			if c.ucjfr_defines_accessor(mut ctx, parent, identifier) {
				return true
			}
			continue
		}
		if t.typ(parent) != .variable_declarator || (t.node(parent, .init) or { -1 }) != identifier {
			continue
		}
		id := t.node(parent, .id) or { continue }
		declaration := t.nodes[parent].parent
		if t.typ(id) == .identifier && un_is_type(t, declaration, .variable_declaration)
			&& (t.string_of(declaration, .kind) or { '' }) == 'const'
			&& c.ucjfr_has_encoding_accessor(mut ctx, id, variables) {
			return true
		}
	}
	return false
}

fn (mut c Checker) ucjfr_defines_accessor(mut ctx UnCtx, call int, identifier int) bool {
	t := ctx.t
	callee := t.node(call, .callee) or { return false }
	arguments := t.list(call, .arguments) or { return false }
	if t.typ(callee) != .member_expression || arguments.len < 2 || arguments[0] != identifier {
		return false
	}
	object := t.node(callee, .object) or { return false }
	if t.typ(object) != .identifier || (t.string_of(object, .name) or { '' }) != 'Object' {
		return false
	}
	method := c.un_property_name_in(t, callee) or { return false }
	if method == 'defineProperty' {
		name := c.un_static_value_if_no_side_effects(mut ctx, arguments[1]) or { return false }
		return name.value.kind == .string_ && js_string_text(name.value) == 'encoding'
			&& arguments.len > 2 && c.ucjfr_is_accessor(t, arguments[2])
	}
	if method != 'defineProperties' || t.typ(arguments[1]) != .object_expression {
		return false
	}
	for property in t.list(arguments[1], .properties) or { return false } {
		if t.typ(property) == .property
			&& (c.un_property_name_in(t, property) or { '' }) == 'encoding'
			&& c.ucjfr_is_accessor(t, t.node(property, .value) or { continue }) {
			return true
		}
	}
	return false
}

// ucjfr_is_accessor ports hasAccessorDescriptor.
fn (mut c Checker) ucjfr_is_accessor(t &estree.EsTree, descriptor int) bool {
	if t.typ(descriptor) != .object_expression {
		return false
	}
	for property in t.list(descriptor, .properties) or { return false } {
		if t.typ(property) == .property
			&& (c.un_property_name_in(t, property) or { '' }) in ['get', 'set'] {
			return true
		}
	}
	return false
}
