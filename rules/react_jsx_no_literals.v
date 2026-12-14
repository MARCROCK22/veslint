module rules

import estree
import json2
import time

// Port of the `react/jsx-no-literals` rule of eslint-plugin-react 7.37.5: no texts in JSX that are not
// in an expression, or none at all.

const rjli_messages = {
	'invalidPropValue':                   'Invalid prop value: "{{text}}"'
	'invalidPropValueInElement':          'Invalid prop value: "{{text}}" in {{element}}'
	'noStringsInAttributes':              'Strings not allowed in attributes: "{{text}}"'
	'noStringsInAttributesInElement':     'Strings not allowed in attributes: "{{text}}" in {{element}}'
	'noStringsInJSX':                     'Strings not allowed in JSX files: "{{text}}"'
	'noStringsInJSXInElement':            'Strings not allowed in JSX files: "{{text}}" in {{element}}'
	'literalNotInJSXExpression':          'Missing JSX expression container around literal string: "{{text}}"'
	'literalNotInJSXExpressionInElement': 'Missing JSX expression container around literal string: "{{text}}" in {{element}}'
}

// RjliConfig is the configuration of the rule, or that of an element (elementOverrides).
struct RjliConfig {
	element              string // of an override
	no_strings           bool
	allowed              map[string]bool
	ignore_props         bool
	no_attribute_strings bool
	allow_element        bool
	nested               bool // applyToNestedElements
}

fn rjli_config(given map[string]json2.Any, element string) RjliConfig {
	mut allowed := map[string]bool{}
	strings := given['allowedStrings'] or { json2.Any('') }
	if strings is []json2.Any {
		for item in strings {
			allowed[js_trim(rea_json_string(item))] = true
		}
	}
	return RjliConfig{
		element:              element
		no_strings:           rea_flag(given, 'noStrings', false)
		allowed:              allowed
		ignore_props:         rea_flag(given, 'ignoreProps', false)
		no_attribute_strings: rea_flag(given, 'noAttributeStrings', false)
		allow_element:        element != '' && pf_opt_truthy(given, 'allowElement')
		nested:               'applyToNestedElements' !in given
			|| pf_opt_truthy(given, 'applyToNestedElements')
	}
}

// rjli_overrides are the elementOverrides, those of a name a component has.
fn rjli_overrides(given map[string]json2.Any) map[string]RjliConfig {
	mut out := map[string]RjliConfig{}
	overrides := given['elementOverrides'] or { json2.Any('') }
	if overrides is map[string]json2.Any {
		for name, config in overrides {
			if name == '' || !name[0].is_capital()
				|| !name.bytes().all(it.is_alnum() || it in [`_`, `.`]) {
				continue
			}
			own := if config is map[string]json2.Any { config } else { map[string]json2.Any{} }
			out[name] = rjli_config(own, name)
		}
	}
	return out
}

struct RjliRule {
	t         &estree.EsTree
	config    RjliConfig
	overrides map[string]RjliConfig
mut:
	renamed map[string]string // local names, and the imported ones
}

// rjli_is_require is isRequireStatement.
fn rjli_is_require(t &estree.EsTree, from int) bool {
	mut node := from
	for rh_is(t, node, .member_expression) {
		node = rh_child(t, node, .object)
	}
	callee := rh_child(t, node, .callee)
	return rh_is(t, node, .call_expression) && rh_is(t, callee, .identifier)
		&& rh_name(t, callee) == 'require'
}

// rjli_rename reads the names of an import or of a declaration; an error is an exception of ESLint's,
// for a declaration without a value.
fn (mut r RjliRule) rjli_rename(node int) ! {
	t := r.t
	for specifier in t.list(node, .specifiers) or { []int{} } {
		if t.typ(specifier) == .import_specifier {
			r.renamed[rh_name(t, rh_child(t, specifier, .local))] = rh_name(t, rh_child(t,
				specifier, .imported))
		}
	}
	for declaration in t.list(node, .declarations) or { []int{} } {
		init := rh_child(t, declaration, .init)
		if init < 0 {
			return error("Cannot read properties of null (reading 'type')")
		}
		id := rh_child(t, declaration, .id)
		if !rh_is(t, id, .object_pattern) || !rjli_is_require(t, init) {
			continue
		}
		for property in t.list(id, .properties) or { []int{} } {
			key := rh_child(t, property, .key)
			value := rh_child(t, property, .value)
			if t.typ(property) == .property && rh_is(t, key, .identifier)
				&& rh_is(t, value, .identifier) {
				r.renamed[rh_name(t, value)] = rh_name(t, key)
			}
		}
	}
}

fn (r &RjliRule) rjli_imported(name string) string {
	known := r.renamed[name] or { '' }
	return if known == '' { name } else { known }
}

