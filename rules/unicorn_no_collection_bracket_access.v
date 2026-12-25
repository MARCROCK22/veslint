module rules

import time

// Port of the `unicorn/no-collection-bracket-access` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const uncolba_messages = {
	'no-collection-bracket-access/read':              'Do not read from a `{{type}}` using bracket notation.'
	'no-collection-bracket-access/write':             'Do not write to a `{{type}}` using bracket notation.'
	'no-collection-bracket-access/delete':            'Do not delete from a `{{type}}` using bracket notation.'
	'no-collection-bracket-access/suggestion-set':    'Switch to `{{type}}#set()`.'
	'no-collection-bracket-access/suggestion-delete': 'Switch to `{{type}}#delete()`.'
}

// The properties of the prototypes of the collections and of Object.prototype in Node.js 24, for
// `Reflect.has(collection.prototype, value)`. A symbol is named by its description.
const uncolba_object_properties = ['constructor', '__defineGetter__', '__defineSetter__',
	'hasOwnProperty', '__lookupGetter__', '__lookupSetter__', 'isPrototypeOf', 'propertyIsEnumerable',
	'toString', 'valueOf', '__proto__', 'toLocaleString']

struct UncolbaCollection {
	name           string
	options        UnbTypeOptions
	properties     []string
	symbols        []string
	has_set_method bool
}

fn uncolba_collections() []UncolbaCollection {
	return [
		UncolbaCollection{
			name:           'Map'
			options:        unc_map_options()
			properties:     ['get', 'set', 'has', 'delete', 'clear', 'entries', 'forEach', 'keys',
				'size', 'values']
			symbols:        ['Symbol.toStringTag', 'Symbol.iterator']
			has_set_method: true
		},
		UncolbaCollection{
			name:           'WeakMap'
			options:        unc_weak_map_options()
			properties:     ['delete', 'get', 'set', 'has']
			symbols:        ['Symbol.toStringTag']
			has_set_method: true
		},
		UncolbaCollection{
			name:       'Set'
			options:    unc_set_options()
			properties: ['has', 'add', 'delete', 'clear', 'entries', 'forEach', 'size', 'values',
				'keys', 'union', 'intersection', 'difference', 'symmetricDifference', 'isSubsetOf',
				'isSupersetOf', 'isDisjointFrom']
			symbols:    ['Symbol.toStringTag', 'Symbol.iterator']
		},
		UncolbaCollection{
			name:       'WeakSet'
			options:    unc_weak_set_options()
			properties: ['delete', 'has', 'add']
			symbols:    ['Symbol.toStringTag']
		},
	]
}

