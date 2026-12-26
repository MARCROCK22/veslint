module rules

import estree
import json2
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-options-parameter` rule of eslint-plugin-unicorn 81.0.2, with its
// option `checkWithoutOptionsObject`.

const upopp_messages = {
	'prefer-options-parameter': 'Prefer an options object over optional positional parameters.'
}

const upopp_non_record_library_types = ['ArrayLike', 'AsyncIterable', 'AsyncIterator', 'Iterable',
	'Iterator', 'Map', 'Promise', 'PromiseLike', 'ReadonlyMap', 'ReadonlySet', 'ReadonlySetLike',
	'Set']

fn upopp_options(options []json2.Any) !bool {
	return option_object(unicorn_prefer_options_parameter, options, [
		'checkWithoutOptionsObject',
	])!.bool_value('checkWithoutOptionsObject')!
}

fn (mut c Checker) lint_unicorn_prefer_options_parameter(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	check_without := upopp_options(c.rule_options(unicorn_prefer_options_parameter))!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.function_declaration, .function_expression, .arrow_function_expression,
			.ts_call_signature_declaration, .ts_construct_signature_declaration, .ts_constructor_type,
			.ts_declare_function, .ts_empty_body_function_expression, .ts_function_type,
			.ts_method_signature] || c.svelte_wrapper_function(t, node) {
			continue
		}
		stats.checked++
		parameters := t.list(node, .params) or { continue }
		// Without two optional parameters, or one before the last, nothing below could report.
		if parameters.len < 2 || !parameters.any(upopp_is_optional(t, it)) {
			continue
		}
		has_options := c.upopp_is_options_parameter(root, t, parameters.last(), abs_path, mut stats)!
		if !has_options && !check_without {
			continue
		}
		last := parameters.len - if has_options { 2 } else { 1 }
		mut index := last
		for index >= 0 && upopp_is_optional(t, parameters[index]) {
			index--
		}
		if last - index < if has_options { 1 } else { 2 } {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, parameters[index + 1])
			message_id: 'prefer-options-parameter'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upopp_is_optional ports isOptionalParameter.
fn upopp_is_optional(t &estree.EsTree, parameter int) bool {
	return match t.typ(parameter) {
		.identifier { t.flag(parameter, .optional) or { false } }
		.assignment_pattern { un_is_type(t, t.node(parameter, .left) or { -1 }, .identifier) }
		else { false }
	}
}

// upopp_is_record_annotation ports isRecordTypeAnnotation.
fn upopp_is_record_annotation(t &estree.EsTree, annotation int) bool {
	if annotation < 0 {
		return false
	}
	match t.typ(annotation) {
		.ts_union_type {
			types := (t.list(annotation, .types) or { []int{} }).filter(t.typ(it) != .ts_undefined_keyword)
			return types.len > 0 && types.all(upopp_is_record_annotation(t, it))
		}
		.ts_intersection_type {
			return (t.list(annotation, .types) or { []int{} }).all(upopp_is_record_annotation(t,
				it))
		}
		.ts_type_literal {
			members := t.list(annotation, .members) or { []int{} }
			return members.len > 0 && members.all(t.typ(it) in [
				.ts_property_signature,
				.ts_method_signature,
				.ts_index_signature,
			])
		}
		else {
			return false
		}
	}
}

// upopp_is_options_parameter ports isOptionsParameter: the parameter is an object of options.
fn (mut c Checker) upopp_is_options_parameter(root C.vt_node, t &estree.EsTree, parameter int, abs_path string, mut stats Stats) !bool {
	has_default := t.typ(parameter) == .assignment_pattern
	binding := if has_default { t.node(parameter, .left) or { return false } } else { parameter }
	if t.typ(binding) == .object_pattern {
		return true
	}
	if t.typ(binding) != .identifier {
		return false
	}
	if annotation := t.node(binding, .type_annotation) {
		if upopp_is_record_annotation(t, t.node(annotation, .type_annotation) or { -1 }) {
			return true
		}
	}
	if has_default {
		default_value := un_unwrap_ts_expression(t, t.node(parameter, .right) or { return false })
		if t.typ(default_value) == .object_expression {
			return true
		}
		if initializer := c.un_const_initializer(root, t, default_value) {
			if t.typ(un_unwrap_ts_expression(t, initializer)) == .object_expression {
				return true
			}
		}
		if result := c.unb_static_value_if_no_side_effects(root, t, default_value) {
			// A plain object, or one whose prototype is null.
			if stv_is_object(result.value) {
				mut r := JsRealm{}
				prototype := r.proto(js_ref(result.value))
				if prototype.is_null()
					|| js_same_ref(prototype, js_builtin_ref('Object.prototype')) {
					return true
				}
			}
		}
	}
	typ := c.unb_type_of(t, binding, abs_path, mut stats) or { return false }
	return c.upopp_is_record_type(typ)!
}

// upopp_is_known_non_record ports isKnownNonRecordType.
fn (mut c Checker) upopp_is_known_non_record(typ TypeResponse, mut visited []int) !bool {
	if typ.id in visited {
		return false
	}
	visited << typ.id
	if c.is_array(typ)! || c.is_tuple(typ)! {
		return true
	}
	if typ.symbol != 0 {
		symbol := c.symbol_of(typ)!
		if symbol.name in upopp_non_record_library_types && c.unc_is_default_library_symbol(symbol)! {
			return true
		}
	}
	bases := if typ.flags & type_flag_intersection != 0 {
		c.members_of(typ)!
	} else {
		c.unb_ts_base_types(typ)!
	}
	for base in bases {
		if c.upopp_is_known_non_record(base, mut visited)! {
			return true
		}
	}
	return false
}

// upopp_is_record_type ports isRecordType.
fn (mut c Checker) upopp_is_record_type(typ TypeResponse) !bool {
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		types := c.members_of(typ)!.filter(it.intrinsic_name != 'undefined')
		for member in types {
			if !c.upopp_is_record_type(member)! {
				return false
			}
		}
		return types.len > 0
	}
	if typ.flags != type_flag_object || typ.symbol == 0 {
		return false
	}
	mut visited := []int{}
	if c.upopp_is_known_non_record(typ, mut visited)!
		|| c.signatures_of(typ, signature_kind_call)!.len > 0
		|| c.signatures_of(typ, signature_kind_construct)!.len > 0 {
		return false
	}
	symbol := c.symbol_of(typ)!
	// An instance of a class, and a native type such as Date, has a value that constructs it.
	if symbol.value_declaration != '' {
		value := c.symbol_type(symbol.id)!
		if !value.is_null() && c.signatures_of(value, signature_kind_construct)!.len > 0 {
			return false
		}
	}
	return c.properties(typ)!.len > 0 || c.index_infos(typ.id)!.len > 0
}
