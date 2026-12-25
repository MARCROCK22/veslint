module rules

import estree
import json2
import math

// Helpers of eslint-plugin-unicorn 81.0.2 that only the rules about functions use: the text of a
// function written in another way, and trackDynamicScope and trackLocalFunctionCalls of rules/utils.

// unfunctions_parent is the parent of the node if it is of that type, -1 otherwise.
fn unfunctions_parent(t &estree.EsTree, node int, typ estree.NodeType) int {
	parent := t.nodes[node].parent
	return if un_is_type(t, parent, typ) { parent } else { -1 }
}

// unfunctions_is_child tells whether the node is that child of the parent.
fn unfunctions_is_child(t &estree.EsTree, parent int, key estree.Key, node int) bool {
	return parent >= 0 && node >= 0 && (t.node(parent, key) or { -1 }) == node
}

// unfunctions_parameters_text ports getParametersText: the parameters, without the parentheses.
fn (c &Checker) unfunctions_parameters_text(t &estree.EsTree, function int) string {
	return (t.list(function, .params) or { []int{} }).map(c.un_text(t, it)).join(', ')
}

// unfunctions_return_type_text ports getReturnTypeText: `: T`, or ''.
fn (c &Checker) unfunctions_return_type_text(t &estree.EsTree, function int) string {
	return c.un_text(t, t.node(function, .return_type) or { return '' })
}

// unfunctions_async_text is `async ` for an async function.
fn unfunctions_async_text(t &estree.EsTree, function int) string {
	return if t.flag(function, .async) or { false } { 'async ' } else { '' }
}

// unfunctions_block_text ports getFunctionExpressionBodyText (getArrowFunctionBodyText): the body as
// a block.
fn (c &Checker) unfunctions_block_text(t &estree.EsTree, tokens &SourceTokens, function int) string {
	body := t.node(function, .body) or { return '' }
	return if t.typ(body) == .block_statement {
		c.un_text(t, body)
	} else {
		'{ return ${c.un_parenthesized_text(t, tokens, body)}; }'
	}
}

// unfunctions_has_this_parameter ports hasThisParameter: `function (this: T) {}`.
fn unfunctions_has_this_parameter(t &estree.EsTree, function int) bool {
	return (t.list(function, .params) or { []int{} }).any(un_is_type(t, it, .identifier)
		&& (t.string_of(it, .name) or { '' }) == 'this')
}

// unfunctions_has_unsafe_parameter: a parameter has something an arrow function takes from outside.
fn unfunctions_has_unsafe_parameter(t &estree.EsTree, function int) bool {
	return (t.list(function, .params) or { []int{} }).any(unc_has_unsafe_arrow_conversion_reference(t,
		it))
}

// unfunctions_has_unsafe_body: the body has something an arrow function takes from outside.
fn unfunctions_has_unsafe_body(t &estree.EsTree, function int) bool {
	return unc_has_unsafe_arrow_conversion_reference(t, t.node(function, .body) or { return false })
}

// unfunctions_is_multiline tells whether the text has a line terminator of JavaScript.
fn unfunctions_is_multiline(text string) bool {
	for i in 0 .. text.len {
		if un_is_line_break_at(text, i) {
			return true
		}
	}
	return false
}

// unfunctions_is_inside: the range of the node is in that of the parent.
fn unfunctions_is_inside(t &estree.EsTree, node int, parent int) bool {
	return t.nodes[node].start >= t.nodes[parent].start && t.nodes[node].end <= t.nodes[parent].end
}

// unfunctions_decorated tells whether the node has decorators.
fn unfunctions_decorated(t &estree.EsTree, node int) bool {
	return node >= 0 && (t.list(node, .decorators) or { []int{} }).len > 0
}

// unfunctions_object_is is Object.is of two primitives.
fn unfunctions_object_is(a JsValue, b JsValue) bool {
	if a.kind == .number_ && b.kind == .number_ {
		if math.is_nan(a.number) || math.is_nan(b.number) {
			return math.is_nan(a.number) && math.is_nan(b.number)
		}
		return a.number == b.number && math.signbit(a.number) == math.signbit(b.number)
	}
	return js_strict_equal(a, b)
}

