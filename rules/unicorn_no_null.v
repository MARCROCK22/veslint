module rules

import estree
import json2
import time
import tsgo { handle_path }

// Port of the `unicorn/no-null` rule of eslint-plugin-unicorn 81.0.2, with its options, its fix and its
// suggestions.

const unnull_messages = {
	'error':   'Use `undefined` instead of `null`.'
	'replace': 'Replace `null` with `undefined`.'
	'remove':  'Remove `null`.'
}

struct UnnullOptions {
	check_arguments       bool
	check_strict_equality bool
}

// unnull_options reads the options, `checkArguments` (true without it) and `checkStrictEquality`.
fn unnull_options(options []json2.Any) !UnnullOptions {
	o := option_object(unicorn_no_null, options, ['checkArguments', 'checkStrictEquality'])!
	return UnnullOptions{
		check_arguments:       'checkArguments' !in o.values || o.bool_value('checkArguments')!
		check_strict_equality: o.bool_value('checkStrictEquality')!
	}
}

// UnnullRequirement is what the types say of a `null`: whether they ask for it, or nothing.
enum UnnullRequirement {
	unknown
	not_required
	required
}

// unnull_argument_index is the place of the node in the arguments of a call or a `new`, -1 for none.
fn unnull_argument_index(t &estree.EsTree, node int) int {
	parent := t.nodes[node].parent
	if parent < 0 || t.typ(parent) !in [.call_expression, .new_expression] {
		return -1
	}
	return (t.list(parent, .arguments) or { []int{} }).index(node)
}

// unnull_is_use_ref ports isReactUseReferenceCall.
fn unnull_is_use_ref(t &estree.EsTree, node int) bool {
	return un_is_call(t, node, names: ['useRef'], arguments_length: 1, optional: false)
		|| un_is_method_call(t, node,
			objects:          ['React']
			methods:          ['useRef']
			arguments_length: 1
			optional_call:    false
			optional_member:  false
		)
}

// unnull_is_browser_argument ports isBrowserNullArgument: `null` in the place of a method of the DOM, of
// WebGL or of WebRTC that takes it. `index` is the place of the argument.
fn unnull_is_browser_argument(t &estree.EsTree, call int, index int) bool {
	if index == 0 {
		return un_is_method_call(t, call,
			methods:          ['createAttributeNS', 'getAttributeNS', 'getAttributeNodeNS',
				'removeAttributeNS', 'hasAttributeNS', 'getElementsByTagNameNS']
			arguments_length: 2
		)
			|| un_is_method_call(t, call,
				methods:           ['createElementNS']
				minimum_arguments: 2
				maximum_arguments: 3
			)
			|| un_is_method_call(t, call, methods: ['setAttributeNS'], arguments_length: 3)
			|| un_is_method_call(t, call,
				methods:          ['lookupNamespaceURI', 'useProgram', 'bindVertexArray', 'replaceTrack']
				arguments_length: 1
			)
	}
	return index == 1 && un_is_method_call(t, call,
		methods:          ['bindBuffer', 'bindFramebuffer', 'bindRenderbuffer', 'bindTexture']
		arguments_length: 2
	)
}

// unnull_is_known_argument tells whether the node is an argument that the rule always lets be `null`:
// `Object.create(null)`, `useRef(null)`, `foo.insertBefore(bar, null)` and
// `Object.setPrototypeOf(foo, null)`.
fn unnull_is_known_argument(t &estree.EsTree, call int, index int) bool {
	if index == 0 {
		return un_is_method_call(t, call,
			objects:           ['Object']
			methods:           ['create']
			minimum_arguments: 1
			maximum_arguments: 2
			optional_call:     false
			optional_member:   false
		) || unnull_is_use_ref(t, call)
	}
	return index == 1 && (un_is_method_call(t, call,
		methods:          ['insertBefore']
		arguments_length: 2
		optional_call:    false
	) || un_is_method_call(t, call,
		objects:          ['Object', 'Reflect']
		methods:          ['setPrototypeOf']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	))
}