fn (mut c Checker) lint_unicorn_no_collection_bracket_access(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	collections := uncolba_collections()
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .member_expression || !(t.flag(node, .computed) or { false }) {
			continue
		}
		stats.checked++
		object := t.node(node, .object) or { continue }
		property := t.node(node, .property) or { continue }
		mut found := -1
		for i, collection in collections {
			if c.unb_is_target(t, object, collection.options, mut ctx.types) {
				found = i
				break
			}
		}
		if found < 0 {
			continue
		}
		collection := collections[found]
		// Allow accessing a real member, including `Symbol` ones like `map[Symbol.iterator]`.
		values := c.uncolba_property_values(mut ctx, property)
		if values.skip || (values.known && values.values.all(uncolba_has(collection, it))) {
			continue
		}
		findings << c.uncolba_problem(ctx, node, object, property, collection)
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// uncolba_has is `Reflect.has(collection.prototype, value)` of a string or symbol.
fn uncolba_has(collection UncolbaCollection, value JsAny) bool {
	if value.kind == .symbol_ {
		return !value.registered && value.name in collection.symbols
	}
	if value.kind != .string_ {
		return false
	}
	name := stv_units_string(value.units)
	return name in collection.properties || name in uncolba_object_properties
}

// uncolba_is_well_known_symbol ports isWellKnownSymbolExpression.
fn (mut c Checker) uncolba_is_well_known_symbol(mut ctx UnCtx, from int) bool {
	t := ctx.t
	node := unb_unwrap_ts(t, c.un_const_initializer(ctx.root, t, from) or { from })
	if t.typ(node) != .member_expression {
		return false
	}
	object := t.node(node, .object) or { return false }
	return t.typ(object) == .identifier && (t.string_of(object, .name) or { '' }) == 'Symbol'
		&& c.un_is_global_identifier(ctx, object) && (!(t.flag(node, .computed) or { false })
		|| c.un_static_value_if_no_side_effects(mut ctx, t.node(node, .property) or { return false }) != none)
}

// UncolbaValues is what getStaticPropertyValues gives: `skip` is skipPropertyCheck, and `known` is
// false for undefined.
struct UncolbaValues {
	skip   bool
	known  bool
	values []JsAny
}

// uncolba_property_values ports getStaticPropertyValues.
fn (mut c Checker) uncolba_property_values(mut ctx UnCtx, from int) UncolbaValues {
	t := ctx.t
	node := unb_unwrap_ts(t, from)
	is_branch := t.typ(node) in [.conditional_expression, .logical_expression]
	if (is_branch || t.typ(node) == .sequence_expression) && unb_has_side_effect(t, node, true) {
		// The key depends on a mutable member, a getter or a side effect.
		return UncolbaValues{
			skip: true
		}
	}
	result := if is_branch {
		c.un_static_value_for_control_flow(mut ctx, node)
	} else {
		c.un_static_value_if_no_side_effects(mut ctx, node)
	}
	if value := result {
		return UncolbaValues{
			known:  true
			values: [value.value]
		}
	}
	if c.uncolba_is_well_known_symbol(mut ctx, node) {
		value := c.un_static_value(t, node)
		if value.found {
			return UncolbaValues{
				known:  true
				values: [value.value]
			}
		}
	}
	if !is_branch {
		return UncolbaValues{}
	}
	children := if t.typ(node) == .conditional_expression {
		[t.node(node, .consequent) or { -1 }, t.node(node, .alternate) or { -1 }]
	} else {
		[t.node(node, .left) or { -1 }, t.node(node, .right) or { -1 }]
	}
	mut values := []JsAny{}
	for child in children {
		if child < 0 {
			return UncolbaValues{}
		}
		of_child := c.uncolba_property_values(mut ctx, child)
		if !of_child.known {
			return UncolbaValues{}
		}
		values << of_child.values
	}
	return UncolbaValues{
		known:  true
		values: values
	}
}

// uncolba_problem ports getProblem.
fn (mut c Checker) uncolba_problem(ctx &UnCtx, node int, object int, property int, collection UncolbaCollection) Finding {
	t := ctx.t
	tokens := ctx.tokens
	data := {
		'type': collection.name
	}
	// An optional access (`map?.['foo']`) wraps the member in a `ChainExpression`.
	outer := if un_is_type(t, t.nodes[node].parent, .chain_expression) {
		t.nodes[node].parent
	} else {
		node
	}
	parent := t.nodes[outer].parent
	object_text := c.unb_member_object_text(t, tokens, object, parent)
	key := c.unb_call_argument_text(t, tokens, property)
	mut message_id := 'no-collection-bracket-access/read'
	mut suggestion := ''
	mut replacement := ''
	mut preserved := [object, property]
	if t.typ(parent) == .unary_expression && (t.string_of(parent, .operator) or { '' }) == 'delete'
		&& t.node(parent, .argument) or { -1 } == outer {
		message_id = 'no-collection-bracket-access/delete'
		suggestion = 'no-collection-bracket-access/suggestion-delete'
		replacement = '${object_text}.delete(${key})'
	} else if unb_is_left_hand_side(t, node) {
		message_id = 'no-collection-bracket-access/write'
		if collection.has_set_method && t.typ(parent) == .assignment_expression
			&& (t.string_of(parent, .operator) or { '' }) == '='
			&& t.node(parent, .left) or { -1 } == node {
			right := t.node(parent, .right) or { -1 }
			suggestion = 'no-collection-bracket-access/suggestion-set'
			replacement = '${object_text}.set(${key}, ${c.un_parenthesized_text(t, tokens, right)})'
			preserved << right
		}
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: message_id
		data:       data
	}
	// Only the simple, statement-level case, keeping the comments of the receiver, key and value.
	if suggestion == '' || (t.flag(node, .optional) or { false })
		|| t.typ(object) !in [.identifier, .this_expression, .member_expression]
		|| !un_is_type(t, t.nodes[parent].parent, .expression_statement)
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, parent), preserved.map(c.unb_parenthesized_range(t, tokens, it)), false) {
		return finding
	}
	prefix := if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[parent].start, false),
		replacement)
	{
		';'
	} else {
		''
	}
	return c.uncollections_suggest(finding, suggestion, data, [
		fix_replace_range(t.nodes[parent].start, t.nodes[parent].end, prefix + replacement),
	])
}
