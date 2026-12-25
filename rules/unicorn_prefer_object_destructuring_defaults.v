module rules

import estree
import time

// Port of the `unicorn/prefer-object-destructuring-defaults` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options), with its suggestion.

const upodd_messages = {
	'prefer-object-destructuring-defaults':            'Prefer object destructuring defaults over default object literals with spread.'
	'prefer-object-destructuring-defaults/suggestion': 'Use object destructuring defaults.'
}

// Object.getOwnPropertyNames(Object.prototype)
const upodd_object_prototype_names = ['constructor', '__defineGetter__', '__defineSetter__',
	'hasOwnProperty', '__lookupGetter__', '__lookupSetter__', 'isPrototypeOf', 'propertyIsEnumerable',
	'toString', 'valueOf', '__proto__', 'toLocaleString']

const upodd_side_effect = UnSideEffect{
	consider_getters:                  true
	consider_implicit_type_conversion: true
}

// UpoddProperty is a property and its name.
struct UpoddProperty {
	node int
	name string
}

fn upodd_is_simple_property(t &estree.EsTree, property int) bool {
	return t.typ(property) == .property && (t.string_of(property, .kind) or { '' }) == 'init'
		&& !(t.flag(property, .computed) or { false }) && !(t.flag(property, .method) or { false })
}

// upodd_pattern_properties ports getSimplePatternProperties.
fn (mut c Checker) upodd_pattern_properties(t &estree.EsTree, pattern int) ?[]UpoddProperty {
	if t.node(pattern, .type_annotation) != none {
		return none
	}
	mut out := []UpoddProperty{}
	for property in t.list(pattern, .properties)? {
		if !upodd_is_simple_property(t, property)
			|| !un_is_type(t, t.node(property, .value) or { -1 }, .identifier) {
			return none
		}
		name := c.un_property_name_in(t, property)?
		// Every object has these: the default would never be used.
		if name in upodd_object_prototype_names {
			return none
		}
		out << UpoddProperty{property, name}
	}
	return out
}

// upodd_default_properties ports getDefaultProperties: the properties before the spread that ends the
// object, and the spread.
fn (mut c Checker) upodd_default_properties(t &estree.EsTree, object int) ?([]UpoddProperty, int) {
	properties := t.list(object, .properties)?
	if properties.len == 0 {
		return none
	}
	spread := properties.last()
	if t.typ(spread) != .spread_element
		|| un_has_side_effect(t, t.node(spread, .argument)?, upodd_side_effect) {
		return none
	}
	mut out := []UpoddProperty{}
	for property in properties[..properties.len - 1] {
		if !upodd_is_simple_property(t, property)
			|| un_has_side_effect(t, t.node(property, .value)?, upodd_side_effect) {
			return none
		}
		name := c.un_property_name_in(t, property)?
		if out.any(it.name == name) {
			return none
		}
		out << UpoddProperty{property, name}
	}
	return out, spread
}

fn (mut c Checker) upodd_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	id := t.node(node, .id)?
	init := t.node(node, .init)?
	if t.typ(id) != .object_pattern || t.typ(init) != .object_expression {
		return none
	}
	pattern_properties := c.upodd_pattern_properties(t, id)?
	if pattern_properties.len == 0 {
		return none
	}
	defaults, spread := c.upodd_default_properties(t, init)?
	if pattern_properties.len != defaults.len {
		return none
	}
	bindings := pattern_properties.map(t.string_of(t.node(it.node, .value) or { -1 }, .name) or { '' })
	mut replacements := []string{}
	for i, property in pattern_properties {
		found := defaults.filter(it.name == property.name)
		if found.len == 0 {
			return none
		}
		value := t.node(found[0].node, .value)?
		// The default would read the name of the pattern, not the one outside.
		for reference in c.unc_references_inside(root, t, value) {
			if c.scope_tree(root).references[reference].name in bindings {
				return none
			}
		}
		default_text := c.un_parenthesized_text(t, tokens, value)
		value_text := c.un_text(t, t.node(property.node, .value)?)
		replacements << if t.flag(property.node, .shorthand) or { false } {
			'${value_text} = ${default_text}'
		} else {
			'${c.un_text(t, t.node(property.node, .key)?)}: ${bindings[i]} = ${default_text}'
		}
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-object-destructuring-defaults'
	}
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [], false) {
		return finding
	}
	return c.unarrays2_with_suggestion(finding, 'prefer-object-destructuring-defaults/suggestion', map[string]string{}, [
		unarrays2_replace(t, node, '{${replacements.join(', ')}} = {${c.un_text(t, spread)}}'),
	])
}

fn (mut c Checker) lint_unicorn_prefer_object_destructuring_defaults(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declarator {
			continue
		}
		stats.checked++
		if finding := c.upodd_problem(root, t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
