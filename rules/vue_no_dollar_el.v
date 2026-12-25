module rules

import estree
import time

// Port of the `vue/no-dollar-el` rule of eslint-plugin-vue 10.14.0 (no options): in a .vue file, a
// reference of the template to `$el` that no element defines, and a member access or, in the
// script, a destructured property named `$el`: in the template, in a Vue object, or in
// `<script setup>` (both listeners report a node inside a Vue object of `<script setup>`).

const vnde_messages = {
	'unexpected': 'Unexpected use of `\$el`. Use a template ref instead.'
}

// vnde_reported is the node the rule reports for a MemberExpression or, with `patterns`, a Property
// of an ObjectPattern: its property or its key, when the static name is `$el`; -1 for none.
fn vnde_reported(t &estree.EsTree, node int, patterns bool) int {
	member := t.typ(node) == .member_expression
	if !member {
		parent := t.nodes[node].parent
		if !patterns || t.typ(node) != .property || parent < 0 || t.typ(parent) != .object_pattern {
			return -1
		}
	}
	if (vue_static_property_name(t, node) or { '' }) != r'$el' {
		return -1
	}
	return t.node(node, if member { estree.Key.property } else { .key }) or { -1 }
}

fn (mut c Checker) lint_vue_no_dollar_el(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	// defineTemplateBodyVisitor gives no listener, not even the script's, outside a .vue file.
	if !c.is_vue() {
		return []
	}
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for id in c.vue_unresolved_template_refs(r'$el') {
		stats.checked++
		start, end := c.vue_expr_range(id)
		findings << c.vue_report(start, end, 'unexpected', {})
	}
	for step in c.vue_template_steps() {
		n := step.node
		if step.leave || n.kind != .estree {
			continue
		}
		es := &c.vue.doc.snippets[n.snippet].es
		reported := vnde_reported(es, n.es, false)
		if reported >= 0 {
			stats.checked++
			findings << c.vue_report(es.nodes[reported].start, es.nodes[reported].end, 'unexpected', {})
		}
	}
	if s := c.vue_script(root, abs_path) {
		t := c.es_tree(root, abs_path) or { return findings }
		for step in t.steps() {
			node := step.node
			if step.leave {
				continue
			}
			reported := vnde_reported(t, node, true)
			if reported < 0 {
				continue
			}
			stats.checked++
			finding := Finding{
				stmt:       c.es_tree_position(t, reported)
				message_id: 'unexpected'
			}
			if s.owner_of(node) >= 0 {
				findings << finding
			}
			if s.in_script_setup(t, node) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
