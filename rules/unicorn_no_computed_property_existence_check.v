module rules

import estree
import time

// Port of the `unicorn/no-computed-property-existence-check` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options), with its suggestion.

const uncompexist_messages = {
	'no-computed-property-existence-check/error':      'Do not use a dynamic object property existence check.'
	'no-computed-property-existence-check/suggestion': 'Use `Object.hasOwn()`.'
}

fn (mut c Checker) lint_unicorn_no_computed_property_existence_check(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	receivers := [unc_map_options(), unc_set_options(), unc_weak_map_options(), unc_weak_set_options()]
	for node in 0 .. t.nodes.len {
		mut object := -1
		mut property := -1
		match t.typ(node) {
			.member_expression {
				if !(t.flag(node, .computed) or { false }) {
					continue
				}
				stats.checked++
				object = t.node(node, .object) or { continue }
				property = t.node(node, .property) or { continue }
				// A property with a boolean value can hold `false` when it is present.
				if uncompexist_is_static_key(t, property)
					|| !c.uncompexist_is_existence_check(mut ctx, node)
					|| c.unb_is_boolean(t, node, mut ctx.types) or { false }
					|| c.unb_has_boolean_type(t, node, mut ctx.types) {
					continue
				}
			}
			.binary_expression {
				if (t.string_of(node, .operator) or { '' }) != 'in' {
					continue
				}
				stats.checked++
				object = t.node(node, .right) or { continue }
				property = t.node(node, .left) or { continue }
				if uncompexist_is_static_key(t, property) {
					continue
				}
			}
			else {
				continue
			}
		}
		// isKnownNonObjectReceiver
		if receivers.any(c.unb_is_target(t, object, it, mut ctx.types))
			|| c.un_is_string(mut ctx, object) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-computed-property-existence-check/error'
		}
		findings << c.uncompexist_suggest(ctx, finding, node, object, property)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncompexist_is_static_key ports isStaticPropertyKey.
fn uncompexist_is_static_key(t &estree.EsTree, from int) bool {
	node := unb_unwrap_chain_and_ts(t, from)
	match t.typ(node) {
		.literal, .private_identifier {
			return true
		}
		.template_literal {
			return (t.list(node, .expressions) or { []int{} }).len == 0
		}
		.unary_expression {
			argument := t.node(node, .argument) or { return false }
			return (t.string_of(node, .operator) or { '' }) in ['-', '+']
				&& t.typ(argument) == .literal
				&& (t.get(argument, .value) is f64 || unb_is_bigint_literal(t, argument))
		}
		else {
			return false
		}
	}
}

// uncompexist_is_same_property ports isSameProperty: `cache[key] = !cache[key]`.
fn (mut c Checker) uncompexist_is_same_property(ctx &UnCtx, left int, right int) bool {
	t := ctx.t
	right_object := t.node(right, .object) or { return false }
	receiver := unb_unwrap_chain_and_ts(t, right_object)
	if t.typ(left) != .member_expression
		|| t.typ(receiver) !in [.identifier, .member_expression, .this_expression]
		|| unb_has_possible_side_effect(t, left) || unb_has_possible_side_effect(t, right) {
		return false
	}
	if c.unb_is_same_reference(t, left, right) {
		return true
	}
	left_key := unb_unwrap_ts(t, t.node(left, .property) or { return false })
	right_key := unb_unwrap_ts(t, t.node(right, .property) or { return false })
	return t.typ(right_key) == .binary_expression && (t.flag(left, .computed) or { false })
		&& c.unb_is_same_reference(t, t.node(left, .object) or { return false }, right_object)
		&& c.un_text(t, left_key) == c.un_text(t, right_key)
}

// uncompexist_is_existence_check ports isUsedAsExistenceCheck.
fn (mut c Checker) uncompexist_is_existence_check(mut ctx UnCtx, node int) bool {
	t := ctx.t
	access := unb_outermost_chain_and_ts(t, node)
	boolean_value, is_negative := c.un_boolean_ancestor_in(ctx, access)
	if !is_negative {
		return c.un_is_boolean_context(ctx, access)
	}
	assignment := t.nodes[unb_outermost_chain_and_ts(t, boolean_value)].parent
	return !(un_is_type(t, assignment, .assignment_expression)
		&& (t.string_of(assignment, .operator) or { '' }) == '='
		&& c.uncompexist_is_same_property(ctx, unb_unwrap_chain_and_ts(t, t.node(assignment, .left) or {
			return true
		}), node))
}

// uncompexist_suggest ports getSuggestion: the finding with it.
fn (mut c Checker) uncompexist_suggest(ctx &UnCtx, finding Finding, node int, object int, property int) Finding {
	t := ctx.t
	tokens := ctx.tokens
	simple := [estree.NodeType.identifier, .this_expression]
	if t.typ(object) in [.super, .chain_expression] || t.typ(property) == .chain_expression
		|| unb_outermost_chain_and_ts(t, node) != node || unb_has_optional_chain_element(t, node)
		|| unb_has_optional_chain_element(t, object) || unb_has_optional_chain_element(t, property)
		|| (t.typ(node) == .binary_expression
			&& (t.typ(object) !in simple || t.typ(property) !in simple))
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, tokens, object),
			c.unb_parenthesized_range(t, tokens, property),
		], false) {
		return finding
	}
	mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
	fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'Object.hasOwn(${c.unb_call_argument_text(t, tokens, object)}, ${c.unb_call_argument_text(t, tokens, property)})')
	return c.uncollections_suggest(finding, 'no-computed-property-existence-check/suggestion', map[string]string{},
		fixes)
}
