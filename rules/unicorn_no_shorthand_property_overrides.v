module rules

import estree
import math
import time

// Port of the `unicorn/no-shorthand-property-overrides` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options) for the `style` objects of JSX and for CSS.

const unspo_messages = {
	'no-shorthand-property-overrides': 'The shorthand property `{{shorthand}}` overrides the previously declared `{{longhand}}` property.'
}

fn (mut c Checker) lint_unicorn_no_shorthand_property_overrides(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		element := unweb_jsx_name(t, t.node(t.nodes[node].parent, .name) or { continue })
		value := t.node(node, .value) or { continue }
		if unweb_jsx_attribute_name(t, node) != 'style' || element == ''
			|| element[0] < `a` || element[0] > `z`
			|| t.typ(value) != .jsx_expression_container {
			continue
		}
		object := un_unwrap_ts_expression(t, t.node(value, .expression) or { continue })
		if t.typ(object) != .object_expression {
			continue
		}
		findings << c.unspo_problems(t, t.list(object, .properties) or { continue })!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unspo_problems ports getJsxStyleProblems, from the properties of the object.
fn (mut c Checker) unspo_problems(t &estree.EsTree, properties []int) ![]Finding {
	// Updating an existing object key keeps its original insertion order.
	mut styles := map[string]int{}
	for property in properties {
		if t.typ(property) != .property || t.flag(property, .computed) or { false }
			|| t.flag(property, .method) or { false }
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return []
		}
		key := t.node(property, .key) or { return [] }
		if t.typ(key) == .identifier {
			styles[t.string_of(key, .name) or { return [] }] = property
		} else if un_is_string_literal(t, key) {
			styles[un_static_string_value(t, key) or { continue }] = property
		}
	}
	mut findings := []Finding{}
	mut declarations := map[string]string{}
	for name, node in styles {
		if !c.unspo_is_static_value(t, t.node(node, .value) or { continue })! {
			continue
		}
		property := unspo_css_property(name)
		prefix := unweb_vendor_prefix(property)
		declarations[property] = name
		for longhand in unweb_affected_properties(property[prefix.len..]) {
			original := declarations[prefix + longhand] or { continue }
			declarations.delete(prefix + longhand)
			if original == '' {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, t.node(node, .key) or { continue })
				message_id: 'no-shorthand-property-overrides'
				data:       {
					'shorthand': name
					'longhand':  original
				}
			}
		}
	}
	return findings
}

// unspo_css_property is the name in CSS of a property of a style object.
fn unspo_css_property(name string) string {
	property := unweb_hyphenated(name)
	return if property.starts_with('ms-') { '-' + property } else { property }
}

// unspo_is_static_value ports isStaticStyleValue.
fn (mut c Checker) unspo_is_static_value(t &estree.EsTree, from int) !bool {
	node := un_unwrap_ts_expression(t, from)
	numeric := if t.typ(node) == .unary_expression
		&& (t.string_of(node, .operator) or { '' }) in ['+', '-'] {
		un_unwrap_ts_expression(t, t.node(node, .argument) or { node })
	} else {
		node
	}
	if t.typ(numeric) == .literal {
		value := t.get(numeric, .value)
		if value is f64 {
			return !math.is_inf(value, 0)
		}
	}
	value := un_static_string_value(t, node) or { return false }
	mut important := c.unc_regexp('!\\s*important\\b', 'iu')!
	return js_trim(value) != '' && !unc_regexp_test(mut important, value)
}

// UncssDeclared is a property a block declares; without a name, one that a shorthand has reset.
struct UncssDeclared {
	name      string
	important bool
}

// uncss_no_shorthand_property_overrides is the rule on a .css file.
fn (mut f CssFile) uncss_no_shorthand_property_overrides() {
	for i, step in f.steps {
		if step.leaves || step.node.kind != .block || step.node.children.len < 2 {
			continue
		}
		f.at(i, '01Block')
		mut declared := map[string]UncssDeclared{}
		for declaration in step.node.children {
			if declaration.kind != .declaration {
				continue
			}
			property := unweb_js_lower(declaration.name)
			prefix := unweb_vendor_prefix(property)
			important := declaration.important || declaration.extra != '' // `!ie` too
			before := declared[property] or { UncssDeclared{} }
			if important || !before.important {
				declared[property] = UncssDeclared{declaration.name, important}
			}
			for longhand in unweb_affected_properties(property[prefix.len..]) {
				name := prefix + longhand
				previous := declared[name] or { UncssDeclared{} }
				// An `!important` declaration beats any normal one, whatever the source order is.
				if previous.important && !important {
					continue
				}
				// A later shorthand can override a new explicit longhand, but cannot reset this one a
				// second time.
				if important {
					declared[name] = UncssDeclared{'', true}
				} else {
					declared.delete(name)
				}
				if previous.name != '' {
					f.report_node(declaration, Finding{
						message_id: 'no-shorthand-property-overrides'
						data:       {
							'shorthand': declaration.name
							'longhand':  previous.name
						}
					})
				}
			}
		}
	}
}
