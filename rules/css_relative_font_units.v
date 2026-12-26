module rules

import css { Node, Operand }
import jsregexp

// Port of the `relative-font-units` rule of @eslint/css 2.0.1.

const css_rfu_messages = {
	'allowedFontUnits': "Use only allowed relative units for 'font-size' - {{allowedFontUnits}}."
}

const css_rfu_keywords = ['xx-small', 'x-small', 'small', 'medium', 'large', 'x-large', 'xx-large',
	'xxx-large', 'math']

fn (mut f CssFile) relative_font_units() ! {
	allowed := css_list_option(f.options, 'allowUnits')
	for i, step in f.steps {
		node := step.node
		if step.leaves || node.kind != .declaration || !css_is(node.first, .value)
			|| node.first.children.len == 0 {
			continue
		}
		property := jsregexp.lower_case(node.name)
		mut size := node.first.children[0]
		if property == 'font' {
			if f.lexer.match_property('font', Operand{ node: node.first })!.error != .no_error {
				continue
			}
			mut found := false
			for child in node.first.children {
				if f.lexer.is_of_property(child, 'font-size') {
					size = child
					found = true
					break
				}
			}
			if !found {
				continue
			}
		} else if property != 'font-size' {
			continue
		}
		if css_rfu_disallowed(size, allowed) {
			f.at(i, '01Declaration')
			f.report_node(size, Finding{
				message_id: 'allowedFontUnits'
				data:       {
					'allowedFontUnits': allowed.join(', ')
				}
			})
		}
	}
}

fn css_rfu_disallowed(size &Node, allowed []string) bool {
	return match size.kind {
		.dimension { jsregexp.lower_case(size.extra) !in allowed }
		.identifier { jsregexp.lower_case(size.name) in css_rfu_keywords }
		.percentage { '%' !in allowed }
		else { false }
	}
}