// unfunctions_scope is scopeManager.acquire(function, true): the scope of the function itself, also
// for that of a method, whose node gives the scope around it (unb_scope_of).
fn (mut c Checker) unfunctions_scope(root C.vt_node, t &estree.EsTree, function int) int {
	ts := t.ts_node(function) or { return c.unb_scope_of(root, t, function) }
	scope := c.scope_tree(root).function_scope_of(ts)
	return if scope >= 0 { scope } else { c.unb_scope_of(root, t, function) }
}

// unfunctions_uses_arguments: something reads the `arguments` of the function (`any` also counts what
// writes them).
fn (mut c Checker) unfunctions_uses_arguments(root C.vt_node, t &estree.EsTree, function int, any bool) bool {
	tree := c.scope_tree(root)
	v := tree.own_variable(c.unfunctions_scope(root, t, function), 'arguments')
	return v >= 0 && tree.variables[v].references.any(any || tree.references[it].read)
}

// unfunctions_has_dynamic_scope ports trackDynamicScope: the file has something that makes the
// references of its scopes not say all, a `with`, a direct `eval` or a function declared in a block of
// code that is not strict.
fn (mut c Checker) unfunctions_has_dynamic_scope(root C.vt_node, t &estree.EsTree) bool {
	tree := c.scope_tree(root)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.with_statement {
				return true
			}
			.call_expression {
				if unc_is_direct_eval_call(t, node) {
					return true
				}
			}
			.function_declaration {
				scope := c.unb_scope_of(root, t, t.nodes[node].parent)
				if !tree.is_strict(scope) && tree.scopes[scope].variable_scope != scope {
					return true
				}
			}
			else {}
		}
	}
	return false
}

// UnfunctionsTarget is a function whose runtime references are all direct calls, which are `calls`.
struct UnfunctionsTarget {
	node int
mut:
	calls    []int
	excluded bool
}

// UnfunctionsTargets are the functions found, in order, with the place of each one.
struct UnfunctionsTargets {
mut:
	list  []UnfunctionsTarget
	index map[int]int
}

fn (mut o UnfunctionsTargets) at(node int) int {
	if place := o.index[node] {
		return place
	}
	o.index[node] = o.list.len
	o.list << UnfunctionsTarget{
		node: node
	}
	return o.list.len - 1
}

// add ports the end of the loops of getTargets: one more call, or none (-1) for a use that is not one.
fn (mut o UnfunctionsTargets) add(place int, call int) {
	if call < 0 {
		o.list[place].excluded = true
	} else if call !in o.list[place].calls {
		o.list[place].calls << call
	}
}

// unfunctions_call_of ports getCall: the call or `new` whose callee is the node, -1 for none.
fn unfunctions_call_of(t &estree.EsTree, node int) int {
	outermost := unb_outermost_ts(t, node)
	parent := t.nodes[outermost].parent
	return if unfunctions_is_call_or_new(t, parent)
		&& unfunctions_is_child(t, parent, .callee, outermost) {
		parent
	} else {
		-1
	}
}

// unfunctions_is_call_or_new tells whether the node is a CallExpression or a NewExpression.
fn unfunctions_is_call_or_new(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.call_expression, .new_expression]
}

// unfunctions_local_calls ports trackLocalFunctionCalls: the functions, constructors and private
// methods of the file whose runtime references are all direct calls. Those exported, written again or
// decorated are not there, and none is in a file with a dynamic scope.
fn (mut c Checker) unfunctions_local_calls(root C.vt_node, t &estree.EsTree) []UnfunctionsTarget {
	if c.unfunctions_has_dynamic_scope(root, t) {
		return []
	}
	tree := c.scope_tree(root)
	mut targets := UnfunctionsTargets{}
	reachable := tree.reachable()
	for s, scope in tree.scopes {
		if !reachable[s] {
			continue
		}
		for v in scope.variables {
			if tree.variables[v].defs.len == 1 {
				c.unfunctions_add_variable(root, t, v, scope.kind == .global, mut targets)
			}
		}
	}
	for step in t.steps() {
		if step.leave || t.typ(step.node) != .member_expression
			|| !un_is_type(t, t.node(step.node, .property) or { -1 }, .private_identifier) {
			continue
		}
		function := unfunctions_private_method(t, step.node)
		if function < 0 || t.node(function, .body) == none {
			continue
		}
		place := targets.at(function)
		decorated := unfunctions_decorated(t, t.nodes[function].parent)
		targets.add(place, if decorated { -1 } else { unfunctions_call_of(t, step.node) })
	}
	return targets.list.filter(!it.excluded)
}

