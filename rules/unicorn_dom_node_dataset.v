module rules

import estree
import json2
import time

// Port of the `unicorn/dom-node-dataset` rule of eslint-plugin-unicorn 81.0.2, with its option
// (preferAttributes), fixes and suggestions.

const udnd_messages = {
	'prefer-dataset':               'Prefer `.dataset` over `{{method}}(…)`.'
	'prefer-dataset/suggestion':    'Switch to `.dataset`.'
	'prefer-attributes':            'Prefer `.{{method}}(…)` over `.dataset`.'
	'prefer-attributes/suggestion': 'Switch to `getAttribute()`.'
}

// Names inherited from `Object.prototype`, never a real `data-*` attribute.
const udnd_inherited_members = ['constructor', 'hasOwnProperty', 'isPrototypeOf', 'propertyIsEnumerable',
	'toLocaleString', 'toString', 'valueOf', '__proto__', '__defineGetter__', '__defineSetter__',
	'__lookupGetter__', '__lookupSetter__']

struct UdndOptions {
	prefer_attributes bool
}

fn udnd_options(options []json2.Any) !UdndOptions {
	o := option_object(unicorn_dom_node_dataset, options, ['preferAttributes'])!
	return UdndOptions{
		prefer_attributes: o.bool_value('preferAttributes')!
	}
}

