module rules

import json2
import time

// Port of the `vue/no-deprecated-html-elements` rule of eslint-plugin-vue 10.14.0 (option
// `ignores`: names or regular expressions as strings): an element of the template with the name of
// a deprecated HTML element (`<font>`, `<center>`…) that no `is`, `:is` or `v-is` makes a component.

const vndhe_messages = {
	'unexpected': 'The `<{{name}}>` element is deprecated.'
}

fn vndhe_options(options []json2.Any) !VueRegexpGroup {
	o := option_object(vue_no_deprecated_html_elements, options, ['ignores'])!
	return vue_regexp_group(o.string_list('ignores')!)!
}

fn (mut c Checker) lint_vue_no_deprecated_html_elements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	if !c.vue_has_template() {
		return []
	}
	sw := time.new_stopwatch()
	ignores := vndhe_options(c.rule_options(vue_no_deprecated_html_elements))!
	mut findings := []Finding{}
	for i in c.vue_template_vnodes() {
		node := &c.vue.doc.nodes[i]
		if node.typ != .v_element || !c.vue_is_html_element_node(i) {
			continue
		}
		stats.checked++
		if node.raw_name !in vue_deprecated_html_element_names || ignores.matches(node.raw_name)
			|| c.vue_has_attribute(i, 'is', none) || c.vue_has_directive(i, 'bind', 'is')
			|| c.vue_has_directive(i, 'is', none) {
			continue
		}
		findings << c.vue_report_vnode(node.start_tag, 'unexpected', {
			'name': node.raw_name
		})
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
