module rules

import jsregexp

// Port of the `prefer-logical-properties` rule of @eslint/css 2.0.1.

const css_plp_messages = {
	'notLogicalProperty':         "Expected logical property '{{replacement}}' instead of '{{property}}'."
	'notLogicalValue':            "Expected logical value '{{replacement}}' instead of '{{value}}'."
	'notLogicalUnit':             "Expected logical unit '{{replacement}}' instead of '{{unit}}'."
	'replaceWithLogicalProperty': "Replace '{{property}}' with logical property '{{replacement}}'."
	'replaceWithLogicalValue':    "Replace '{{value}}' with logical value '{{replacement}}'."
	'replaceWithLogicalUnit':     "Replace '{{unit}}' with logical unit '{{replacement}}'."
}

const css_plp_properties = {
	'bottom':                     'inset-block-end'
	'border-bottom':              'border-block-end'
	'border-bottom-color':        'border-block-end-color'
	'border-bottom-left-radius':  'border-end-start-radius'
	'border-bottom-right-radius': 'border-end-end-radius'
	'border-bottom-style':        'border-block-end-style'
	'border-bottom-width':        'border-block-end-width'
	'border-left':                'border-inline-start'
	'border-left-color':          'border-inline-start-color'
	'border-left-style':          'border-inline-start-style'
	'border-left-width':          'border-inline-start-width'
	'border-right':               'border-inline-end'
	'border-right-color':         'border-inline-end-color'
	'border-right-style':         'border-inline-end-style'
	'border-right-width':         'border-inline-end-width'
	'border-top':                 'border-block-start'
	'border-top-color':           'border-block-start-color'
	'border-top-left-radius':     'border-start-start-radius'
	'border-top-right-radius':    'border-start-end-radius'
	'border-top-style':           'border-block-start-style'
	'border-top-width':           'border-block-start-width'
	'contain-intrinsic-height':   'contain-intrinsic-block-size'
	'contain-intrinsic-width':    'contain-intrinsic-inline-size'
	'height':                     'block-size'
	'left':                       'inset-inline-start'
	'margin-bottom':              'margin-block-end'
	'margin-left':                'margin-inline-start'
	'margin-right':               'margin-inline-end'
	'margin-top':                 'margin-block-start'
	'max-height':                 'max-block-size'
	'max-width':                  'max-inline-size'
	'min-height':                 'min-block-size'
	'min-width':                  'min-inline-size'
	'overflow-x':                 'overflow-inline'
	'overflow-y':                 'overflow-block'
	'overscroll-behavior-x':      'overscroll-behavior-inline'
	'overscroll-behavior-y':      'overscroll-behavior-block'
	'padding-bottom':             'padding-block-end'
	'padding-left':               'padding-inline-start'
	'padding-right':              'padding-inline-end'
	'padding-top':                'padding-block-start'
	'right':                      'inset-inline-end'
	'scroll-margin-bottom':       'scroll-margin-block-end'
	'scroll-margin-left':         'scroll-margin-inline-start'
	'scroll-margin-right':        'scroll-margin-inline-end'
	'scroll-margin-top':          'scroll-margin-block-start'
	'scroll-padding-bottom':      'scroll-padding-block-end'
	'scroll-padding-left':        'scroll-padding-inline-start'
	'scroll-padding-right':       'scroll-padding-inline-end'
	'scroll-padding-top':         'scroll-padding-block-start'
	'top':                        'inset-block-start'
	'width':                      'inline-size'
}

// css_plp_values are the values that change, by `<property> <value>`.
const css_plp_values = {
	'text-align left':       'start'
	'text-align right':      'end'
	'resize horizontal':     'inline'
	'resize vertical':       'block'
	'caption-side left':     'inline-start'
	'caption-side right':    'inline-end'
	'box-orient horizontal': 'inline-axis'
	'box-orient vertical':   'block-axis'
	'float left':            'inline-start'
	'float right':           'inline-end'
	'clear left':            'inline-start'
	'clear right':           'inline-end'
}

const css_plp_units = {
	'cqh': 'cqb'
	'cqw': 'cqi'
	'dvh': 'dvb'
	'dvw': 'dvi'
	'lvh': 'lvb'
	'lvw': 'lvi'
	'svh': 'svb'
	'svw': 'svi'
	'vh':  'vb'
	'vw':  'vi'
}

fn (mut f CssFile) prefer_logical_properties() {
	allowed_properties := css_list_option(f.options, 'allowProperties')
	allowed_units := css_list_option(f.options, 'allowUnits')
	for i, step in f.steps {
		node := step.node
		if step.leaves {
			continue
		}
		if node.kind == .dimension {
			unit := jsregexp.lower_case(node.extra)
			replacement := css_plp_units[unit] or { continue }
			if unit !in allowed_units {
				f.at(i, '01Dimension')
				f.report_node(node, css_plp_problem('Unit', 'unit', node.extra, replacement, Fix{
					start: node.start
					end:   node.end
					text:  node.value + replacement
				}))
			}
			continue
		}
		if node.kind != .declaration || css_is(node.parent, .supports_declaration) {
			continue
		}
		f.at(i, '01Declaration')
		property := jsregexp.lower_case(node.name)
		if replacement := css_plp_properties[property] {
			if property !in allowed_properties {
				f.report_node(node, css_plp_problem('Property', 'property', node.name, replacement, Fix{
					start: node.start
					end:   node.start + node.name.len
					text:  replacement
				}))
			}
		}
		if !css_is(node.first, .value) || node.first.children.len == 0 {
			continue
		}
		value := node.first.children[0]
		if value.kind != .identifier {
			continue
		}
		if replacement := css_plp_values['${property} ${jsregexp.lower_case(value.name)}'] {
			f.report_node(value, css_plp_problem('Value', 'value', value.name, replacement, Fix{
				start: value.start
				end:   value.end
				text:  replacement
			}))
		}
	}
}

// css_plp_problem is the report of what is not logical, with the suggestion that replaces it.
fn css_plp_problem(what string, key string, written string, replacement string, fix Fix) Finding {
	data := {
		key:           written
		'replacement': replacement
	}
	return Finding{
		message_id:  'notLogical${what}'
		data:        data
		suggestions: [
			Suggestion{
				message_id: 'replaceWithLogical${what}'
				data:       data
				fix:        fix
			},
		]
	}
}
