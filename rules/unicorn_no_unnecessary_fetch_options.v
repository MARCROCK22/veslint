module rules

import jsregexp
import time
import treesitter
import tsgo { TypeResponse }

// Port of the `unicorn/no-unnecessary-fetch-options` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes. Like unicorn's, it reads the type of the input when the parser has a
// program.

const unufo_messages = {
	'empty-options': 'Remove unnecessary empty fetch options.'
	'property':      'Remove unnecessary `{{property}}` fetch option.'
}

const unufo_request_init_properties = ['attributionReporting', 'body', 'browsingTopics', 'cache',
	'credentials', 'duplex', 'headers', 'integrity', 'keepalive', 'method', 'mode', 'priority',
	'redirect', 'referrer', 'referrerPolicy', 'signal', 'window']

// unufo_default_values are the defaults that are strings; the one of `keepalive` is false.
const unufo_default_values = {
	'cache':          'default'
	'credentials':    'same-origin'
	'integrity':      ''
	'method':         'GET'
	'mode':           'cors'
	'redirect':       'follow'
	'referrer':       'about:client'
	'referrerPolicy': ''
}

// UnufoInput is what is known of the input: with a Request, the options override those it carries.
enum UnufoInput {
	unknown
	request
	non_request
}

// UnufoProperty is an unnecessary property.
struct UnufoProperty {
	node int
	name string
}