fn (mut c Checker) lint_unicorn_dom_node_dataset(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := udnd_options(c.rule_options(unicorn_dom_node_dataset))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !opts.prefer_attributes {
			if t.typ(node) == .call_expression {
				stats.checked++
				findings << c.udnd_attribute_call(mut ctx, node) or { continue }
			}
			continue
		}
		match t.typ(node) {
			.binary_expression {
				stats.checked++
				if t.string_of(node, .operator) or { '' } == 'in' {
					findings << c.udnd_has_attribute(mut ctx, node, t.node(node, .left) or { continue }, t.node(node,
						.right) or { continue }) or { continue }
				}
			}
			.call_expression {
				stats.checked++
				findings << c.udnd_own_call(mut ctx, node) or { continue }
			}
			.variable_declarator {
				stats.checked++
				findings << c.udnd_declarator(mut ctx, node) or { continue }
			}
			.member_expression {
				stats.checked++
				findings << c.udnd_member(mut ctx, node) or { continue }
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// udnd_inheriting_children ports getInheritingChildren: the expression positions that inherit the
// allowance of `in` of what is around them.
fn udnd_inheriting_children(t &estree.EsTree, node int) []int {
	return match t.typ(node) {
		.binary_expression, .logical_expression {
			[t.node(node, .left) or { return [] }, t.node(node, .right) or { return [] }]
		}
		.conditional_expression {
			[t.node(node, .test) or { return [] }, t.node(node, .alternate) or { return [] }]
		}
		.assignment_expression {
			[t.node(node, .right) or { return [] }]
		}
		.sequence_expression {
			t.list(node, .expressions) or { return [] }
		}
		.arrow_function_expression {
			[t.node(node, .body) or { return [] }]
		}
		else {
			if unb_is_ts_wrapper(t, node) {
				[t.node(node, .expression) or { return [] }]
			} else {
				[]int{}
			}
		}
	}
}

// udnd_has_exposed_in ports hasExposedInOperator.
fn (c &Checker) udnd_has_exposed_in(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	if c.un_is_parenthesized(t, tokens, node) {
		return false
	}
	if t.typ(node) == .binary_expression && t.string_of(node, .operator) or { '' } == 'in' {
		return true
	}
	for child in udnd_inheriting_children(t, node) {
		if c.udnd_has_exposed_in(t, tokens, child) {
			return true
		}
	}
	return false
}

// udnd_needs_parens_for_in ports needsParenthesesForInOperator: the replacement of the call would
// expose an `in` in the initializer of a `for`.
fn (c &Checker) udnd_needs_parens_for_in(t &estree.EsTree, tokens &SourceTokens, expression int, call int) bool {
	sequence := t.nodes[call].parent
	if !un_is_type(t, sequence, .sequence_expression) {
		return false
	}
	statement := t.nodes[sequence].parent
	return un_is_type(t, statement, .for_statement) && t.node(statement, .init) or { -1 } == sequence
		&& !c.un_is_parenthesized(t, tokens, call) && !c.un_is_parenthesized(t, tokens, sequence)
		&& c.udnd_has_exposed_in(t, tokens, expression)
}

// udnd_dash_to_camel ports dashToCamelCase.
fn udnd_dash_to_camel(name string) string {
	mut out := []u8{cap: name.len}
	for i := 0; i < name.len; i++ {
		if name[i] == `-` && i + 1 < name.len && name[i + 1] >= `a` && name[i + 1] <= `z` {
			i++
			out << name[i] - 32
			continue
		}
		out << name[i]
	}
	return out.bytestr()
}

// udnd_camel_to_dash ports camelCaseToDash.
fn udnd_camel_to_dash(name string) string {
	mut out := 'data-'.bytes()
	for ch in name.bytes() {
		if ch >= `A` && ch <= `Z` {
			out << `-`
			out << ch + 32
		} else {
			out << ch
		}
	}
	return out.bytestr()
}

// udnd_is_dataset ports isDatasetAccess.
fn udnd_is_dataset(t &estree.EsTree, node int) bool {
	return un_is_member(t, node, properties: ['dataset'])
}

// udnd_is_unsafe_key ports isUnsafeDatasetKey: the key is inherited, has a dash, or has a character
// that no attribute name can have.
fn udnd_is_unsafe_key(key string) bool {
	return key in udnd_inherited_members || key.contains('-')
		|| key.runes().any(is_js_space(it) || it <= 0x1f || it in [`"`, `'`, `/`, `<`, `=`, `>`])
}

// udnd_problem is a report of the inverse direction.
fn (c &Checker) udnd_problem(t &estree.EsTree, node int, method string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-attributes'
		data:       {
			'method': method
		}
	}
}

fn udnd_suggest(finding Finding, fix Fix) Finding {
	return Finding{
		...finding
		suggestions: [Suggestion{
			message_id: 'prefer-attributes/suggestion'
			fix:        fix
		}]
	}
}

// udnd_has_attribute ports getHasAttributeReport: `'foo' in element.dataset` and the calls that ask
// for an own property of a dataset.
fn (mut c Checker) udnd_has_attribute(mut ctx UnCtx, node int, key_node int, dataset int) ?Finding {
	t := ctx.t
	key := un_static_string_value(t, key_node)?
	if !udnd_is_dataset(t, dataset) {
		return none
	}
	object := t.node(dataset, .object)?
	if udnd_is_unsafe_key(key) || c.undom_is_known_non_dom_node(mut ctx, object) {
		return none
	}
	finding := c.udnd_problem(t, node, 'hasAttribute')
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), [unb_node_range(t, object)],
		false) {
		return finding
	}
	chain := if t.flag(dataset, .optional) or { false } { '?.' } else { '.' }
	name := unb_escape_string(udnd_camel_to_dash(key), undom_quote_of(t, key_node))
	mut text := '${c.unb_member_object_text(t, ctx.tokens, object, node)}${chain}hasAttribute(${name})'
	if c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(t.nodes[node].start, false), text) {
		text = ';${text}'
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
	}
}

// udnd_own_call: `Object.hasOwn(element.dataset, 'foo')`, `element.dataset.hasOwnProperty('foo')`.
fn (mut c Checker) udnd_own_call(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if un_is_method_call(t, node,
		objects:          ['Object']
		methods:          ['hasOwn']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) {
		arguments := t.list(node, .arguments)?
		if udnd_is_dataset(t, arguments[0]) && un_static_string_value(t, arguments[1]) != none {
			return c.udnd_has_attribute(mut ctx, node, arguments[1], arguments[0])
		}
	}
	if un_is_method_call(t, node,
		methods:          ['hasOwnProperty']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return c.udnd_has_attribute(mut ctx, node, (t.list(node, .arguments)?)[0], t.node(t.node(node,
			.callee)?, .object)?)
	}
	return none
}

// udnd_is_callee_or_tag: the parent calls the node or uses it as a template tag.
fn udnd_is_callee_or_tag(t &estree.EsTree, parent int, node int) bool {
	return (un_is_type(t, parent, .call_expression) && t.node(parent, .callee) or { -1 } == node)
		|| (un_is_type(t, parent, .tagged_template_expression)
			&& t.node(parent, .tag) or { -1 } == node)
}