// unfunctions_add_variable ports addVariableTarget, for a variable with one definition.
fn (mut c Checker) unfunctions_add_variable(root C.vt_node, t &estree.EsTree, v int, global bool, mut targets UnfunctionsTargets) {
	tree := c.scope_tree(root)
	def := tree.variables[v].defs[0]
	function := c.unfunctions_of_definition(t, def)
	if function < 0 || t.node(function, .body) == none {
		return
	}
	place := targets.at(function)
	definition := c.es_index_of(t, def.node) or { return }
	// isExportedDefinition
	holder := if t.typ(definition) == .variable_declarator {
		t.nodes[definition].parent
	} else {
		definition
	}
	exported := t.nodes[holder].parent
	if global || unb_has_write_after_initialization(tree, v)
		|| un_is_type(t, exported, .export_named_declaration)
		|| un_is_type(t, exported, .export_default_declaration)
		|| unfunctions_decorated(t, definition)
		|| unfunctions_decorated(t, t.nodes[function].parent) {
		targets.list[place].excluded = true
		return
	}
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if reference.init || !reference.value_ref {
			continue
		}
		if reference.virtual {
			targets.list[place].excluded = true
			return
		}
		identifier := c.un_reference_node(t, reference.identifier) or { continue }
		if unc_is_in_type_query(t, identifier) {
			continue
		}
		call := unfunctions_call_of(t, identifier)
		targets.add(place, if def.kind == .class_name && !un_is_type(t, call, .new_expression) {
			-1
		} else {
			call
		})
	}
}

// unfunctions_of_definition ports getTrackedFunctionFromDefinition: the function of a definition, or
// the constructor of its class; -1 for none.
fn (mut c Checker) unfunctions_of_definition(t &estree.EsTree, def ScopeDefinition) int {
	node := c.unc_function_or_class_of_definition(t, def)
	if node < 0 || unb_is_function(t, node) {
		return node
	}
	if def.kind == .variable && t.typ(node) == .class_expression && unfunctions_decorated(t, node) {
		return -1
	}
	body := t.node(node, .body) or { return -1 }
	for member in t.list(body, .body) or { []int{} } {
		if t.typ(member) == .method_definition
			&& (t.string_of(member, .kind) or { '' }) == 'constructor' {
			return t.node(member, .value) or { -1 }
		}
	}
	return -1
}

// unfunctions_private_method ports getPrivateMethodFunction: the function of the private method that
// `object.#name` names, -1 for none.
fn unfunctions_private_method(t &estree.EsTree, member int) int {
	name := t.string_of(t.node(member, .property) or { return -1 }, .name) or { return -1 }
	for ancestor := t.nodes[member].parent; ancestor >= 0; ancestor = t.nodes[ancestor].parent {
		if t.typ(ancestor) != .class_body {
			continue
		}
		for element in t.list(ancestor, .body) or { []int{} } {
			key := t.node(element, .key) or { continue }
			if t.typ(key) != .private_identifier || (t.string_of(key, .name) or { '' }) != name {
				continue
			}
			return if t.typ(element) == .method_definition
				&& (t.string_of(element, .kind) or { '' }) == 'method' {
				t.node(element, .value) or { -1 }
			} else {
				-1
			}
		}
	}
	return -1
}

// unfunctions_integer_option is the only option of a rule, an integer of at least `minimum`.
fn unfunctions_integer_option(rule string, options []json2.Any, name string, minimum int, default_value int) !int {
	o := option_object(rule, options, [name])!
	written := o.values[name] or { return default_value }
	number := json_number(written)
	if json_kind(written) != .number || number < minimum || number != math.floor(number) {
		return error('option `${name}` of `${rule}` must be an integer, ${minimum} or more')
	}
	// Nothing is that long: a larger number means the same.
	return if number > 0x3fffffff { 0x3fffffff } else { int(number) }
}
