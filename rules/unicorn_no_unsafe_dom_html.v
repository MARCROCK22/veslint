module rules

import estree
import time

// Port of the `unicorn/no-unsafe-dom-html` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const uduh_messages = {
	'no-unsafe-dom-html': 'Do not use unsafe DOM HTML APIs.'
}

fn (mut c Checker) lint_unicorn_no_unsafe_dom_html(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		mut member := node
		if t.typ(node) == .member_expression {
			stats.checked++
			if c.undom_static_property_name(t, node) or { '' } !in ['innerHTML', 'outerHTML', 'srcdoc']
				|| !uduh_is_setter(t, node) {
				continue
			}
		} else if t.typ(node) == .call_expression {
			stats.checked++
			member = t.node(node, .callee) or { continue }
			if t.typ(member) == .chain_expression {
				member = t.node(member, .expression) or { continue }
			}
			method := c.undom_static_property_name(t, member) or { continue }
			if method !in ['createContextualFragment', 'insertAdjacentHTML', 'setHTMLUnsafe']
				&& !(method == 'setAttribute' && uduh_is_srcdoc(t, node)) {
				continue
			}
		} else {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, t.node(member, .property) or { continue })
			message_id: 'no-unsafe-dom-html'
		}
	}
	for traced in c.es_global_references(root, un_trace_map(['Document.parseHTMLUnsafe',
		'document.write', 'document.writeln'], 'call')) {
		stats.checked++
		node := c.es_index_of(t, traced.node) or { continue }
		findings << Finding{
			stmt:       c.es_tree_position(t, t.node(node, .callee) or { continue })
			message_id: 'no-unsafe-dom-html'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uduh_is_srcdoc: the arguments of setAttribute() set `srcdoc`.
fn uduh_is_srcdoc(t &estree.EsTree, call int) bool {
	arguments := t.list(call, .arguments) or { return false }
	return arguments.len >= 2
		&& uisf_js_lower(un_static_string_value(t, arguments[0]) or { return false }) == 'srcdoc'
}

// uduh_is_setter ports isHtmlSetter.
fn uduh_is_setter(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.assignment_expression, .assignment_pattern, .for_in_statement, .for_of_statement {
			t.node(parent, .left) or { -1 } == node
		}
		.array_pattern {
			node in t.list(parent, .elements) or { []int{} }
		}
		.rest_element {
			t.node(parent, .argument) or { -1 } == node
		}
		.property {
			t.node(parent, .value) or { -1 } == node
				&& un_is_type(t, t.nodes[parent].parent, .object_pattern)
		}
		else {
			false
		}
	}
}
