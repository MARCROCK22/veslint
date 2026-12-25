module rules

import estree
import time

// Port of the `unicorn/no-uncalled-method` rule of eslint-plugin-unicorn 81.0.2.

const unucalled_messages = {
	'no-uncalled-method': 'Call `{{method}}()` instead of referencing the method.'
}

const unucalled_array_methods = ['at', 'concat', 'copyWithin', 'entries', 'every', 'fill', 'filter',
	'find', 'findIndex', 'findLast', 'findLastIndex', 'flat', 'flatMap', 'forEach', 'includes',
	'indexOf', 'join', 'keys', 'lastIndexOf', 'map', 'pop', 'push', 'reduce', 'reduceRight', 'reverse',
	'shift', 'slice', 'some', 'sort', 'splice', 'toLocaleString', 'toReversed', 'toSorted', 'toSpliced',
	'toString', 'unshift', 'values', 'with']

const unucalled_string_methods = ['at', 'anchor', 'big', 'blink', 'charAt', 'charCodeAt', 'codePointAt',
	'concat', 'endsWith', 'fixed', 'fontcolor', 'fontsize', 'includes', 'indexOf', 'isWellFormed',
	'italics', 'lastIndexOf', 'link', 'localeCompare', 'match', 'matchAll', 'normalize', 'padEnd',
	'padStart', 'repeat', 'replace', 'replaceAll', 'search', 'slice', 'small', 'split', 'startsWith',
	'strike', 'sub', 'substr', 'substring', 'sup', 'toLocaleLowerCase', 'toLocaleUpperCase',
	'toLowerCase', 'toString', 'toUpperCase', 'toWellFormed', 'trim', 'trimEnd', 'trimLeft', 'trimRight',
	'trimStart', 'valueOf']

fn (mut c Checker) lint_unicorn_no_uncalled_method(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .member_expression {
			continue
		}
		stats.checked++
		if unucalled_is_callee(t, node) || c.unucalled_is_callable_reference(t, node)
			|| unucalled_is_reflect_apply_argument(t, node) || unucalled_is_typeof_argument(t, node)
			|| un_is_left_hand_side(t, node) || c.unucalled_is_prototype_method(t, node) {
			continue
		}
		method := c.un_property_name_in(t, node) or { continue }
		object := t.node(node, .object) or { continue }
		if !(method in unucalled_array_methods && (c.unucalled_is_alias(root, t, object, 'array')
			|| c.un_is_array(mut ctx, object)))
			&& !(method in unucalled_string_methods && (c.unucalled_is_alias(root, t, object, 'string')
				|| c.un_is_string(mut ctx, object))) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, t.node(node, .property) or { continue })
			message_id: 'no-uncalled-method'
			data:       {
				'method': method
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unucalled_is_alias ports isNamedOrConstAlias: the identifier `name`, or a `const` that is one.
fn (mut c Checker) unucalled_is_alias(root C.vt_node, t &estree.EsTree, from int, name string) bool {
	tree := c.scope_tree(root)
	mut visited := []int{}
	mut node := un_unwrap_ts_expression(t, from)
	for un_is_type(t, node, .identifier) {
		if upsp_is_identifier_named(t, node, name) {
			return true
		}
		v := c.unb_find_variable(root, t, node)
		if v < 0 || v in visited || tree.variables[v].defs.len != 1 {
			return false
		}
		visited << v
		initializer := c.unb_definition_initializer_of(t, tree.variables[v].defs[0], 'const') or {
			return false
		}
		node = un_unwrap_ts_expression(t, initializer)
	}
	return false
}

// unucalled_is_callee ports isCallee: what a call, a `new` or a tagged template calls.
fn unucalled_is_callee(t &estree.EsTree, from int) bool {
	node := unb_outermost_chain_and_ts(t, from)
	parent := t.nodes[node].parent
	return (unfunctions_is_call_or_new(t, parent) && unfunctions_is_child(t, parent, .callee, node))
		|| (un_is_type(t, parent, .tagged_template_expression)
			&& unfunctions_is_child(t, parent, .tag, node))
}

// unucalled_is_callable_reference ports isCallableReference: `array.map.call(…)`.
fn (mut c Checker) unucalled_is_callable_reference(t &estree.EsTree, from int) bool {
	node := unb_outermost_chain_and_ts(t, from)
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .member_expression) && unfunctions_is_child(t, parent, .object, node)
		&& unucalled_is_callee(t, parent)
		&& c.un_property_name_in(t, parent) or { '' } in ['apply', 'bind', 'call']
}

// unucalled_is_reflect_apply_argument ports isReflectApplyArgument: `Reflect.apply(array.map, …)`.
fn unucalled_is_reflect_apply_argument(t &estree.EsTree, from int) bool {
	node := unb_outermost_chain_and_ts(t, from)
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .call_expression) {
		return false
	}
	arguments := t.list(parent, .arguments) or { return false }
	return arguments.len > 0 && arguments[0] == node
		&& un_is_method_call(t, parent, methods: ['apply'], objects: ['Reflect'])
}

fn unucalled_is_typeof_argument(t &estree.EsTree, from int) bool {
	parent := unfunctions_parent(t, unb_outermost_chain_and_ts(t, from), .unary_expression)
	return parent >= 0 && (t.string_of(parent, .operator) or { '' }) == 'typeof'
}

// unucalled_is_prototype_method ports isPrototypeMethod: `Array.prototype.map`.
fn (mut c Checker) unucalled_is_prototype_method(t &estree.EsTree, node int) bool {
	object := t.node(node, .object) or { return false }
	if t.typ(object) != .member_expression {
		return false
	}
	owner := t.node(object, .object) or { return false }
	return (upsp_is_identifier_named(t, owner, 'Array') || upsp_is_identifier_named(t, owner, 'String'))
		&& c.un_property_name_in(t, object) or { '' } == 'prototype'
}