// rjli_name is getJSXElementName: the last name of an element, and all of it when it has a dot.
fn (r &RjliRule) rjli_name(element int) (string, string) {
	t := r.t
	mut name := rh_child(t, rh_child(t, element, .opening_element), .name)
	if rh_is(t, name, .jsx_identifier) {
		return r.rjli_imported(rh_name(t, name)), ''
	}
	mut parts := []string{}
	for rh_is(t, name, .jsx_member_expression) {
		parts.prepend(rh_name(t, rh_child(t, name, .property)))
		name = rh_child(t, name, .object)
	}
	if parts.len == 0 || !rh_is(t, name, .jsx_identifier) {
		return '', ''
	}
	parts.prepend(r.rjli_imported(rh_name(t, name)))
	return parts.last(), parts.join('.')
}

// rjli_resolve is getOverrideConfig, or the configuration of the rule.
fn (r &RjliRule) rjli_resolve(node int) RjliConfig {
	if r.overrides.len == 0 {
		return r.config
	}
	mut closest := true
	for at := node; at >= 0; at = r.t.nodes[at].parent {
		if r.t.typ(at) != .jsx_element {
			continue
		}
		name, compound := r.rjli_name(at)
		key := if compound in r.overrides { compound } else { name }
		if config := r.overrides[key] {
			if closest || config.nested {
				return config
			}
		}
		closest = false
	}
	return r.config
}

// rjli_parent is getParentIgnoringBinaryExpressions.
fn (r &RjliRule) rjli_parent(node int) int {
	mut parent := r.t.nodes[node].parent
	for rh_is(r.t, parent, .binary_expression) {
		parent = r.t.nodes[parent].parent
	}
	return parent
}

// rjli_is_in_jsx is hasJSXElementParentOrGrandParent.
fn (r &RjliRule) rjli_is_in_jsx(node int) bool {
	parent := r.rjli_parent(node)
	return rea_is_jsx(r.t, parent)
		|| (parent >= 0 && rea_is_jsx(r.t, r.t.nodes[parent].parent))
}

// rjli_is_viable is isViableTextNode.
fn (r &RjliRule) rjli_is_viable(node int, config RjliConfig) bool {
	t := r.t
	value := rea_string_value(t, node) or { t.string_of(node, .value) or { return false } }
	if js_trim(rh_text(t, node)) in config.allowed || js_trim(value) in config.allowed
		|| (value != '' && rea_is_blank(value)) {
		return false
	}
	parent := rea_typ(t, r.rjli_parent(node))
	if parent !in [.jsx_attribute, .jsx_element, .jsx_expression_container, .jsx_fragment] {
		return false
	}
	is_standard := if config.no_attribute_strings {
		parent in [.jsx_attribute, .jsx_element]
	} else {
		parent != .jsx_attribute
	}
	return is_standard && (config.no_strings || parent != .jsx_expression_container)
}

// rjli_message is defaultMessageId.
fn rjli_message(in_jsx bool, config RjliConfig) string {
	return if config.no_attribute_strings && !in_jsx {
		'noStringsInAttributes'
	} else if config.no_strings {
		'noStringsInJSX'
	} else {
		'literalNotInJSXExpression'
	}
}

fn (mut c Checker) lint_react_jsx_no_literals(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	given := rea_options(c.rule_options(react_jsx_no_literals))
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut r := RjliRule{
		t:         t
		config:    rjli_config(given, '')
		overrides: rjli_overrides(given)
	}
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut message_id := ''
		mut config := r.config
		match t.typ(node) {
			.import_declaration, .variable_declaration {
				if r.overrides.len > 0 {
					r.rjli_rename(node) or { return [] }
				}
				continue
			}
			.literal {
				config = r.rjli_resolve(node)
				in_jsx := r.rjli_is_in_jsx(node)
				if !(in_jsx && config.allow_element) && (in_jsx || !r.config.ignore_props)
					&& r.rjli_is_viable(node, config) {
					message_id = rjli_message(in_jsx, config)
				}
			}
			.jsx_text {
				config = r.rjli_resolve(node)
				if !config.allow_element && r.rjli_is_viable(node, config) {
					message_id = rjli_message(r.rjli_is_in_jsx(node), config)
				}
			}
			.jsx_attribute {
				value := rea_string_value(t, rh_child(t, node, .value)) or { continue }
				config = r.rjli_resolve(node)
				if config.no_strings && !config.ignore_props && value !in config.allowed {
					message_id = 'invalidPropValue'
				}
			}
			.template_literal {
				parent := r.rjli_parent(node)
				if !rh_is(t, parent, .jsx_expression_container) {
					continue
				}
				in_element := rh_is(t, t.nodes[parent].parent, .jsx_element)
				config = r.rjli_resolve(node)
				if config.no_strings && (in_element || !config.ignore_props) {
					message_id = rjli_message(in_element, config)
				}
			}
			else {
				continue
			}
		}

		stats.checked++
		if message_id != '' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: if config.element != '' { '${message_id}InElement' } else { message_id }
				data:       {
					'text':    js_trim(rh_text(t, node))
					'element': config.element
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
