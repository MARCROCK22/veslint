module rules

import estree
import time
import tsgo { SymbolResponse, TypeResponse }

// Port of the `unicorn/no-unsafe-buffer-conversion` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unubuf_messages = {
	'no-unsafe-buffer-conversion/error':      'Preserve `byteOffset` and `byteLength` when converting an ArrayBuffer view through `.buffer`.'
	'no-unsafe-buffer-conversion/suggestion': 'Preserve `byteOffset` and `byteLength`.'
}

const unubuf_array_buffer_types = ['ArrayBuffer', 'SharedArrayBuffer', 'ArrayBufferLike']

// unubuf_bytes_per_element is bytesPerElementByTypedArrayConstructor, 0 for another name.
fn unubuf_bytes_per_element(name string) int {
	return match name {
		'Int8Array', 'Uint8Array', 'Uint8ClampedArray' { 1 }
		'Int16Array', 'Uint16Array', 'Float16Array' { 2 }
		'Int32Array', 'Uint32Array', 'Float32Array' { 4 }
		'Float64Array', 'BigInt64Array', 'BigUint64Array' { 8 }
		else { 0 }
	}
}

// ---- the types

// UnubufTypeInfo is what typeInfo gives.
struct UnubufTypeInfo {
	should_report bool
	can_suggest   bool
}

const unubuf_yes = UnubufTypeInfo{
	should_report: true
	can_suggest:   true
}
const unubuf_no = UnubufTypeInfo{}

// unubuf_property_type ports getTypePropertyType.
fn (mut c Checker) unubuf_property_type(typ TypeResponse, name string) !TypeResponse {
	mut property := c.property(typ, name)!
	if property.is_null() {
		apparent := c.apparent_of(typ)!
		if apparent.is_null() {
			return TypeResponse{}
		}
		property = c.property(apparent, name)!
	}
	return if property.is_null() { TypeResponse{} } else { c.symbol_type(property.id)! }
}

// unubuf_constraint is the base constraint of the type when it is another type, or a null type.
fn (mut c Checker) unubuf_constraint(typ TypeResponse) !TypeResponse {
	constraint := c.base_constraint(typ)!
	return if constraint.is_null() || constraint.id == typ.id { TypeResponse{} } else { constraint }
}

// unubuf_is_array_buffer ports isArrayBufferLikeType.
fn (mut c Checker) unubuf_is_array_buffer(typ TypeResponse) !bool {
	constraint := c.unubuf_constraint(typ)!
	if !constraint.is_null() {
		return c.unubuf_is_array_buffer(constraint)!
	}
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if !c.unubuf_is_array_buffer(member)! {
				return false
			}
		}
		return true
	}
	symbol := c.unb_type_symbol(typ)!
	return c.unc_is_default_library_symbol(symbol)! && symbol.name in unubuf_array_buffer_types
}

// unubuf_is_number ports isNumberType.
fn (mut c Checker) unubuf_is_number(typ TypeResponse) !bool {
	constraint := c.unubuf_constraint(typ)!
	if !constraint.is_null() {
		return c.unubuf_is_number(constraint)!
	}
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if !c.unubuf_is_number(member)! {
				return false
			}
		}
		return true
	}
	return typ.intrinsic_name == 'number'
}

// unubuf_buffer_info ports getBufferTypeInfo: a type `Buffer` with the properties of a view, or without
// any of them.
fn (mut c Checker) unubuf_buffer_info(typ TypeResponse, allow_opaque bool) !UnubufTypeInfo {
	mut symbol := SymbolResponse{}
	if typ.alias_symbol != 0 {
		symbol = c.alias_symbol_of(typ)!
	}
	if symbol.is_null() {
		symbol = c.symbol_of(typ)!
	}
	if symbol.is_null() || symbol.name != 'Buffer' {
		return unubuf_no
	}
	buffer := c.unubuf_property_type(typ, 'buffer')!
	offset := c.unubuf_property_type(typ, 'byteOffset')!
	length := c.unubuf_property_type(typ, 'byteLength')!
	if buffer.is_null() && offset.is_null() && length.is_null() {
		return UnubufTypeInfo{
			should_report: allow_opaque
		}
	}
	if buffer.is_null() || offset.is_null() || length.is_null() {
		return unubuf_no
	}
	is_view := c.unubuf_is_array_buffer(buffer)! && c.unubuf_is_number(offset)!
		&& c.unubuf_is_number(length)!
	return if is_view { unubuf_yes } else { unubuf_no }
}

