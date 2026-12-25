module rules

import estree
import time

// Port of the `unicorn/no-unnecessary-global-this` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unugt_messages = {
	'no-unnecessary-global-this': 'Use `{{name}}` directly instead of `globalThis.{{name}}`.'
}

// The names of reserved-identifiers 1.2.0 without `arguments` and `eval`.
const unugt_reserved = ['await', 'break', 'case', 'catch', 'class', 'const', 'continue', 'debugger',
	'default', 'delete', 'do', 'else', 'enum', 'export', 'extends', 'false', 'finally', 'for',
	'function', 'if', 'import', 'in', 'instanceof', 'new', 'null', 'return', 'super', 'switch',
	'this', 'throw', 'true', 'try', 'typeof', 'var', 'void', 'while', 'with', 'yield', 'implements',
	'interface', 'let', 'package', 'private', 'protected', 'public', 'static']

fn (mut c Checker) lint_unicorn_no_unnecessary_global_this(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .member_expression {
			continue
		}
		stats.checked++
		object := un_unwrap_ts_expression(t, unpromises_child(t, node, .object))
		if unpromises_name(t, object) != 'globalThis' || !c.unb_is_global_identifier(root, t, object)
			|| unb_is_left_hand_side(t, node) || unugt_is_optional_chain(t, node)
			|| c.unugt_is_existence_check(root, t, node) {
			continue
		}
		name := c.unc_static_property_name(t, node) or { continue }
		if !un_is_identifier_name(name) || name in unugt_reserved
			|| (name == 'eval' && unugt_is_callee(t, node))
			|| !c.unugt_is_active_global(root, t, name, node) {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-unnecessary-global-this'
			data:       {
				'name': name
			}
		}
		start, end := t.nodes[node].start, t.nodes[node].end
		if !unugt_is_callee(t, node) && !unugt_is_tag(t, node)
			&& tokens.comments_inside(start, end).len == 0 {
			mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
			fixes << fix_replace_range(start, end, name)
			has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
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

// unugt_is_active_global ports isActiveGlobal.
fn (mut c Checker) unugt_is_active_global(root C.vt_node, t &estree.EsTree, name string, node int) bool {
	tree := c.scope_tree(root)
	v := tree.find_variable(c.unb_scope_of(root, t, node), name, -1)
	return v >= 0 && tree.variables[v].scope == 0 && tree.variables[v].defs.len == 0
}

// unugt_is_callee ports isCallExpressionCallee.
fn unugt_is_callee(t &estree.EsTree, from int) bool {
	node := un_outermost_ts_expression(t, from)
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .call_expression) && unpromises_child(t, parent, .callee) == node
}

// unugt_is_tag ports isTaggedTemplateCallee.
fn unugt_is_tag(t &estree.EsTree, from int) bool {
	node := un_outermost_ts_expression(t, from)
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .tagged_template_expression)
		&& unpromises_child(t, parent, .tag) == node
}

// unugt_is_nullish_comparison ports isNullishComparison.
fn (c &Checker) unugt_is_nullish_comparison(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .binary_expression)
		|| t.string_of(parent, .operator) or { '' } !in ['==', '!=', '===', '!=='] {
		return false
	}
	left := unpromises_child(t, parent, .left)
	other := un_unwrap_ts_expression(t, if left == node {
		unpromises_child(t, parent, .right)
	} else {
		left
	})
	return c.unb_is_null_literal(t, other) || un_is_undefined(t, other)
}

// unugt_is_existence_check ports isExistenceCheck: a bare name would throw without the global.
fn (mut c Checker) unugt_is_existence_check(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_outermost_ts_expression(t, from)
	return un_is_type(t, t.nodes[node].parent, .logical_expression)
		|| c.unugt_is_nullish_comparison(t, node) || c.unb_is_boolean_context(root, t, node)
}

// unugt_is_optional_chain ports isOptionalChainUsage.
fn unugt_is_optional_chain(t &estree.EsTree, from int) bool {
	if unb_has_optional_chain_element(t, from) {
		return true
	}
	node := un_outermost_ts_expression(t, from)
	parent := t.nodes[node].parent
	return unpromises_flag(t, parent, .optional) && ((un_is_type(t, parent, .member_expression)
		&& unpromises_child(t, parent, .object) == node) || unugt_is_callee(t, node))
}