fn (mut c Checker) lint_unicorn_no_unnecessary_fetch_options(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		is_target := match t.typ(node) {
			.call_expression {
				un_is_call(t, node, names: ['fetch'], minimum_arguments: 2, optional: false)
			}
			.new_expression {
				un_is_new(t, node, names: ['Request'], minimum_arguments: 2)
			}
			else {
				false
			}
		}
		if !is_target {
			continue
		}
		stats.checked++
		if c.unb_is_global_identifier(root, t, t.node(node, .callee) or { continue }) {
			arguments := t.list(node, .arguments) or { continue }
			findings << c.unufo_problems(mut ctx, arguments, mut stats)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unufo_problems ports getOptionsProblems.
fn (mut c Checker) unufo_problems(mut ctx UnCtx, arguments []int, mut stats Stats) ![]Finding {
	t := ctx.t
	argument := arguments[1]
	options := un_unwrap_ts_expression(t, argument)
	if t.typ(options) != .object_expression {
		return []
	}
	is_last := arguments.last() == argument
	properties := t.list(options, .properties) or { []int{} }
	if properties.len == 0 {
		if !is_last {
			return []
		}
		can_remove := c.unufo_can_remove_final_argument(ctx, argument)
		return [
			Finding{
				stmt:       c.es_tree_position(t, options)
				message_id: 'empty-options'
				has_fix:    can_remove
				fix:        if can_remove {
					c.unufo_final_argument_fix(ctx, argument)
				} else {
					Fix{}
				}
			},
		]
	}
	mut keys := []string{}
	for property in properties {
		if t.typ(property) != .property {
			return []
		}
		key := c.un_property_name_in(t, property) or { return [] }
		if key in keys {
			return []
		}
		keys << key
	}
	mut unnecessary := []UnufoProperty{}
	mut input := UnufoInput.unknown
	mut has_input := false
	for i, property in properties {
		value := t.node(property, .value) or { continue }
		result := c.unufo_static_value(mut ctx, value) or { StaticValue{} }
		mut is_unnecessary := result.found
			&& ((result.value.kind == .undefined_ && keys[i] in unufo_request_init_properties)
				|| (result.value.kind == .null_ && keys[i] == 'body'))
		if !is_unnecessary && c.unufo_is_default(ctx, keys[i], value, result) {
			if !has_input {
				input = c.unufo_input(ctx, arguments[0], mut stats)!
				has_input = true
			}
			is_unnecessary = input == .non_request
		}
		if is_unnecessary {
			unnecessary << UnufoProperty{property, keys[i]}
		}
	}
	if unnecessary.len == 0 {
		return []
	}
	mut findings := []Finding{}
	// The first problem removes all the options when they are all unnecessary.
	mut whole := []Fix{}
	if fix := c.unufo_whole_options_fix(ctx, unnecessary, options, argument, is_last) {
		whole << fix
	}
	for i, property in unnecessary {
		has_fix, fix := c.merge_fixes(if i == 0 && whole.len > 0 {
			whole
		} else {
			c.unufo_property_fixes(ctx, property.node, options)
		})!
		findings << Finding{
			stmt:       c.es_tree_position(t, t.node(property.node, .key) or { continue })
			message_id: 'property'
			data:       {
				'property': property.name
			}
			has_fix:    has_fix
			fix:        fix
		}
	}
	return findings
}

// unufo_static_value ports getStaticValueForNode.
fn (mut c Checker) unufo_static_value(mut ctx UnCtx, from int) ?StaticValue {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if unb_is_branch_expression(t, node) {
		return c.un_static_value_for_control_flow(mut ctx, node)
	}
	mut members := map[int]bool{}
	mut constants := map[int]bool{}
	if c.unb_has_potentially_mutable_member_access(ctx.root, t, node, mut members)
		|| c.unb_has_side_effectful_const_initializer(ctx.root, t, node, mut constants) {
		return c.un_static_value_if_no_side_effects(mut ctx, node)
	}
	result := c.un_static_value(t, node)
	return if result.found { result } else { none }
}

// unufo_is_default ports isEmptyHeaders and isDefaultValue: what is unnecessary when the input is not a
// Request.
fn (mut c Checker) unufo_is_default(ctx &UnCtx, name string, value int, result StaticValue) bool {
	if name == 'headers' {
		return c.unufo_is_empty_headers(ctx, value)
	}
	if !result.found {
		return false
	}
	if name == 'keepalive' {
		return result.value.kind == .boolean_ && !result.value.boolean
	}
	default_value := unufo_default_values[name] or { return false }
	if result.value.kind != .string_ {
		return false
	}
	text := stv_units_string(result.value.units)
	return if name == 'method' {
		jsregexp.upper_case(text) == default_value
	} else {
		text == default_value
	}
}

fn (mut c Checker) unufo_is_empty_headers(ctx &UnCtx, from int) bool {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	return match t.typ(node) {
		.object_expression {
			(t.list(node, .properties) or { []int{} }).len == 0
		}
		.array_expression {
			(t.list(node, .elements) or { []int{} }).len == 0
		}
		else {
			un_is_new(t, node, names: ['Headers'], arguments_length: 0)
				&& c.unb_is_global_identifier(ctx.root, t, t.node(node, .callee) or { -1 })
		}
	}
}

// ---- the input

// unufo_input ports getInputState.
fn (mut c Checker) unufo_input(ctx &UnCtx, from int, mut stats Stats) !UnufoInput {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if un_is_string_literal(t, node) || (t.typ(node) == .template_literal
		&& (t.list(node, .expressions) or { []int{} }).len == 0) {
		return .non_request
	}
	for name in ['URL', 'Request'] {
		if un_is_new(t, node, names: [name], minimum_arguments: 1)
			&& c.unb_is_global_identifier(ctx.root, t, t.node(node, .callee) or { -1 }) {
			return if name == 'URL' { UnufoInput.non_request } else { UnufoInput.request }
		}
	}
	typ := c.unb_type_of(t, node, ctx.abs_path, mut stats) or { return .unknown }
	return c.unufo_type_input(typ, [])
}

// unufo_type_input ports getInputTypeState. `seen` are the ids of the types it comes from.
fn (mut c Checker) unufo_type_input(from TypeResponse, seen []int) !UnufoInput {
	typ := c.unc_non_nullable_type(from)!
	if typ.id in seen {
		return .unknown
	}
	mut types := seen.clone()
	types << typ.id
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		return c.unufo_combined_input(c.members_of(typ)!, types)
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() {
		return c.unufo_type_input(constraint, types)
	}
	if typ.intrinsic_name == 'string' || typ.flags & type_flag_string_literal != 0 {
		return .non_request
	}
	symbol := c.unb_type_symbol(typ)!
	if c.unc_is_default_library_symbol(symbol)! {
		if symbol.name == 'Request' {
			return .request
		}
		if symbol.name in ['URL', 'String'] {
			return .non_request
		}
	}
	return c.unufo_combined_input(c.unb_ts_base_types(typ)!, types)
}

// unufo_combined_input ports combineTypeStates.
fn (mut c Checker) unufo_combined_input(types []TypeResponse, seen []int) !UnufoInput {
	mut out := if types.len > 0 { UnufoInput.non_request } else { UnufoInput.unknown }
	for typ in types {
		match c.unufo_type_input(typ, seen)! {
			.request { return .request }
			.unknown { out = .unknown }
			.non_request {}
		}
	}
	return out
}

// ---- the fixes

// unufo_can_remove_final_argument ports canRemoveFinalArgumentWithoutComments.
fn (c &Checker) unufo_can_remove_final_argument(ctx &UnCtx, node int) bool {
	tokens := ctx.tokens
	removal := c.unufo_final_argument_fix(ctx, node)
	if un_has_comment_in_range(tokens, removal.start, removal.end) {
		return false
	}
	next := tokens.after(ctx.t.nodes[node].end, true) or { return false }
	if next.is_comment() {
		return false
	}
	after_next := tokens.after(next.end, true) or { return true }
	return !(c.token_is(next, ',') && after_next.is_comment())
}

// unufo_final_argument_fix ports removeFinalArgument.
fn (c &Checker) unufo_final_argument_fix(ctx &UnCtx, node int) Fix {
	removal := c.unb_argument_removal_range(ctx.t, ctx.tokens, node) or { return Fix{} }
	mut end := removal.end
	if next := ctx.tokens.after(ctx.t.nodes[node].end, false) {
		if c.token_is(next, ',') {
			end = next.end
		}
	}
	return fix_remove_range(removal.start, end)
}

// unufo_whole_options_fix ports getWholeOptionsFix.
fn (mut c Checker) unufo_whole_options_fix(ctx &UnCtx, unnecessary []UnufoProperty, options int, argument int, is_last bool) ?Fix {
	t := ctx.t
	range := unb_node_range(t, options)
	if unnecessary.len != (t.list(options, .properties)?).len
		|| ctx.tokens.comments_inside(range.start, range.end).len > 0 {
		return none
	}
	for property in unnecessary {
		if c.unufo_is_unsafe_to_remove(ctx, property.node) {
			return none
		}
	}
	if !is_last {
		return fix_replace_range(range.start, range.end, '{}')
	}
	if !c.unufo_can_remove_final_argument(ctx, argument) {
		return none
	}
	return c.unufo_final_argument_fix(ctx, argument)
}

// unufo_property_fixes ports getFix; empty where it aborts.
fn (mut c Checker) unufo_property_fixes(ctx &UnCtx, property int, options int) []Fix {
	t := ctx.t
	properties := t.list(options, .properties) or { return [] }
	if ctx.tokens.comments_inside(t.nodes[options].start, t.nodes[options].end).len > 0
		|| c.unufo_is_unsafe_to_remove(ctx, property) || properties.len == 1 {
		return []
	}
	is_last := properties.last() == property
	if removal := c.unufo_line_removal(ctx, property, is_last) {
		return [fix_remove_range(removal.start, removal.end)]
	}
	if removal := c.unufo_inline_removal(ctx, property, is_last) {
		return [fix_remove_range(removal.start, removal.end)]
	}
	return c.unc_remove_object_property(t, ctx.tokens, property)
}

// unufo_is_unsafe_to_remove ports isUnsafeToRemoveProperty.
fn (mut c Checker) unufo_is_unsafe_to_remove(ctx &UnCtx, property int) bool {
	t := ctx.t
	mut parts := [t.node(property, .value) or { return true }]
	if t.flag(property, .computed) or { false } {
		parts << t.node(property, .key) or { return true }
	}
	for part in parts {
		if un_has_side_effect(t, un_unwrap_ts_expression(t, part), consider_getters: true)
			|| c.unufo_has_reference_declared_after(ctx, part) {
			return true
		}
	}
	return false
}

// unufo_has_reference_declared_after ports hasReferenceDeclaredAfter.
fn (mut c Checker) unufo_has_reference_declared_after(ctx &UnCtx, from int) bool {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if un_is_reference_identifier(t, node) {
		v := c.unb_find_variable(ctx.root, t, node)
		if v < 0 {
			return false
		}
		defs := c.scope_tree(ctx.root).variables[v].defs
		return defs.len > 0 && treesitter.node_start(defs[0].name) > t.nodes[node].start
	}
	for child in t.children(node) {
		if c.unufo_has_reference_declared_after(ctx, child) {
			return true
		}
	}
	return false
}

// unufo_line_removal ports getPropertyLineRemovalRange: the line of a property that is alone in it.
fn (c &Checker) unufo_line_removal(ctx &UnCtx, property int, is_last bool) ?UnbRange {
	t := ctx.t
	start := t.nodes[property].start
	mut end := t.nodes[property].end
	line := t.line_of(start)
	if t.line_of(end) != line || line + 1 >= t.line_starts.len
		|| js_trim(c.src[t.line_starts[line]..start]) != '' {
		return none
	}
	next := ctx.tokens.after(end, false)?
	if c.token_is(next, ',') && t.line_of(next.start) == line {
		end = next.end
	} else if !is_last {
		return none
	}
	if js_trim(c.src[end..t.line_starts[line + 1]]) != '' {
		return none
	}
	return UnbRange{t.line_starts[line], t.line_starts[line + 1]}
}

// unufo_inline_removal ports getPropertyInlineRemovalRange: a property that shares its line.
fn (c &Checker) unufo_inline_removal(ctx &UnCtx, property int, is_last bool) ?UnbRange {
	t := ctx.t
	tokens := ctx.tokens
	start := t.nodes[property].start
	end := t.nodes[property].end
	line := t.line_of(end)
	if t.line_of(start) != line {
		return none
	}
	next := tokens.after(end, false)?
	if is_last {
		previous := tokens.before(start, false)?
		if t.line_of(previous.end) != line {
			return none
		}
		end_token := if c.token_is(next, ',') { tokens.after(next.end, false)? } else { next }
		is_same_line := t.line_of(end_token.start) == line
		return UnbRange{previous.start, if is_same_line { end_token.start } else { end }}
	}
	if t.line_of(next.start) != line {
		return none
	}
	if after := tokens.after(next.end, false) {
		if t.line_of(after.start) == line {
			return UnbRange{start, after.start}
		}
	}
	return UnbRange{unweb_spaces_start_before(c.src, start), next.end}
}
