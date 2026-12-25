module rules

import estree
import time
import tsgo { handle_index, handle_path }

// Port of the `unicorn/no-useless-override` rule of eslint-plugin-unicorn 81.0.2: a method that only
// forwards its arguments to the method of the super class. In TypeScript (every file veslint reads) it
// takes the types to know that the inherited signature is the same, so without them nothing is
// reported.

const unuo_messages = {
	'no-useless-override': 'Useless override; this method only forwards to `{{superCall}}(…)`.'
}

fn (mut c Checker) lint_unicorn_no_useless_override(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	// isTypeScriptFile, a SourceFile of ScriptKind TS or TSX, or hasTypeScriptSvelteScript.
	is_typescript := c.is_typescript_source() || c.is_svelte()
	for method in 0 .. t.nodes.len {
		if t.typ(method) != .method_definition || unclasses_text(t, method, .kind) != 'method' {
			continue
		}
		stats.checked++
		function := unclasses_child(t, method, .value)
		if unclasses_text(t, method, .accessibility) != '' || unclasses_flag(t, method, .optional)
			|| unclasses_has_decorators(t, method)
			|| unclasses_list(t, function, .params).any(unclasses_has_decorators(t, it)) {
			continue
		}
		class := t.nodes[t.nodes[method].parent].parent
		if t.node(class, .super_class) == none {
			continue
		}
		callee := unuo_super_callee(t, function)
		if callee < 0 {
			continue
		}
		name := c.unuo_key(root, t, method) or { continue }
		if c.unuo_key(root, t, callee) or { '' } != name {
			continue
		}
		is_static := unclasses_flag(t, method, .static_)
		if (name == undesc_string_key('constructor') && !is_static)
			|| (is_static && name in [undesc_string_key('name'), undesc_string_key('length')])
			|| c.unuo_has_other_definition(root, t, method, name)
			|| (is_typescript && !c.unuo_has_equivalent_signature(t, method, callee, mut types)!) {
			continue
		}
		mut fixes := []Fix{}
		// The comments inside the method are not removed.
		if tokens.comments_inside(t.nodes[method].start, t.nodes[method].end).len == 0 {
			fixes = c.unuo_remove(t, tokens, method)
		}
		has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
		findings << Finding{
			stmt:       c.es_tree_position(t, unclasses_child(t, method, .key))
			message_id: 'no-useless-override'
			data:       {
				'superCall': c.un_text(t, callee)
			}
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unuo_key ports getMethodKey: the key of a method or of a member expression, none when it is not
// known or evaluating it has side effects.
fn (mut c Checker) unuo_key(root C.vt_node, t &estree.EsTree, node int) ?string {
	if unclasses_flag(t, node, .computed) {
		is_member := t.typ(node) == .member_expression
		key := unclasses_child(t, node, if is_member { estree.Key.property } else { estree.Key.key })
		if unb_has_possible_side_effect(t, key) {
			return none
		}
	}
	return c.undesc_property_key(root, t, node)
}

// unuo_super_callee ports the syntactic part of getForwardedSuperCall: the `super.method` of a function
// that is only `(...args) { return super.method(...args); }`, -1 for another one.
fn unuo_super_callee(t &estree.EsTree, function int) int {
	if t.typ(function) != .function_expression || t.node(function, .body) == none
		|| unclasses_flag(t, function, .async) || unclasses_flag(t, function, .generator)
		|| t.node(function, .type_parameters) != none || t.node(function, .return_type) != none {
		return -1
	}
	call := unb_function_return_expression(t, function)
	if !un_is_type(t, call, .call_expression) || unclasses_flag(t, call, .optional)
		|| unb_has_type_arguments(t, call) {
		return -1
	}
	callee := unclasses_child(t, call, .callee)
	if !un_is_type(t, callee, .member_expression) || unclasses_flag(t, callee, .optional)
		|| !un_is_type(t, unclasses_child(t, callee, .object), .super) {
		return -1
	}
	arguments := unclasses_list(t, call, .arguments)
	params := unclasses_list(t, function, .params)
	if params.len != 1 || arguments.len != 1 || t.typ(params[0]) != .rest_element
		|| t.typ(arguments[0]) != .spread_element {
		return -1
	}
	param := unclasses_child(t, params[0], .argument)
	argument := unclasses_child(t, arguments[0], .argument)
	if !un_is_type(t, param, .identifier) || !un_is_type(t, argument, .identifier)
		|| unclasses_text(t, param, .name) != unclasses_text(t, argument, .name) {
		return -1
	}
	return callee
}

// unuo_has_other_definition ports hasOtherMethodDefinition: without the method, another definition (or
// overload) of it would be left.
fn (mut c Checker) unuo_has_other_definition(root C.vt_node, t &estree.EsTree, method int, name string) bool {
	for member in unclasses_list(t, t.nodes[method].parent, .body) {
		if member == method || t.typ(member) != .method_definition
			|| unclasses_text(t, member, .kind) == 'constructor'
			|| unclasses_flag(t, member, .static_) != unclasses_flag(t, method, .static_) {
			continue
		}
		key := c.unuo_key(root, t, member) or {
			if unclasses_flag(t, member, .computed) {
				return true
			}
			continue
		}
		if key == name {
			return true
		}
	}
	return false
}

// unuo_has_equivalent_signature ports hasEquivalentPublicSignature: the inherited method is public and
// has the same signature.
fn (mut c Checker) unuo_has_equivalent_signature(t &estree.EsTree, method int, callee int, mut types UnbTypeContext) !bool {
	typ := c.unb_type_of(t, callee, types.abs_path, mut types.stats) or { return false }
	signatures := c.signatures_of(typ, signature_kind_call)!
	if signatures.len != 1 {
		return false
	}
	inherited := signatures[0]
	if inherited.declaration == '' || inherited.type_parameters.len > 0
		|| inherited.this_parameter != 0 || c.type_predicate(inherited.id)!.found {
		return false
	}
	property := unclasses_child(t, callee, .property)
	member := c.unb_symbol_at(t, property, mut types) or { return false }
	if inherited.declaration !in member.declarations
		|| !c.unuo_is_public_rest_declaration(inherited.declaration)! {
		return false
	}
	span := member_span(t.ts_node(method) or { return false })
	c.resolve_spans([span], types.abs_path, mut types.stats)!
	handle := c.nodes.handle(span.key) or { return false }
	signature := c.client.signature_from_declaration(c.snapshot, c.project, handle)!
	if signature.id == 0 {
		return false
	}
	inherited_parameters := c.signature_parameters(inherited)!
	parameters := c.signature_parameters(signature)!
	return inherited_parameters.len == 1 && parameters.len > 0
		&& c.symbol_type(parameters[0].id)!.id == c.symbol_type(inherited_parameters[0].id)!.id
		&& c.return_type(signature.id)!.id == c.return_type(inherited.id)!.id
}

// unuo_is_public_rest_declaration tells whether the declaration of a method is not private nor
// protected (by a modifier or a JSDoc tag) and its first parameter is a rest one.
fn (mut c Checker) unuo_is_public_rest_declaration(handle string) !bool {
	tree := c.declaration_ast(handle_path(handle))!
	index := handle_index(handle)
	for modifier in tree.node_children(tree.node_child(index, 'modifiers')) {
		if tree.node_source_text(modifier) in ['private', 'protected'] {
			return false
		}
	}
	for comment in tree.node_jsdocs(index) {
		for tag in tree.node_children(tree.node_child(comment, 'tags')) {
			if tree.node_text(tree.node_child(tag, 'tagName')) in ['private', 'protected'] {
				return false
			}
		}
	}
	parameters := tree.node_children(tree.node_child(index, 'parameters'))
	return parameters.len > 0 && tree.node_child(parameters[0], 'dotDotDotToken') != 0
}

// unuo_remove ports removeMethod.
fn (c &Checker) unuo_remove(t &estree.EsTree, tokens &SourceTokens, method int) []Fix {
	mut fixes := []Fix{}
	previous := unc_previous_node(t, method)
	if previous >= 0 && unc_next_node(t, method) >= 0 {
		has_initializer := t.typ(previous) in [.property_definition, .accessor_property]
			&& t.node(previous, .value) != none
		if has_initializer || t.node(previous, .type_annotation) != none {
			if last := un_last_token(t, tokens, previous) {
				// The next member can start with `[` or `*`.
				if c.token_text(last) != ';' {
					fixes << fix_insert_at(last.end, ';')
				}
			}
		}
	}
	fixes << c.un_replace_node_and_spaces_before(t, tokens, method, '')
	return fixes
}
