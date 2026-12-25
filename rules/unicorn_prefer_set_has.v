module rules

import estree
import json2
import jsregexp
import math
import time

// Port of the `unicorn/prefer-set-has` rule of eslint-plugin-unicorn 81.0.2, with its option
// `minimumItems`, its fix and its suggestion.

const upsethas_messages = {
	'error':      '`{{name}}` should be a `Set`, and use `{{name}}.has()` to check existence or non-existence.'
	'suggestion': 'Switch `{{name}}` to `Set`.'
}

const upsethas_max_array_length = f64(4294967295)

// upsethas_array_methods are methodsReturnsArray: some of them can be an Iterator's, which has no
// `includes()`; the ones of strings that return a string are apart.
const upsethas_array_methods = ['copyWithin', 'fill', 'filter', 'flat', 'flatMap', 'map', 'reverse',
	'sort', 'splice', 'toReversed', 'toSorted', 'toSpliced', 'with', 'split', 'toArray']

struct UpsethasOptions {
	minimum_items f64
}

fn upsethas_options(options []json2.Any) !UpsethasOptions {
	o := option_object(unicorn_prefer_set_has, options, ['minimumItems'])!
	value := o.values['minimumItems'] or { json2.Any(0) }
	number := value.f64()
	if value is string || value is bool || number < 0 || math.floor(number) != number {
		return error('option `minimumItems` of `${unicorn_prefer_set_has}` must be an integer, 0 or more')
	}
	return UpsethasOptions{
		minimum_items: number
	}
}

fn (mut c Checker) lint_unicorn_prefer_set_has(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := upsethas_options(c.rule_options(unicorn_prefer_set_has))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .identifier {
			continue
		}
		stats.checked++
		if finding := c.upsethas_problem(mut ctx, node, opts) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) upsethas_problem(mut ctx UnCtx, node int, opts UpsethasOptions) ?Finding {
	t := ctx.t
	init := c.upsethas_array_initializer(mut ctx, node)?
	if opts.minimum_items > 0 && c.upsethas_known_size(mut ctx, init)? < opts.minimum_items {
		return none
	}
	v := c.un_find_variable(ctx, node)
	if v < 0 {
		return none
	}
	groups := c.upsethas_reference_groups(ctx, v, node)?
	if groups.includes.len == 0 || (groups.extra && !c.upsethas_is_unique_array(mut ctx, init)) {
		return none
	}
	if groups.includes.len == 1 && !upsethas_is_multiple_call(t, groups.includes[0], node) {
		return none
	}
	name := t.string_of(node, .name)?
	mut finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'error'
		data:       {
			'name': name
		}
	}
	mut fixes := []Fix{}
	annotation := t.node(t.node(node, .type_annotation) or { -1 }, .type_annotation) or { -1 }
	mut only_suggest := false
	if annotation >= 0 {
		if text := c.upsethas_set_annotation(ctx, annotation) {
			fixes << fix_replace_range(t.nodes[annotation].start, t.nodes[annotation].end, text)
		} else {
			only_suggest = true
		}
	}
	fixes << fix_insert_at(t.nodes[init].start, 'new Set(')
	fixes << fix_insert_at(t.nodes[init].end, ')')
	for identifier in groups.includes {
		property := t.node(t.nodes[identifier].parent, .property)?
		fixes << fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'has')
	}
	for identifier in groups.lengths {
		property := t.node(t.nodes[identifier].parent, .property)?
		fixes << fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'size')
	}
	finding = if only_suggest {
		c.uncollections_suggest(finding, 'suggestion', finding.data, fixes)
	} else {
		c.uncollections_add_fix(finding, fixes)
	}
	return finding
}

// upsethas_array_initializer ports isArrayVariableDeclaratorIdentifier: the initializer of the
// variable the identifier declares, when it gives an array.
fn (mut c Checker) upsethas_array_initializer(mut ctx UnCtx, node int) ?int {
	t := ctx.t
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .variable_declarator) || t.node(parent, .id) or { -1 } != node {
		return none
	}
	init := t.node(parent, .init)?
	declaration := t.nodes[parent].parent
	if !un_is_type(t, declaration, .variable_declaration) {
		return none
	}
	statement := t.nodes[declaration].parent
	if un_is_type(t, statement, .export_named_declaration)
		&& t.node(statement, .declaration) or { -1 } == declaration {
		return none
	}
	mut visited := map[int]bool{}
	return if c.upsethas_is_array_call(mut ctx, init, mut visited) { init } else { none }
}

// upsethas_is_array_call ports isArrayMethodCall.
fn (mut c Checker) upsethas_is_array_call(mut ctx UnCtx, node int, mut visited map[int]bool) bool {
	t := ctx.t
	if t.typ(node) == .array_expression || un_is_call_or_new(t, node,
		names:    ['Array']
		optional: false
	)
		|| un_is_method_call(t, node,
			objects:         ['Array']
			methods:         ['from', 'of']
			optional_call:   false
			optional_member: false
		) || un_is_method_call(t, node,
		methods:         upsethas_array_methods
		optional_call:   false
		optional_member: false
	) {
		return true
	}
	if !un_is_method_call(t, node,
		methods:         ['slice', 'concat']
		optional_call:   false
		optional_member: false
	) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	return c.upsethas_is_array_receiver(mut ctx, t.node(callee, .object) or { return false }, mut
		visited)
}