// udnd_variable_reads ports getDatasetVariableReadMembers: the members that read an attribute
// through the variable, none if a reference is anything else.
fn (mut c Checker) udnd_variable_reads(mut ctx UnCtx, v int) ?[]int {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	mut members := []int{}
	for r in tree.variables[v].references {
		reference := tree.references[r]
		// The write of the initializer is the declaration itself.
		if reference.init {
			continue
		}
		identifier := c.es_index_of(t, reference.identifier)?
		member := t.nodes[identifier].parent
		if !un_is_type(t, member, .member_expression)
			|| t.node(member, .object) or { -1 } != identifier || t.flag(member, .optional) or {
			false
		} {
			return none
		}
		if udnd_is_unsafe_key(c.undom_static_property_name(t, member)?) || unb_is_left_hand_side(t, member)
			|| udnd_is_callee_or_tag(t, t.nodes[member].parent, member) {
			return none
		}
		members << member
	}
	return members
}

// udnd_is_element_stable ports isElementStableAcrossUsages: the element is the same variable, never
// written, where each member is.
fn (mut c Checker) udnd_is_element_stable(mut ctx UnCtx, object int, members []int) bool {
	t := ctx.t
	name := t.string_of(object, .name) or { return false }
	tree := c.scope_tree(ctx.root)
	element := tree.find_variable(c.un_scope_of(&ctx, object), name, -1)
	for member in members {
		if tree.find_variable(c.un_scope_of(&ctx, member), name, -1) != element {
			return false
		}
	}
	return !unb_has_write_after_initialization(tree, element)
}

// udnd_is_replaceable_declaration: the declaration has one declarator and is not the head of a loop
// or exported.
fn udnd_is_replaceable_declaration(t &estree.EsTree, declaration int) bool {
	parent := t.nodes[declaration].parent
	return (t.list(declaration, .declarations) or { []int{} }).len == 1 && parent >= 0
		&& !t.typ(parent).type_name().starts_with('For')
		&& t.typ(parent) != .export_named_declaration
}

// udnd_inline_fix ports getDatasetVariableInlineFix: `const data = element.dataset` goes away and
// each `data.fooBar` becomes a call of getAttribute().
fn (mut c Checker) udnd_inline_fix(mut ctx UnCtx, declarator int) ?Fix {
	t := ctx.t
	object := t.node(t.node(declarator, .init)?, .object)?
	declaration := t.nodes[declarator].parent
	v := c.un_find_variable(&ctx, t.node(declarator, .id)?)
	if v < 0 {
		return none
	}
	members := c.udnd_variable_reads(mut ctx, v)?
	if members.len == 0 || t.string_of(declaration, .kind)? != 'const'
		|| !udnd_is_replaceable_declaration(t, declaration) || t.typ(object) != .identifier
		|| !c.udnd_is_element_stable(mut ctx, object, members)
		|| c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, declaration), [], false) {
		return none
	}
	object_text := c.unb_member_object_text(t, ctx.tokens, object, -1)
	mut fixes := [
		c.unc_remove_statement(t, ctx.tokens, declaration, declaration, false),
	]
	for member in members {
		if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, member), [], false) {
			return none
		}
		name := udnd_camel_to_dash(c.undom_static_property_name(t, member)?)
		quote := undom_quote_of(t, t.node(member, .property)?)
		mut text := '${object_text}.getAttribute(${unb_escape_string(name, quote)})'
		if c.unb_is_in_unparenthesized_new_callee(t, ctx.tokens, member) {
			text = '(${text})'
		}
		fixes << fix_replace_range(t.nodes[member].start, t.nodes[member].end, text)
	}
	has_fix, fix := c.merge_fixes(fixes) or { return none }
	return if has_fix { fix } else { none }
}

// udnd_pattern_key is the static key of a property of a pattern.
fn udnd_pattern_key(t &estree.EsTree, property int) ?string {
	key := t.node(property, .key)?
	if !(t.flag(property, .computed) or { false }) && t.typ(key) == .identifier {
		return t.string_of(key, .name)
	}
	return un_static_string_value(t, key)
}

// udnd_is_simple_property ports isSimpleDatasetProperty.
fn udnd_is_simple_property(t &estree.EsTree, property int) bool {
	return t.typ(property) == .property && !(t.flag(property, .computed) or { false })
		&& un_is_type(t, t.node(property, .key) or { -1 }, .identifier)
		&& un_is_type(t, t.node(property, .value) or { -1 }, .identifier)
}

