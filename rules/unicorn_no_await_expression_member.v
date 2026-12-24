module rules

import estree
import time

// Port of the `unicorn/no-await-expression-member` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unaem_messages = {
	'no-await-expression-member': 'Do not access a member directly from an await expression.'
}

fn (mut c Checker) lint_unicorn_no_await_expression_member(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for member in 0 .. t.nodes.len {
		if t.typ(member) != .member_expression {
			continue
		}
		object := t.node(member, .object) or { continue }
		if t.typ(object) != .await_expression {
			continue
		}
		stats.checked++
		property := t.node(member, .property) or { continue }
		mut finding := Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'no-await-expression-member'
		}
		if fixes := c.unaem_fix(mut ctx, member, object, property) {
			has_fix, fix := c.merge_fixes(fixes)!
			finding = Finding{
				...finding
				has_fix: has_fix
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unaem_awaited_value ports getAwaitedValue: the argument of a `Promise.resolve(…)` of the global.
fn (mut c Checker) unaem_awaited_value(ctx &UnCtx, from int) int {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if un_is_method_call(t, node,
		objects:          ['Promise']
		methods:          ['resolve']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		object := t.node(t.node(node, .callee) or { return node }, .object) or { return node }
		if c.un_is_global_identifier(ctx, object) {
			return un_unwrap_ts_expression(t, (t.list(node, .arguments) or { return node })[0])
		}
	}
	return node
}

// unaem_can_destructure_index ports canDestructureIndex: an array, or a string whose first code units
// are not surrogate pairs (index access gives a UTF-16 code unit, iteration a whole code point).
fn (mut c Checker) unaem_can_destructure_index(mut ctx UnCtx, node int, index int) bool {
	t := ctx.t
	if c.un_is_indexed_collection(mut ctx, node) {
		return true
	}
	value := un_static_string_value(t, node) or {
		initializer := c.un_const_initializer(ctx.root, t, node) or { return false }
		un_static_string_value(t, un_unwrap_ts_expression(t, initializer)) or { return false }
	}
	mut i := 0
	for r in value.runes_iterator() {
		if r > 0xFFFF {
			return false
		}
		if i == index {
			break
		}
		i++
	}
	return true
}

// unaem_opening_delimiter ports getOpeningDelimiter: `{` for `const foo = (await bar).foo`, `[` or
// `[, ` for `const foo = (await bar)[0]`.
fn (mut c Checker) unaem_opening_delimiter(mut ctx UnCtx, member int, object int, property int, variable int) ?string {
	t := ctx.t
	if !(t.flag(member, .computed) or { false }) {
		if t.typ(property) == .identifier
			&& (t.string_of(variable, .name) or { '' }) == (t.string_of(property, .name) or { '' }) {
			return '{'
		}
		return none
	}
	// `[-0]` and `[+0]` are the same index as `[0]`.
	index := un_static_number_value(t, property)?
	if index != 0 && index != 1 {
		return none
	}
	// Destructuring needs the awaited value to iterate in index order, while `[…]` works on any
	// array-like.
	awaited := c.unaem_awaited_value(ctx, t.node(object, .argument)?)
	if !c.unaem_can_destructure_index(mut ctx, awaited, int(index)) {
		return none
	}
	return if index == 0 { '[' } else { '[, ' }
}

// unaem_fix is the fix of `const foo = (await bar)[0]` (an array pattern) and of
// `const foo = (await bar).foo` (an object pattern).
fn (mut c Checker) unaem_fix(mut ctx UnCtx, member int, object int, property int) ?[]Fix {
	t := ctx.t
	tokens := ctx.tokens
	parent := t.nodes[member].parent
	if (t.flag(member, .optional) or { false }) || !un_is_type(t, parent, .variable_declarator)
		|| (t.node(parent, .init) or { -1 }) != member {
		return none
	}
	// Resource declarations require an identifier and do not support destructuring.
	if unc_is_using_declaration(t, t.nodes[parent].parent) {
		return none
	}
	variable := t.node(parent, .id)?
	if t.typ(variable) != .identifier || t.node(variable, .type_annotation) != none {
		return none
	}
	opening := c.unaem_opening_delimiter(mut ctx, member, object, property, variable)?
	// The fix removes the member access, so comments outside the kept await expression would be
	// dropped.
	object_start, object_end := c.un_parenthesized_range(t, tokens, object)
	if un_would_remove_comments(tokens, t.nodes[member].start, t.nodes[member].end, [
		UnRange{object_start, object_end},
	]) {
		return none
	}
	mut fixes := [fix_insert_at(t.nodes[variable].start, opening),
		fix_insert_at(t.nodes[variable].end, if opening == '{' { '}' } else { ']' }),
		fix_remove_range(object_end, t.nodes[member].end)]
	fixes << c.un_remove_parentheses(t, tokens, object)
	return fixes
}