// unubuf_view_info ports getArrayBufferViewTypeInfo.
fn (mut c Checker) unubuf_view_info(typ TypeResponse) !UnubufTypeInfo {
	if unc_is_unknown_type(typ) {
		return unubuf_yes
	}
	if typ.flags & type_flag_union != 0 {
		members := c.members_of(typ)!.filter(!unc_is_nullish_type(it))
		if members.len == 0 {
			return unubuf_no
		}
		mut should_report := true
		mut can_suggest := true
		for member in members {
			info := c.unubuf_view_info(member)!
			should_report = should_report && info.should_report
			can_suggest = can_suggest && info.can_suggest
		}
		return UnubufTypeInfo{
			should_report: should_report
			can_suggest:   can_suggest
		}
	}
	constraint := c.unubuf_constraint(typ)!
	if !constraint.is_null() {
		return c.unubuf_view_info(constraint)!
	}
	if unc_is_nullish_type(typ) {
		return unubuf_no
	}
	is_intersection := typ.flags & type_flag_intersection != 0
	parts := if is_intersection { c.members_of(typ)! } else { [typ] }
	for part in parts {
		for base in c.unb_ts_base_types(part)! {
			info := c.unubuf_view_info(base)!
			if info.should_report {
				return info
			}
		}
		symbol := c.unb_type_symbol(part)!
		if c.unc_is_default_library_symbol(symbol)! && (unubuf_bytes_per_element(symbol.name) > 0
			|| symbol.name in ['DataView', 'ArrayBufferView']) {
			return unubuf_yes
		}
		info := c.unubuf_buffer_info(part, !is_intersection)!
		if info.should_report {
			return info
		}
	}
	return unubuf_no
}

// ---- the arguments

// unubuf_is_member: `node` is `object.name`, for the object of the view.
fn (mut c Checker) unubuf_is_member(t &estree.EsTree, node int, view int, properties []string) bool {
	return un_is_member(t, node, properties: properties, computed: false)
		&& c.un_is_same_reference(t, unternary_node(t, node, .object), view)
}

// unubuf_is_undefined ports isGlobalUndefined.
fn (mut c Checker) unubuf_is_undefined(ctx &UnCtx, node int) bool {
	return unternary_name(ctx.t, node) == 'undefined'
		&& c.unb_is_global_identifier(ctx.root, ctx.t, node)
}

// unubuf_is_unsafe_offset ports isKnownUnsafeByteOffset.
fn (mut c Checker) unubuf_is_unsafe_offset(ctx &UnCtx, node int, view int) bool {
	return unb_is_number_literal_of(ctx.t, node, 0) || c.unubuf_is_undefined(ctx, node)
		|| c.unubuf_is_member(ctx.t, node, view, ['byteLength', 'length'])
}

// unubuf_is_unsafe_length ports isKnownUnsafeByteLength.
fn (mut c Checker) unubuf_is_unsafe_length(ctx &UnCtx, node int, view int) bool {
	t := ctx.t
	return c.unubuf_is_undefined(ctx, node)
		|| (un_is_member(t, node, properties: ['byteLength'], computed: false)
			&& c.unubuf_is_member(t, unternary_node(t, node, .object), view, ['buffer']))
}

