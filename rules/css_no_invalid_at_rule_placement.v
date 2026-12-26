module rules

import jsregexp

// Port of the `no-invalid-at-rule-placement` rule of @eslint/css 2.0.1.

const css_narp_messages = {
	'invalidCharsetPlacement':   '@charset must be placed at the very beginning of the stylesheet, before any rules, comments, or whitespace.'
	'invalidImportPlacement':    '@import must be placed before all other rules, except @charset and @layer statements.'
	'invalidNamespacePlacement': '@namespace must be placed before all other rules, except @charset and @import.'
}

fn (mut f CssFile) no_invalid_at_rule_placement() {
	mut seen_rule := false // one that is not a @charset, @import, @layer or @namespace
	mut seen_layer_block := false
	mut seen_layer := false
	mut seen_namespace := false
	for i, step in f.steps {
		node := step.node
		if step.leaves {
			continue
		}
		if node.kind == .rule {
			seen_rule = true
			continue
		}
		if node.kind != .atrule {
			continue
		}
		f.at(i, '01Atrule')
		match jsregexp.lower_case(node.name) {
			'charset' {
				place := f.locator.place(node.start)
				if place.line != 1 || place.column != 1 {
					f.report_node(node, Finding{ message_id: 'invalidCharsetPlacement' })
				}
			}
			'layer' {
				seen_layer = true
				if node.second != unsafe { nil } {
					seen_layer_block = true
				}
			}
			'namespace' {
				if seen_rule || seen_layer {
					f.report_node(node, Finding{ message_id: 'invalidNamespacePlacement' })
				}
				seen_namespace = true
			}
			'import' {
				if seen_rule || seen_namespace || seen_layer_block {
					f.report_node(node, Finding{ message_id: 'invalidImportPlacement' })
				}
			}
			else {
				seen_rule = true
			}
		}
	}
}
