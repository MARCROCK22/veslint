module rules

import estree
import math
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-unsafe-json-serialization` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions. Like unicorn's, it reads types when the parser has a program.

const unujs_messages = {
	'no-unsafe-json-serialization':        '`{{method}}()` cannot faithfully serialize {{type}} values.'
	'no-unsafe-json-serialization/array':  'Convert the {{type}} to an array.'
	'no-unsafe-json-serialization/object': 'Convert the Map to an object (requires string keys).'
	'no-unsafe-json-serialization/string': 'Convert the BigInt to a string.'
}

// UnujsOptions is what a value is checked with: the only names a replacer keeps, whether `undefined` is
// fine there, and the nodes the value is in.
struct UnujsOptions {
	has_names       bool
	names           []string
	allow_undefined bool
	visited         []int
}

fn (mut c Checker) lint_unicorn_no_unsafe_json_serialization(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			objects:           ['JSON', 'Response']
			minimum_arguments: 1
			maximum_arguments: 3
		) {
			continue
		}
		callee := t.node(node, .callee) or { continue }
		object := t.node(callee, .object) or { continue }
		if !c.unb_is_global_identifier(root, t, object) {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		name := c.un_property_name_in(t, callee) or { continue }
		method := '${t.string_of(object, .name) or { continue }}.${name}'
		if method != 'JSON.stringify' && (method != 'Response.json' || arguments.len > 2) {
			continue
		}
		mut kept := []string{}
		mut has_names := false
		if method == 'JSON.stringify' && arguments.len > 1 {
			replacer := c.un_static_value_if_no_side_effects(mut ctx, arguments[1]) or { continue }
			if stv_typeof(replacer.value) == 'function' {
				continue
			}
			if replacer.value.kind == .array_ {
				has_names = true
				for element in js_elements(replacer.value) {
					if element.kind in [.string_, .number_] {
						kept << js_any_string_value(element) or { continue }
					}
				}
			}
		}
		for problem in c.unujs_problems(mut ctx, arguments[0], UnujsOptions{
			has_names: has_names
			names:     kept
		}) {
			mut data := problem.data.clone()
			data['method'] = method
			findings << Finding{
				...problem
				data: data
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unujs_problems ports getProblems.
fn (mut c Checker) unujs_problems(mut ctx UnCtx, original int, o UnujsOptions) []Finding {
	t := ctx.t
	node := un_unwrap_ts_expression(t, original)
	if node in o.visited {
		return []
	}
	mut visited := o.visited.clone()
	visited << node
	mut findings := []Finding{}
	if t.typ(node) == .array_expression {
		for element in t.list(node, .elements) or { []int{} } {
			if element >= 0 && t.typ(element) != .spread_element {
				findings << c.unujs_problems(mut ctx, element, UnujsOptions{
					...o
					allow_undefined: false
					visited:         visited
				})
			}
		}
		return findings
	}
	if t.typ(node) == .object_expression {
		// Spreads, unknown and repeated keys, and the hooks of the serialization can change it.
		properties := t.list(node, .properties) or { []int{} }
		mut keys := []string{}
		for property in properties {
			if t.typ(property) != .property {
				return []
			}
			name := c.un_property_name_in(t, property) or { return [] }
			if name in ['toJSON', '__proto__'] || name in keys {
				return []
			}
			keys << name
		}
		for i, property in properties {
			if (t.string_of(property, .kind) or { '' }) == 'init'
				&& (!o.has_names || keys[i] in o.names) {
				findings << c.unujs_problems(mut ctx, t.node(property, .value) or { continue },
					UnujsOptions{
						...o
						allow_undefined: true
						visited:         visited
					})
			}
		}
		return findings
	}
	kind := c.unujs_unsafe_type(mut ctx, original)
	if kind != '' {
		return if kind != 'undefined' || !o.allow_undefined {
			[c.unujs_problem(ctx, original, kind)]
		} else {
			[]Finding{}
		}
	}
	initializer := c.un_const_initializer(ctx.root, t, node) or { return [] }
	problems := c.unujs_problems(mut ctx, initializer, UnujsOptions{
		...o
		visited: visited
	})
	// The place is where it is serialized, and no suggestion changes a shared initializer.
	return if problems.len > 0 {
		[
			Finding{
				stmt:       c.es_tree_position(t, original)
				message_id: 'no-unsafe-json-serialization'
				data:       problems[0].data
			},
		]
	} else {
		[]Finding{}
	}
}

// unujs_problem ports getProblem.
fn (mut c Checker) unujs_problem(ctx &UnCtx, node int, kind string) Finding {
	t := ctx.t
	conversions := match kind {
		'Map' { ['array:Array.from', 'object:Object.fromEntries'] }
		'Set' { ['array:Array.from'] }
		'BigInt' { ['string:String'] }
		else { []string{} }
	}
	data := {
		'type': kind
	}
	start, end := c.un_parenthesized_range(t, ctx.tokens, node)
	parent := t.nodes[node].parent
	mut suggestions := []Suggestion{}
	for conversion in conversions {
		mut replacement := '${conversion.all_after(':')}(${c.unb_call_argument_text(t, ctx.tokens, node)})'
		if un_is_type(t, parent, .property) && (t.flag(parent, .shorthand) or { false }) {
			replacement = '${c.un_text(t, node)}: ${replacement}'
		}
		suggestions << Suggestion{
			message_id: 'no-unsafe-json-serialization/' + conversion.all_before(':')
			data:       data
			fix:        fix_replace_range(start, end, replacement)
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'no-unsafe-json-serialization'
		data:        data
		suggestions: suggestions
	}
}

// unujs_unsafe_type ports getUnsafeType, '' for a value that JSON can represent or is not known.
fn (mut c Checker) unujs_unsafe_type(mut ctx UnCtx, from int) string {
	t := ctx.t
	for name, options in {
		'Map':     unc_map_options()
		'Set':     unc_set_options()
		'WeakMap': unc_weak_map_options()
		'WeakSet': unc_weak_set_options()
	} {
		if c.unb_is_target(t, from, options, mut ctx.types) {
			return name
		}
	}
	if c.un_is_bigint(mut ctx, from, unb_bigint_options()) {
		return 'BigInt'
	}
	if c.unb_is_target(t, from, UnbTypeOptions{
		family:                 .builtin
		target_node_hook:       unujs_is_function_node
		target_annotation_hook: unujs_is_function_annotation
		target_jsdoc_hook:      unujs_is_function_jsdoc
		target_type_hook:       unujs_is_function_type
	}, mut ctx.types) {
		return 'function'
	}
	if c.unb_is_target(t, from, UnbTypeOptions{
		family:                 .builtin
		target_type_names:      ['symbol']
		target_call_names:      ['Symbol']
		target_node_hook:       unujs_is_symbol_node
		target_annotation_hook: unujs_is_symbol_annotation
		target_type_hook:       unujs_is_symbol_type
		static_type_hook:       unujs_static_symbol
	}, mut ctx.types) {
		return 'symbol'
	}
	if c.unb_is_reg_exp(t, from, true, mut ctx.types) {
		return 'RegExp'
	}
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .unary_expression && (t.string_of(node, .operator) or { '' }) == 'void' {
		return 'undefined'
	}
	result := c.un_static_value_if_no_side_effects(mut ctx, node) or { return '' }
	if result.value.kind in [.undefined_, .hole_] {
		return 'undefined'
	}
	return if result.value.kind == .number_ && (math.is_nan(result.value.number)
		|| math.is_inf(result.value.number, 0)) {
		'non-finite number'
	} else {
		''
	}
}

// ---- the checkers of functions and symbols

// unujs_is_function_node ports isFunctionSyntax.
fn unujs_is_function_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if unb_is_function(t, node) || t.typ(node) == .class_expression {
		return true
	}
	v := c.unb_find_variable(ctx.root, t, node)
	def := c.unb_single_definition(ctx.root, v) or { return false }
	return def.kind in [.function_name, .class_name]
		&& !unb_has_write_after_initialization(c.scope_tree(ctx.root), v)
}

fn unujs_is_function_annotation(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.ts_function_type, .ts_constructor_type]
}

fn unujs_is_function_jsdoc(typ UnbJsdocType) bool {
	return typ.kind == 'function'
}

fn unujs_is_function_type(mut c Checker, typ TypeResponse) !bool {
	return c.signatures_of(typ, signature_kind_call)!.len > 0
		|| c.signatures_of(typ, signature_kind_construct)!.len > 0
}

fn unujs_is_symbol_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return un_is_method_call(t, node, objects: ['Symbol'], methods: ['for'])
}

fn unujs_is_symbol_annotation(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .ts_symbol_keyword)
}

fn unujs_is_symbol_type(mut c Checker, typ TypeResponse) !bool {
	return typ.intrinsic_name == 'symbol' || unc_is_unique_symbol_type(typ)
}

fn unujs_static_symbol(value JsAny, t &estree.EsTree, node int) UnbKind {
	return if value.kind == .symbol_ { UnbKind.target } else { UnbKind.unknown }
}