// udnd_declarator is the listener of VariableDeclarator: a dataset kept in a variable or
// destructured.
fn (mut c Checker) udnd_declarator(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	dataset := t.node(node, .init)?
	id := t.node(node, .id)?
	if !udnd_is_dataset(t, dataset) || t.typ(id) !in [.object_pattern, .identifier] {
		return none
	}
	object := t.node(dataset, .object)?
	if c.undom_is_known_non_dom_node(mut ctx, object) {
		return none
	}
	if t.typ(id) == .identifier {
		finding := c.udnd_problem(t, dataset, 'getAttribute')
		if fix := c.udnd_inline_fix(mut ctx, node) {
			return udnd_suggest(finding, fix)
		}
		return finding
	}
	properties := t.list(id, .properties)?
	for property in properties {
		if t.typ(property) == .property
			&& udnd_is_unsafe_key(udnd_pattern_key(t, property) or { return none }) {
			return none
		}
	}
	declaration := t.nodes[node].parent
	if properties.len == 0 || !udnd_is_replaceable_declaration(t, declaration)
		|| c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, declaration), [
			unb_node_range(t, object),
		], false) || !properties.all(udnd_is_simple_property(t, it))
		|| (properties.len != 1 && t.typ(object) != .identifier) {
		return c.udnd_problem(t, dataset, 'getAttribute')
	}
	object_text := c.unb_member_object_text(t, ctx.tokens, object, -1)
	kind := t.string_of(declaration, .kind)?
	mut declarations := []string{}
	for property in properties {
		name := unb_escape_string(udnd_camel_to_dash(t.string_of(t.node(property, .key)?, .name)?),
			"'")
		value := t.string_of(t.node(property, .value)?, .name)?
		declarations << '${kind} ${value} = ${object_text}.getAttribute(${name})'
	}
	text := declarations.join(';${c.unb_linebreak()}${c.un_indent_string(t, declaration)}') + ';'
	return udnd_suggest(c.udnd_problem(t, node, 'getAttribute'), fix_replace_range(t.nodes[declaration].start,
		t.nodes[declaration].end, text))
}

// udnd_member is the listener of MemberExpression: `element.dataset.foo`.
fn (mut c Checker) udnd_member(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	dataset := t.node(node, .object)?
	if !udnd_is_dataset(t, dataset) {
		return none
	}
	object := t.node(dataset, .object)?
	if c.undom_is_known_non_dom_node(mut ctx, object) {
		return none
	}
	key := c.undom_static_property_name(t, node)?
	if udnd_is_unsafe_key(key) || t.flag(node, .optional) or { false } {
		return none
	}
	mut parent := t.nodes[node].parent
	if un_is_type(t, parent, .chain_expression) {
		parent = t.nodes[parent].parent
	}
	if udnd_is_callee_or_tag(t, parent, node) || un_is_type(t, parent, .update_expression) {
		return none
	}
	is_write := un_is_type(t, parent, .assignment_expression)
		&& t.node(parent, .left) or { -1 } == node
	if is_write && t.string_of(parent, .operator)? != '=' {
		return none
	}
	is_delete := un_is_type(t, parent, .unary_expression)
		&& t.string_of(parent, .operator) or { '' } == 'delete'
	if !is_write && !is_delete && unb_is_left_hand_side(t, node) {
		return none
	}
	method := if is_write {
		'setAttribute'
	} else if is_delete {
		'removeAttribute'
	} else {
		'getAttribute'
	}
	finding := c.udnd_problem(t, node, method)
	replaced := if is_write || is_delete { parent } else { node }
	mut preserved := [unb_node_range(t, object)]
	if is_write {
		if !unc_is_value_not_usable(t, parent) {
			return finding
		}
		preserved << unb_node_range(t, t.node(parent, .right)?)
	} else if is_delete && !unc_is_expression_statement(t, t.nodes[parent].parent) {
		return finding
	}
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, replaced), preserved, false) {
		return finding
	}
	chain := if t.flag(dataset, .optional) or { false } { '?.' } else { '.' }
	name := unb_escape_string(udnd_camel_to_dash(key), undom_quote_of(t, t.node(node, .property)?))
	mut text := '${c.unb_member_object_text(t, ctx.tokens, object, replaced)}${chain}${method}(${name}'
	if is_write {
		text += ', ${c.un_parenthesized_text(t, ctx.tokens, t.node(parent, .right)?)})'
	} else {
		text += ')'
	}
	if is_delete
		&& c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(t.nodes[parent].start, false), text) {
		text = ';${text}'
	}
	if !is_write && !is_delete && c.unb_is_in_unparenthesized_new_callee(t, ctx.tokens, node) {
		text = '(${text})'
	}
	fix := fix_replace_range(t.nodes[replaced].start, t.nodes[replaced].end, text)
	if is_write || is_delete {
		return Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	}
	return udnd_suggest(finding, fix)
}

