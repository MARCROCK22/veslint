module rules

import estree
import json2
import time

// Port of the `jsx-a11y/alt-text` rule of eslint-plugin-jsx-a11y 6.10.2: an img, an object, an
// area and an input of type image, or the components the options say are one, have a text for who
// does not see them.

const jalt_messages = map[string]string{}

const jalt_input = 'input[type="image"]'
const jalt_area_message = 'Each area of an image map must have a text alternative through the `alt`, `aria-label`, or `aria-labelledby` prop.'
const jalt_input_message = '<input> elements with type="image" must have a text alternative through the `alt`, `aria-label`, or `aria-labelledby` prop.'
const jalt_object_message = 'Embedded <object> elements must have alternative text by providing inner text, aria-label or aria-labelledby props.'

struct JaltOptions {
	elements []string
	// components are the components of each element.
	components map[string][]string
}

// jalt_options reads the options; the schema of the rule takes properties it does not know.
fn jalt_options(options []json2.Any) !JaltOptions {
	mut elements := ['img', 'object', 'area', jalt_input]
	mut components := map[string][]string{}
	if options.len > 0 {
		values := options[0]
		if values !is map[string]json2.Any {
			return error('the options of `${jsx_a11y_alt_text}` must be an object')
		}
		for key, value in values.as_map() {
			if key == 'elements' {
				elements = jau_json_strings(value)
			} else {
				components[key] = jau_json_strings(value)
			}
		}
	}
	return JaltOptions{
		elements:   elements
		components: components
	}
}

fn jalt_check_options(options []json2.Any) ! {
	jalt_options(options)!
}

// jalt_has_value is ariaLabelHasValue.
fn (mut c Checker) jalt_has_value(t &estree.EsTree, attribute JauAttribute) !bool {
	value := c.jau_prop_value(t, attribute)!
	return value.kind != .undefined_ && !(value.kind == .string_ && js_string_length(value) == 0)
}

// jalt_has_label: `aria-label` or `aria-labelledby` has a value.
fn (mut c Checker) jalt_has_label(t &estree.EsTree, attributes []int) !bool {
	return c.jalt_has_value(t, jau_get_prop(t, attributes, 'aria-label'))!
		|| c.jalt_has_value(t, jau_get_prop(t, attributes, 'aria-labelledby'))!
}

// jalt_alt_is_valid: the `alt` there is has a value, or is the empty string.
fn (mut c Checker) jalt_alt_is_valid(t &estree.EsTree, alt JauAttribute) !bool {
	value := c.jau_prop_value(t, alt)!
	return (stv_to_boolean(value) && alt.value >= 0)
		|| (value.kind == .string_ && js_string_length(value) == 0)
}

// jalt_img is the message for an img, '' for none.
fn (mut c Checker) jalt_img(t &estree.EsTree, attributes []int, node_type string) !string {
	alt := jau_get_prop(t, attributes, 'alt')
	if alt.found {
		return if c.jalt_alt_is_valid(t, alt)! {
			''
		} else {
			'Invalid alt value for ${node_type}. Use alt="" for presentational images.'
		}
	}
	if c.jxa_is_presentation_role(t, attributes)! {
		return 'Prefer alt="" over a presentational role. First rule of aria is to not use aria if it can be achieved via native HTML.'
	}
	for name in ['aria-label', 'aria-labelledby'] {
		label := jau_get_prop(t, attributes, name)
		if label.found {
			return if c.jalt_has_value(t, label)! {
				''
			} else {
				'The ${name} attribute must have a value. The alt attribute is preferred over ${name} for images.'
			}
		}
	}
	return '${node_type} elements must have an alt prop, either with meaningful text, or an empty string for decorative images.'
}

// jalt_message is the message for an element, '' for none; an error stops ESLint.
fn (mut c Checker) jalt_message(t &estree.EsTree, node int, o &JaltOptions, settings &JxaSettings) !string {
	node_type := jau_string(c.jxa_element_type(t, node, settings)!) or { return '' }
	// The elements and their components, with `input` for input[type="image"].
	mut element := if node_type == 'input' { jalt_input } else { node_type }
	mut component_of := ''
	for name in o.elements {
		if node_type in o.components[name] {
			component_of = name
			break
		}
	}
	if node_type == jalt_input {
		return ''
	}
	if element !in o.elements {
		if component_of == '' {
			// The rule takes an input[type="image"] in another place for `input`, and finds no
			// element for it.
			if node_type == 'input' && ('input' in o.elements
				|| o.elements.any(jalt_input in o.components[it])) {
				return jau_throws()
			}
			return ''
		}
		element = component_of
	}
	attributes := jau_attributes(t, node)
	match element {
		'img' {
			return c.jalt_img(t, attributes, node_type)
		}
		'object' {
			has_label := c.jalt_has_label(t, attributes)!
			title := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'title'))!
			if has_label || stv_to_boolean(title)
				|| c.jxa_has_accessible_child(t, t.nodes[node].parent, settings)! {
				return ''
			}
			return jalt_object_message
		}
		'area', jalt_input {
			if element == jalt_input && node_type == 'input' {
				typ := c.jau_prop_value(t, jau_get_prop(t, attributes, 'type'))!
				if !jau_is_string(typ, 'image') {
					return ''
				}
			}
			if c.jalt_has_label(t, attributes)! {
				return ''
			}
			alt := jau_get_prop(t, attributes, 'alt')
			if alt.found && c.jalt_alt_is_valid(t, alt)! {
				return ''
			}
			return if element == 'area' { jalt_area_message } else { jalt_input_message }
		}
		else {
			// An element the rule does not have: undefined is not a function.
			return jau_throws()
		}
	}
}

fn (mut c Checker) lint_jsx_a11y_alt_text(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := jalt_options(c.rule_options(jsx_a11y_alt_text))!
	settings := c.jxa_settings()
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return [] }
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || t.typ(step.node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		message := c.jalt_message(t, step.node, options, settings) or { return [] }
		if message != '' {
			findings << Finding{
				stmt: c.es_tree_position(t, step.node)
				text: message
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