// unnull_is_external tells whether the declaration is in a default library or in a dependency.
fn (mut c Checker) unnull_is_external(declaration string) !bool {
	file := c.file_metadata(handle_path(declaration))!
	return file.is_default_library || file.is_from_external_library
}

// unnull_contextual_requirement: `null` is required when the contextual type of the node takes it and does
// not take `undefined`.
fn (mut c Checker) unnull_contextual_requirement(ctx &UnCtx, node int) !UnnullRequirement {
	c.un_ts_type(ctx, node) or { return .unknown }
	typ := c.contextual_type(ctx.t.ts_node(node) or { return .unknown })!
	if typ.is_null() {
		return .unknown
	}
	return if c.assignable(c.intrinsic('getNullType')!.id, typ.id)!
		&& !c.assignable(c.intrinsic('getUndefinedType')!.id, typ.id)! {
		.required
	} else {
		.not_required
	}
}

// unnull_argument_requirement ports getNullArgumentRequirementFromTypes: whether the types of a
// dependency ask for `null` in the argument.
fn (mut c Checker) unnull_argument_requirement(ctx &UnCtx, call int, argument int) !UnnullRequirement {
	t := ctx.t
	typ := c.un_ts_type(ctx, t.node(call, .callee) or { return .unknown }) or { return .unknown }
	if !c.unc_has_strict_null_checks() {
		return .not_required
	}
	kind := if t.typ(call) == .new_expression {
		signature_kind_construct
	} else {
		signature_kind_call
	}
	signatures := c.signatures_of(c.unc_non_nullable_type(typ)!, kind)!
	// The signatures of the project can be changed by the user, wherever their types come from.
	for signature in signatures {
		if signature.declaration != '' && !c.unnull_is_external(signature.declaration)! {
			return .not_required
		}
	}
	// Neither the argument itself through a generic nor one of several overloads tells.
	if signatures.len != 1 || signatures[0].declaration == ''
		|| signatures[0].type_parameters.len > 0 {
		return .unknown
	}
	return c.unnull_contextual_requirement(ctx, argument)!
}

// unnull_is_typescript_argument ports isTypeScriptNullArgument. `index` is the place of the argument, -1
// for a node that is none.
fn (mut c Checker) unnull_is_typescript_argument(ctx &UnCtx, node int, index int) bool {
	t := ctx.t
	if index < 0 {
		return false
	}
	call := t.nodes[node].parent
	if (t.list(call, .arguments) or { []int{} }).any(t.typ(it) == .spread_element) {
		return false
	}
	requirement := c.unnull_argument_requirement(ctx, call, node) or { UnnullRequirement.unknown }
	return match requirement {
		.required { true }
		.not_required { false }
		.unknown { unnull_is_browser_argument(t, call, index) }
	}
}

// unnull_is_typescript_assignment ports isTypeScriptNullPropertyAssignment: `video.srcObject = null`, for
// a property that a dependency declares and that takes `null` but not `undefined`.
fn (mut c Checker) unnull_is_typescript_assignment(ctx &UnCtx, node int) !bool {
	t := ctx.t
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .assignment_expression) || unconditions_operator(t, parent) != '='
		|| unconditions_right(t, parent) != node {
		return false
	}
	member := unconditions_left(t, parent)
	if t.typ(member) != .member_expression {
		return false
	}
	name := c.rx_property_name(ctx.root, t, member) or { return false }
	typ := c.un_ts_type(ctx, t.node(member, .object) or { return false }) or { return false }
	if !c.unc_has_strict_null_checks() {
		return false
	}
	property := c.property(typ, name)!
	if property.is_null() || property.declarations.len == 0 {
		return false
	}
	for declaration in property.declarations {
		if !c.unnull_is_external(declaration)! {
			return false
		}
	}
	return c.unnull_contextual_requirement(ctx, node)! == .required
}

