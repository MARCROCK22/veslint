module rules

import estree
import time

// Port of the `unicorn/no-selector-as-dom-name` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const udsn_messages = {
	'no-selector-as-dom-name': 'Do not use selector syntax in DOM names.'
}

fn (mut c Checker) lint_unicorn_no_selector_as_dom_name(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		arguments, prefix := udsn_dom_names(t, node) or { continue }
		for argument in arguments {
			if t.typ(argument) == .spread_element {
				continue
			}
			name := unb_unwrap_ts(t, argument)
			value := un_static_string_value(t, name) or {
				if t.typ(name) != .template_literal {
					continue
				}
				quasis := t.list(name, .quasis) or { continue }
				undom_cooked(t, quasis[0])
			}
			if !value.starts_with('.') && !value.starts_with('#') {
				continue
			}
			start := t.nodes[name].start + 1
			findings << Finding{
				stmt:       c.es_tree_position(t, name)
				message_id: 'no-selector-as-dom-name'
				has_fix:    value.starts_with(prefix) && c.src[start..].starts_with(prefix)
					&& udsn_is_only_a_prefix(t, name, value, prefix)
				fix:        fix_remove_range(start, start + 1)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// udsn_is_only_a_prefix is the rest of getFix: without its first character it is a plain name.
fn udsn_is_only_a_prefix(t &estree.EsTree, node int, value string, prefix string) bool {
	if t.typ(node) == .template_literal {
		expressions := t.list(node, .expressions) or { return false }
		if expressions.len > 0 {
			quasis := t.list(node, .quasis) or { return false }
			return expressions.len == 1 && undom_cooked(t, quasis[0]) == prefix
				&& undom_cooked(t, quasis[1]) == ''
		}
	}
	return undom_is_simple_identifier(value[1..])
}

fn udsn_is_not_dom_node(t &estree.EsTree, node int) bool {
	return unc_is_node_value_not_dom_node(t, unb_unwrap_ts(t, node))
}

// udsn_dom_names ports getDomNameArguments: the arguments that are names of the DOM, and the prefix
// their selectors have.
fn udsn_dom_names(t &estree.EsTree, node int) ?([]int, string) {
	callee := t.node(node, .callee)?
	arguments := t.list(node, .arguments)?
	if un_is_method_call(t, node, methods: ['add', 'remove', 'contains', 'toggle', 'replace']) {
		class_list := t.node(callee, .object)?
		if un_is_member(t, class_list, properties: ['classList'], computed: false)
			&& !udsn_is_not_dom_node(t, t.node(class_list, .object)?) {
			method := t.string_of(t.node(callee, .property)?, .name)?
			if method in ['add', 'remove'] {
				return arguments, '.'
			}
			if arguments.len == 0
				|| (method == 'replace' && t.typ(arguments[0]) == .spread_element) {
				return none
			}
			count := if method == 'replace' && arguments.len > 1 { 2 } else { 1 }
			return arguments[..count], '.'
		}
	}
	if un_is_method_call(t, node,
		methods:          ['getElementById', 'getElementsByClassName']
		arguments_length: 1
	) && !udsn_is_not_dom_node(t, t.node(callee, .object)?) {
		method := t.string_of(t.node(callee, .property)?, .name)?
		return arguments, if method == 'getElementById' { '#' } else { '.' }
	}
	return none
}
