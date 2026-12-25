module rules

import estree
import time

// Port of the `unicorn/consistent-tuple-labels` rule of eslint-plugin-unicorn 81.0.2.

const uctl_messages = {
	'consistent-tuple-labels': 'This tuple element should have a label, just like the other elements.'
}

fn (mut c Checker) lint_unicorn_consistent_tuple_labels(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .ts_tuple_type {
			continue
		}
		stats.checked++
		elements := t.list(node, .element_types) or { continue }
		unlabeled := elements.filter(!uctl_is_labeled(t, it))
		if unlabeled.len == 0 || unlabeled.len == elements.len {
			continue
		}
		for element in unlabeled {
			findings << Finding{
				stmt:       c.es_tree_position(t, element)
				message_id: 'consistent-tuple-labels'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uctl_is_labeled ports isLabeledElement: a rest element has its label inside the TSRestType.
fn uctl_is_labeled(t &estree.EsTree, element int) bool {
	return t.typ(element) == .ts_named_tuple_member || (t.typ(element) == .ts_rest_type
		&& un_is_type(t, t.node(element, .type_annotation) or { -1 }, .ts_named_tuple_member))
}