// unnull_with_removal adds the suggestion of getRemoveSuggestion: what is between `start` and the end of
// the `null` with its parentheses goes, unless a comment is there.
fn (c &Checker) unnull_with_removal(t &estree.EsTree, tokens &SourceTokens, finding Finding, start int, node int) Finding {
	_, end := c.un_parenthesized_range(t, tokens, node)
	if tokens.comments.any(it.start >= start && it.end <= end) {
		return finding
	}
	return c.uncollections_suggest(finding, 'remove', {}, [fix_remove_range(start, end)])
}

// unnull_literal is the problem of a literal `null`, if the rule has one.
fn (mut c Checker) unnull_literal(ctx &UnCtx, node int, o UnnullOptions, is_typescript bool) []Finding {
	t := ctx.t
	outer := unb_outermost_ts(t, node)
	outer_parent := t.nodes[outer].parent
	index := unnull_argument_index(t, outer)
	if (!o.check_strict_equality && un_is_type(t, outer_parent, .binary_expression)
		&& unconditions_operator(t, outer_parent) in ['===', '!=='])
		|| (!o.check_arguments && index >= 0) || (is_typescript
		&& (c.unnull_is_typescript_argument(ctx, outer, index)
			|| c.unnull_is_typescript_assignment(ctx, outer) or { false }))
		|| unnull_is_known_argument(t, outer_parent, index) {
		return []
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'error'
	}
	if un_is_type(t, outer_parent, .unary_expression)
		&& unconditions_operator(t, outer_parent) == 'delete' {
		return [finding]
	}
	mut replacement := []Fix{}
	if c.unc_is_global_name_available(ctx.root, t, 'undefined', node) {
		replacement << fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'undefined')
	}
	parent := t.nodes[node].parent
	if un_is_type(t, parent, .binary_expression) && unconditions_operator(t, parent) in [
		'==',
		'!=',
	] {
		return [c.unarrays2_with_fixes(finding, replacement)]
	}
	mut found := finding
	if un_is_type(t, parent, .return_statement) {
		found = c.unnull_with_removal(t, ctx.tokens, found, t.nodes[parent].start + 'return'.len, node)
	} else if un_is_type(t, parent, .variable_declarator) && t.node(parent, .init) or { -1 } == node {
		// A `const` or a pattern needs its initializer, and a `var` can give a value to a binding that
		// already exists.
		id := t.node(parent, .id) or { -1 }
		if un_is_type(t, id, .identifier)
			&& t.string_of(t.nodes[parent].parent, .kind) or { '' } == 'let' {
			found = c.unnull_with_removal(t, ctx.tokens, found, t.nodes[id].end, node)
		}
	}
	return [c.uncollections_suggest(found, 'replace', {}, replacement)]
}

// unnull_type is the problem of a `null` type, if the rule has one: `useRef<HTMLElement | null>()` is
// how React has it.
fn (c &Checker) unnull_type(t &estree.EsTree, node int) []Finding {
	mut parent := t.nodes[node].parent
	for un_is_type(t, parent, .ts_union_type) {
		parent = t.nodes[parent].parent
	}
	if un_is_type(t, parent, .ts_type_parameter_instantiation)
		&& unnull_is_use_ref(t, t.nodes[parent].parent) {
		return []
	}
	return [
		c.uncollections_suggest(Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'error'
		}, 'replace', {}, [fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'undefined')]),
	]
}

fn (mut c Checker) lint_unicorn_no_null(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := unnull_options(c.rule_options(unicorn_no_null))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	is_typescript := c.unconditions_is_typescript_program()
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .ts_null_keyword {
			stats.checked++
			findings << c.unnull_type(t, node)
		} else if es_tree_is_null_literal(t, node) {
			stats.checked++
			findings << c.unnull_literal(ctx, node, o, is_typescript)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