// udnd_attribute_call is the listener of the default direction: `element.getAttribute('data-foo')`.
fn (mut c Checker) udnd_attribute_call(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['setAttribute']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) && !un_is_method_call(t, node,
		methods:          ['removeAttribute', 'hasAttribute']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) && !un_is_method_call(t, node,
		methods:          ['getAttribute']
		arguments_length: 1
		optional_call:    false
	) {
		return none
	}
	name := un_static_string_value(t, (t.list(node, .arguments)?)[0])?
	callee := t.node(node, .callee)?
	receiver := t.node(callee, .object)?
	if c.undom_is_known_non_dom_node(mut ctx, receiver) || (t.typ(receiver) == .identifier
		&& t.string_of(receiver, .name)? == 'document'
		&& c.unb_is_global_identifier(ctx.root, t, receiver)) {
		return none
	}
	method := t.string_of(t.node(callee, .property)?, .name)?
	// Playwright's `Locator#getAttribute()` returns a promise.
	parent := t.nodes[node].parent
	outer := if un_is_type(t, parent, .chain_expression) { parent } else { node }
	if method == 'getAttribute' && un_is_type(t, t.nodes[outer].parent, .await_expression) {
		return none
	}
	attribute := uisf_js_lower(name)
	if !attribute.starts_with('data-') {
		return none
	}
	key := udnd_dash_to_camel(attribute[5..])
	if key in udnd_inherited_members {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-dataset'
		data:       {
			'method': method
		}
	}
	fix := c.udnd_dataset_fix(mut ctx, node, method, key) or { return finding }
	if method == 'getAttribute' {
		return Finding{
			...finding
			suggestions: [Suggestion{
				message_id: 'prefer-dataset/suggestion'
				fix:        fix
			}]
		}
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix
	}
}

// udnd_dataset_fix ports getFix.
fn (mut c Checker) udnd_dataset_fix(mut ctx UnCtx, node int, method string, key string) ?Fix {
	t := ctx.t
	callee := t.node(node, .callee)?
	object := t.node(callee, .object)?
	arguments := t.list(node, .arguments)?
	if method == 'setAttribute'
		&& (unb_has_optional_chain_element(t, callee) || !unc_is_value_not_usable(t, node)) {
		return none
	}
	if method == 'removeAttribute' && !unc_is_expression_statement(t, t.nodes[node].parent) {
		return none
	}
	mut preserved := [unb_node_range(t, object)]
	if method == 'setAttribute' {
		preserved << unb_node_range(t, arguments[1])
	}
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), preserved, false) {
		return none
	}
	quoted := unb_escape_string(key, undom_quote_of(t, arguments[0]))
	replacement := if method in ['setAttribute', 'getAttribute'] { node } else { -1 }
	optional := if t.flag(callee, .optional) or { false } { '?' } else { '' }
	dataset := '${c.unb_member_object_text(t, ctx.tokens, object, replacement)}${optional}.dataset'
	mut text := if un_is_identifier_name(key) {
		'${dataset}.${key}'
	} else {
		'${dataset}[${quoted}]'
	}
	match method {
		'setAttribute' {
			value := c.un_parenthesized_text(t, ctx.tokens, arguments[1])
			text += if c.udnd_needs_parens_for_in(t, ctx.tokens, arguments[1], node) {
				' = (${value})'
			} else {
				' = ${value}'
			}
		}
		'removeAttribute' {
			text = 'delete ${text}'
		}
		'hasAttribute' {
			text = 'Object.hasOwn(${dataset}, ${quoted})'
		}
		else {}
	}
	return fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
}
