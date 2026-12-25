module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-map-get` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with its
// suggestion. It needs types: without them it says nothing.

const upmapget_messages = {
	'prefer-map-get': 'Reuse the result of `.get()` to check for this entry.'
	'reuseGetResult': 'Read the entry before the condition and check the result.'
}

fn (mut c Checker) lint_unicorn_prefer_map_get(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		if finding := c.upmapget_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upmapget_is_lookup ports isLookupCall: `map.has(key)` or `map.get(key)` of a variable.
fn upmapget_is_lookup(t &estree.EsTree, node int, method string) bool {
	return un_is_method_call(t, node,
		methods:          [method]
		arguments_length: 1
		computed:         false
		optional_call:    false
		optional_member:  false
	) && un_is_type(t, upmapget_receiver(t, node), .identifier)
}

fn upmapget_receiver(t &estree.EsTree, call int) int {
	callee := t.node(call, .callee) or { return -1 }
	return t.node(callee, .object) or { -1 }
}

// upmapget_problem ports getProblem.
fn (mut c Checker) upmapget_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	test := t.node(node, .test)?
	consequent := t.node(node, .consequent)?
	if !upmapget_is_lookup(t, test, 'has') || t.typ(consequent) != .block_statement {
		return none
	}
	body := t.list(consequent, .body)?
	if body.len < 2 {
		return none
	}
	declaration := body[0]
	if t.typ(declaration) != .variable_declaration
		|| (t.string_of(declaration, .kind) or { '' }) != 'const' {
		return none
	}
	declarators := t.list(declaration, .declarations)?
	if declarators.len != 1 {
		return none
	}
	id := t.node(declarators[0], .id)?
	init := t.node(declarators[0], .init)?
	call := if t.typ(init) == .ts_non_null_expression { t.node(init, .expression)? } else { init }
	if t.typ(id) != .identifier || t.node(id, .type_annotation) != none
		|| !upmapget_is_lookup(t, call, 'get') {
		return none
	}
	receiver := upmapget_receiver(t, test)
	key := un_argument_at(t, test, 0)
	read_key := un_argument_at(t, call, 0)
	// A type expression on the key can refer to types of the branch.
	if unb_is_ts_wrapper(t, read_key)
		|| !c.unc_is_same_binding(ctx.root, t, receiver, upmapget_receiver(t, call))
		|| !c.unc_is_same_collection_reference(ctx.root, t, key, read_key)
		|| unb_has_side_effect(t, key, true)
		|| !c.upmapget_has_supported_values(ctx, receiver, call == init) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, t.node(t.node(test, .callee)?, .property)?)
		message_id: 'prefer-map-get'
	}
	fixes := c.upmapget_suggestion(ctx, node, test, declaration, id, call) or { return finding }
	return c.uncollections_suggest(finding, 'reuseGetResult', {}, fixes)
}

// upmapget_has_supported_values ports hasSupportedMapValues: a Map whose values are never undefined
// (nor null, unless `allow_null`).
fn (mut c Checker) upmapget_has_supported_values(ctx &UnCtx, receiver int, allow_null bool) bool {
	if !c.unc_has_strict_null_checks() {
		return false
	}
	typ := c.un_ts_type(ctx, receiver) or { return false }
	return c.upmapget_is_supported_map(typ, allow_null) or { false }
}

fn (mut c Checker) upmapget_is_supported_map(typ TypeResponse, allow_null bool) !bool {
	symbol := c.unb_type_symbol(typ)!
	if symbol.is_null() || symbol.name !in ['Map', 'ReadonlyMap', 'WeakMap']
		|| !c.unc_is_default_library_symbol(symbol)! {
		return false
	}
	arguments := c.type_args(typ)!
	if arguments.len < 2 || unc_is_unknown_type(arguments[1]) {
		return false
	}
	// `NonNullable<unknown>` is `{}`.
	non_nullish := c.unc_non_nullable_type(c.intrinsic('getUnknownType')!)!
	return c.upmapget_is_assignable(arguments[1], non_nullish, allow_null)
}

// upmapget_is_assignable is isTypeAssignableTo to `{}`, or to `{} | null`: tsgo's API has no
// getUnionType, so each member of the type goes to one of the two.
fn (mut c Checker) upmapget_is_assignable(typ TypeResponse, non_nullish TypeResponse, allow_null bool) !bool {
	if !allow_null {
		return c.assignable(typ.id, non_nullish.id)
	}
	if typ.flags & type_flag_null != 0 || c.assignable(typ.id, non_nullish.id)! {
		return true
	}
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if !c.upmapget_is_assignable(member, non_nullish, true)! {
				return false
			}
		}
		return true
	}
	constraint := c.base_constraint(typ)!
	return !constraint.is_null() && constraint.id != typ.id
		&& c.upmapget_is_assignable(constraint, non_nullish, true)!
}

// upmapget_suggestion ports getSuggestion: the declaration goes before the condition, which checks its
// variable.
fn (mut c Checker) upmapget_suggestion(ctx &UnCtx, node int, test int, declaration int, id int, call int) ?[]Fix {
	t := ctx.t
	tokens := ctx.tokens
	name := t.string_of(id, .name)?
	scope := c.un_scope_of(ctx, node)
	tree := c.scope_tree(ctx.root)
	start, end := t.nodes[declaration].start, t.nodes[declaration].end
	if_start := t.nodes[node].start
	first_line, _ := t.line_column(start)
	last_line, _ := t.line_column(end)
	// A top-level binding of a script is visible to other files.
	if !un_is_type(t, t.nodes[node].parent, .block_statement)
		&& !(unb_is_in_program(t, node) && c.uncollections_is_external_module(t, ctx.abs_path)) {
		return none
	}
	available := un_available_variable_name(tree, name, [scope], fn (_ string) bool {
		return true
	}) or { '' }
	if first_line != last_line || available != name || tokens.comments_before(if_start).len > 0
		|| tokens.comments_before(start).len > 0
		|| un_last_trailing_comment_on_same_line(t, tokens, end) != none
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, test), [], false)
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, declaration), [], false) {
		return none
	}
	mut separator := c.unb_linebreak() + c.un_line_indent(if_start)
	if previous := tokens.before(if_start, false) {
		previous_line, _ := t.line_column(previous.end)
		if_line, _ := t.line_column(if_start)
		if previous_line == if_line {
			separator = ' '
		}
	}
	// The global `undefined` is a variable without definitions.
	undefined := tree.find_variable(scope, 'undefined', if_start)
	missing := if undefined >= 0 && tree.variables[undefined].defs.len == 0 {
		'undefined'
	} else {
		'void 0'
	}
	return [
		fix_insert_at(if_start, 'const ${c.un_text(t, id)} = ${c.un_text(t, call)};${separator}'),
		fix_replace_range(t.nodes[test].start, t.nodes[test].end, '${name} !== ${missing}'),
		c.unc_remove_statement(t, tokens, declaration, declaration, false),
	]
}
