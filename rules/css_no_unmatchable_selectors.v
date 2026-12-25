module rules

// Port of the `no-unmatchable-selectors` rule of @eslint/css 2.0.1.

const css_nus_messages = {
	'unmatchableSelector': "Unexpected unmatchable selector '{{selector}}'."
}

fn (mut f CssFile) no_unmatchable_selectors() {
	for i, step in f.steps {
		node := step.node
		if step.leaves || node.kind != .an_plus_b || css_nus_positive(node.name)
			|| css_nus_positive(node.value) {
			continue
		}
		f.at(i, '01AnPlusB')
		pseudo := node.parent.parent
		f.report_node(pseudo, Finding{
			message_id: 'unmatchableSelector'
			data:       {
				'selector': f.text(pseudo)
			}
		})
	}
}

// css_nus_positive: the coefficient of an An+B is more than 0 (one that is not written is 0).
fn css_nus_positive(coefficient string) bool {
	return !coefficient.starts_with('-') && coefficient.trim('+0') != ''
}