// upsethas_is_array_receiver ports isArrayReceiver: `slice()` and `concat()` of a string give a
// string, so the receiver has to be an array for sure.
fn (mut c Checker) upsethas_is_array_receiver(mut ctx UnCtx, receiver int, mut visited map[int]bool) bool {
	node := unb_unwrap_ts(ctx.t, receiver)
	if ctx.t.typ(node) != .identifier {
		return c.upsethas_is_array_call(mut ctx, node, mut visited)
	}
	initializer := c.un_const_initializer(ctx.root, ctx.t, node) or { return false }
	if visited[initializer] {
		return false
	}
	visited[initializer] = true
	return c.upsethas_is_array_receiver(mut ctx, initializer, mut visited)
}

fn upsethas_has_spread(t &estree.EsTree, nodes []int) bool {
	return nodes.any(un_is_type(t, it, .spread_element))
}

fn upsethas_is_array_length(value f64) bool {
	return value >= 0 && value <= upsethas_max_array_length && math.floor(value) == value
}

// upsethas_known_size ports getKnownArraySize.
fn (mut c Checker) upsethas_known_size(mut ctx UnCtx, node int) ?f64 {
	t := ctx.t
	if t.typ(node) == .array_expression {
		elements := t.list(node, .elements)?
		return if upsethas_has_spread(t, elements) { none } else { f64(elements.len) }
	}
	arguments := t.list(node, .arguments) or { return none }
	if un_is_call_or_new(t, node, names: ['Array'], optional: false) {
		// getArrayConstructorSize
		if upsethas_has_spread(t, arguments) {
			return none
		}
		if arguments.len != 1 {
			return f64(arguments.len)
		}
		value := c.un_static_value_if_no_side_effects(mut ctx, arguments[0])?.value
		if value.kind != .number_ {
			return 1
		}
		return if upsethas_is_array_length(value.number) { value.number } else { none }
	}
	if un_is_method_call(t, node,
		objects:         ['Array']
		methods:         ['of']
		optional_call:   false
		optional_member: false
	) {
		return if upsethas_has_spread(t, arguments) { none } else { f64(arguments.len) }
	}
	if un_is_method_call(t, node,
		objects:         ['Array']
		methods:         ['from']
		optional_call:   false
		optional_member: false
	) {
		return c.upsethas_from_size(mut ctx, arguments)
	}
	return none
}

// upsethas_from_size ports getArrayFromSize: the size of `Array.from(…)`.
fn (mut c Checker) upsethas_from_size(mut ctx UnCtx, arguments []int) ?f64 {
	t := ctx.t
	if arguments.len == 0 || t.typ(arguments[0]) == .spread_element {
		return none
	}
	source := arguments[0]
	if t.typ(source) == .array_expression {
		elements := t.list(source, .elements)?
		return if upsethas_has_spread(t, elements) { none } else { f64(elements.len) }
	}
	if text := un_static_string_value(t, source) {
		return f64(jsregexp.runes_of_string(text).len)
	}
	// getObjectLength: `{length: 3}`.
	if t.typ(source) != .object_expression {
		return none
	}
	properties := t.list(source, .properties)?
	if properties.len != 1 || t.typ(properties[0]) != .property
		|| (t.flag(properties[0], .computed) or { false }) {
		return none
	}
	key := t.node(properties[0], .key)?
	if !(t.typ(key) == .identifier && (t.string_of(key, .name) or { '' }) == 'length')
		&& !un_is_literal_string(t, key, 'length') {
		return none
	}
	value := c.un_static_value_if_no_side_effects(mut ctx, t.node(properties[0], .value)?)?.value
	return if value.kind == .number_ && upsethas_is_array_length(value.number) {
		value.number
	} else {
		none
	}
}

// upsethas_is_unique_array ports isKnownUniqueArrayExpression: an array of different constants, which a
// Set gives back as they are (it turns -0 into 0).
fn (mut c Checker) upsethas_is_unique_array(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if t.typ(node) != .array_expression {
		return false
	}
	mut seen := []JsAny{}
	for element in t.list(node, .elements) or { return false } {
		if element < 0 || t.typ(element) == .spread_element {
			return false
		}
		result := c.un_static_value_if_no_side_effects(mut ctx, element) or { return false }
		value := result.value
		if !unc_is_comparable_static_value(value)
			|| (value.kind == .number_ && value.number == 0 && math.signbit(value.number))
			|| seen.any(stv_same_value_zero(it, value)) {
			return false
		}
		seen << value
	}
	return true
}

// UpsethasGroups is what getReferenceGroups gives: `extra` says whether there are uses other than
// `includes()`.
struct UpsethasGroups {
mut:
	includes []int
	lengths  []int
	extra    bool
}