// unubuf_divided_element is the size of the elements in `view.byteLength / X.BYTES_PER_ELEMENT` for the
// view, 0 for another expression.
fn (mut c Checker) unubuf_divided_element(t &estree.EsTree, node int, view int) int {
	if !un_is_type(t, node, .binary_expression) || unternary_operator(t, node) != '/'
		|| !c.unubuf_is_member(t, unternary_node(t, node, .left), view, ['byteLength']) {
		return 0
	}
	right := unternary_node(t, node, .right)
	if !un_is_member(t, right, properties: ['BYTES_PER_ELEMENT'], computed: false) {
		return 0
	}
	return unubuf_bytes_per_element(unternary_name(t, unternary_node(t, right, .object)))
}

// UnubufView is what getBufferViewInfo gives.
struct UnubufView {
	view        int
	is_optional bool
	can_suggest bool
}

// unubuf_buffer_view ports getBufferViewInfo: the view of `view.buffer`.
fn (mut c Checker) unubuf_buffer_view(ctx &UnCtx, from int) ?UnubufView {
	t := ctx.t
	node := if un_is_type(t, from, .chain_expression) {
		unternary_node(t, from, .expression)
	} else {
		from
	}
	if !un_is_member(t, node, properties: ['buffer'], computed: false) {
		return none
	}
	view := unternary_node(t, node, .object)
	mut info := unubuf_yes
	if typ := c.un_ts_type(ctx, view) {
		info = c.unubuf_view_info(typ) or { unubuf_yes }
	}
	if !info.should_report {
		return none
	}
	return UnubufView{
		view:        view
		is_optional: unternary_flag(t, node, .optional)
		can_suggest: info.can_suggest
	}
}

// ---- the problems

// unubuf_problem ports createProblem.
fn (c &Checker) unubuf_problem(ctx &UnCtx, node int, view int, replacement string, can_suggest bool) !Finding {
	t := ctx.t
	start, end := t.nodes[node].start, t.nodes[node].end
	mut suggestions := []Suggestion{}
	if can_suggest && ctx.tokens.comments_inside(start, end).len == 0
		&& !unb_has_side_effect(t, view, true) {
		_, suggestion := c.suggestion('no-unsafe-buffer-conversion/suggestion', map[string]string{}, [
			fix_replace_range(start, end, replacement),
		])!
		suggestions << suggestion
	}
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'no-unsafe-buffer-conversion/error'
		suggestions: suggestions
	}
}

// unubuf_view_text ports getViewText.
fn (c &Checker) unubuf_view_text(ctx &UnCtx, view int) string {
	text := c.un_text(ctx.t, view)
	return if c.unb_member_object_needs_parens(ctx.t, ctx.tokens, view, -1) {
		'(${text})'
	} else {
		text
	}
}

// unubuf_typed_array ports getTypedArrayProblem (one problem or none).
fn (mut c Checker) unubuf_typed_array(ctx &UnCtx, node int) ![]Finding {
	t := ctx.t
	callee := unternary_node(t, node, .callee)
	name := unternary_name(t, callee)
	bytes := unubuf_bytes_per_element(name)
	if bytes == 0 || !c.unb_is_global_identifier(ctx.root, t, callee) {
		return []
	}
	arguments := unternary_arguments(t, node)
	buffer_view := c.unubuf_buffer_view(ctx, arguments[0]) or { return [] }
	view := buffer_view.view
	if arguments.len > 2 {
		is_byte_length := c.unubuf_is_member(t, arguments[2], view, ['byteLength'])
		divided := c.unubuf_divided_element(t, arguments[2], view)
		// isSafeTypedArrayLength
		has_safe_length := if bytes == 1 { is_byte_length } else { divided == bytes }
		if has_safe_length && c.unubuf_is_member(t, arguments[1], view, ['byteOffset']) {
			return []
		}
		has_unsafe_length := !has_safe_length && (c.unubuf_is_unsafe_length(ctx, arguments[2], view)
			|| is_byte_length || (divided > 0 && divided != bytes))
		if !has_unsafe_length && !c.unubuf_is_unsafe_offset(ctx, arguments[1], view) {
			return []
		}
	}
	text := c.unubuf_view_text(ctx, view)
	length := if bytes == 1 {
		'${text}.byteLength'
	} else {
		'${text}.byteLength / ${name}.BYTES_PER_ELEMENT'
	}
	return [
		c.unubuf_problem(ctx, node, view, 'new ${name}(${text}.buffer, ${text}.byteOffset, ${length})',
			buffer_view.can_suggest && !buffer_view.is_optional)!,
	]
}

// unubuf_buffer_from ports getBufferFromProblem (one problem or none).
fn (mut c Checker) unubuf_buffer_from(mut ctx UnCtx, node int) ![]Finding {
	t := ctx.t
	callee := unternary_node(t, node, .callee)
	if !un_is_method_call(t, node,
		methods:           ['from']
		minimum_arguments: 1
		maximum_arguments: 3
		computed:          false
	) || !c.upsp_is_buffer_reference(mut ctx, unternary_node(t, callee, .object)) {
		return []
	}
	arguments := unternary_arguments(t, node)
	buffer_view := c.unubuf_buffer_view(ctx, arguments[0]) or { return [] }
	view := buffer_view.view
	if arguments.len > 2 {
		if c.unubuf_is_member(t, arguments[1], view, ['byteOffset'])
			&& c.unubuf_is_member(t, arguments[2], view, ['byteLength']) {
			return []
		}
		if !c.unubuf_is_unsafe_offset(ctx, arguments[1], view)
			&& !c.unubuf_is_unsafe_length(ctx, arguments[2], view)
			&& c.unubuf_divided_element(t, arguments[2], view) <= 1 {
			return []
		}
	}
	text := c.unubuf_view_text(ctx, view)
	return [
		c.unubuf_problem(ctx, node, view, '${c.un_text(t, callee)}(${text}.buffer, ${text}.byteOffset, ${text}.byteLength)',
			buffer_view.can_suggest && !buffer_view.is_optional && !unternary_flag(t, node, .optional))!,
	]
}

// unubuf_slice ports getArrayBufferSliceProblem (one problem or none).
fn (mut c Checker) unubuf_slice(ctx &UnCtx, node int) ![]Finding {
	t := ctx.t
	if !un_is_method_call(t, node, methods: ['slice'], maximum_arguments: 2, computed: false) {
		return []
	}
	callee := unternary_node(t, node, .callee)
	buffer_view := c.unubuf_buffer_view(ctx, unternary_node(t, callee, .object)) or { return [] }
	view := buffer_view.view
	arguments := unternary_arguments(t, node)
	if arguments.len > 1 {
		start, end := arguments[0], arguments[1]
		has_safe_start := c.unubuf_is_member(t, start, view, ['byteOffset'])
		// isSafeSliceEnd
		if has_safe_start && un_is_type(t, end, .binary_expression)
			&& unternary_operator(t, end) == '+'
			&& c.unubuf_is_member(t, unternary_node(t, end, .left), view, ['byteOffset'])
			&& c.unubuf_is_member(t, unternary_node(t, end, .right), view, ['byteLength']) {
			return []
		}
		has_unsafe_end := (has_safe_start && c.unubuf_is_member(t, end, view, ['byteLength']))
			|| c.unubuf_is_unsafe_length(ctx, end, view)
		if !has_unsafe_end && !c.unubuf_is_unsafe_offset(ctx, start, view) {
			return []
		}
	}
	text := c.unubuf_view_text(ctx, view)
	return [
		c.unubuf_problem(ctx, node, view, '${c.un_text(t, callee)}(${text}.byteOffset, ${text}.byteOffset + ${text}.byteLength)',
			buffer_view.can_suggest && !buffer_view.is_optional && !unternary_flag(t, node, .optional))!,
	]
}

fn (mut c Checker) lint_unicorn_no_unsafe_buffer_conversion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if un_is_new(t, node, minimum_arguments: 1, maximum_arguments: 3) {
			stats.checked++
			findings << c.unubuf_typed_array(ctx, node)!
		} else if t.typ(node) == .call_expression {
			stats.checked++
			mut problems := c.unubuf_buffer_from(mut ctx, node)!
			if problems.len == 0 {
				problems = c.unubuf_slice(ctx, node)!
			}
			findings << problems
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