fn (mut c Checker) upsethas_reference_groups(ctx &UnCtx, v int, declared int) ?UpsethasGroups {
	t := ctx.t
	mut groups := UpsethasGroups{}
	for identifier in c.unc_variable_identifiers(ctx.root, t, v) {
		if identifier == declared {
			continue
		}
		if upsethas_is_method_of(t, identifier, 'includes') {
			groups.includes << identifier
		} else if upsethas_is_length_read(t, identifier) {
			groups.lengths << identifier
			groups.extra = true
		} else if upsethas_is_allowed_extra(t, identifier) {
			groups.extra = true
		} else {
			return none
		}
	}
	return groups
}

// upsethas_is_method_of: `identifier.method(argument)`.
fn upsethas_is_method_of(t &estree.EsTree, identifier int, method string) bool {
	parent := t.nodes[identifier].parent
	if parent < 0 {
		return false
	}
	call := t.nodes[parent].parent
	return un_is_method_call(t, call,
		methods:          [method]
		optional_call:    false
		optional_member:  false
		arguments_length: 1
	) && t.node(t.node(call, .callee) or { -1 }, .object) or { -1 } == identifier
}

// upsethas_is_length_read ports isLengthRead.
fn upsethas_is_length_read(t &estree.EsTree, identifier int) bool {
	parent := t.nodes[identifier].parent
	if !un_is_member(t, parent, computed: false, optional: false)
		|| t.node(parent, .object) or { -1 } != identifier {
		return false
	}
	property := t.node(parent, .property) or { return false }
	if t.typ(property) != .identifier || (t.string_of(property, .name) or { '' }) != 'length'
		|| unb_is_left_hand_side(t, parent) {
		return false
	}
	grandparent := t.nodes[parent].parent
	return !(un_is_type(t, grandparent, .call_expression)
		&& t.node(grandparent, .callee) or { -1 } == parent)
}

// upsethas_is_allowed_extra ports isAllowedExtraReference: a `for…of`, a spread or `forEach(x => …)`.
fn upsethas_is_allowed_extra(t &estree.EsTree, identifier int) bool {
	parent := t.nodes[identifier].parent
	if un_is_type(t, parent, .for_of_statement) {
		return t.node(parent, .right) or { -1 } == identifier
	}
	if un_is_type(t, parent, .spread_element) {
		holder := t.nodes[parent].parent
		return holder >= 0
			&& t.typ(holder) in [.array_expression, .call_expression, .new_expression]
	}
	if !upsethas_is_method_of(t, identifier, 'forEach') {
		return false
	}
	callback := un_argument_at(t, t.nodes[parent].parent, 0)
	params := t.list(callback, .params) or { return false }
	return t.typ(callback) == .arrow_function_expression && params.len == 1
		&& t.typ(params[0]) != .rest_element
}

// upsethas_is_multiple_call ports isMultipleCall: a loop or a function between the call of `includes`
// and the block of the declaration.
fn upsethas_is_multiple_call(t &estree.EsTree, identifier int, declared int) bool {
	declaration := t.nodes[t.nodes[declared].parent].parent
	stop := t.nodes[declaration].parent
	mut node := t.nodes[t.nodes[t.nodes[identifier].parent].parent].parent
	for node >= 0 && node != stop {
		if t.typ(node) in [.for_of_statement, .for_statement, .for_in_statement, .while_statement,
			.do_while_statement, .function_declaration, .function_expression,
			.arrow_function_expression] {
			return true
		}
		node = t.nodes[node].parent
	}
	return false
}

// upsethas_set_annotation ports getSetTypeAnnotationText.
fn (c &Checker) upsethas_set_annotation(ctx &UnCtx, annotation int) ?string {
	t := ctx.t
	match t.typ(annotation) {
		.ts_array_type {
			element := t.node(annotation, .element_type)?
			return c.upsethas_annotation_text(ctx, annotation, element, 'Set<', '>')
		}
		.ts_type_operator {
			array := t.node(annotation, .type_annotation)?
			if (t.string_of(annotation, .operator) or { '' }) != 'readonly' || t.typ(array) != .ts_array_type {
				return none
			}
			return c.upsethas_annotation_text(ctx, annotation, t.node(array, .element_type)?, 'ReadonlySet<',
				'>')
		}
		.ts_type_reference {
			type_name := t.node(annotation, .type_name)?
			arguments := t.node(annotation, .type_arguments)?
			if t.typ(type_name) != .identifier || (t.list(arguments, .params) or { []int{} }).len != 1 {
				return none
			}
			set_name := match t.string_of(type_name, .name) or { '' } {
				'Array' { 'Set' }
				'ReadonlyArray' { 'ReadonlySet' }
				else { return none }
			}
			return c.upsethas_annotation_text(ctx, annotation, arguments, set_name, '')
		}
		else {
			return none
		}
	}
}

fn (c &Checker) upsethas_annotation_text(ctx &UnCtx, annotation int, preserved int, before string, after string) ?string {
	t := ctx.t
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, annotation), [
		unb_node_range(t, preserved),
	], false) {
		return none
	}
	return before + c.un_text(t, preserved) + after
}
