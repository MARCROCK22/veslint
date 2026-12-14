module rules

import estree
import json2
import time

// Port of the `react/jsx-no-bind` rule of eslint-plugin-react 7.37.5: a prop is not a function made
// in each render.

const rjnb_messages = {
	'bindCall':  'JSX props should not use .bind()'
	'arrowFunc': 'JSX props should not use arrow functions'
	'func':      'JSX props should not use functions'
}

struct RjnbOptions {
	allow_arrows    bool
	allow_bind      bool
	allow_functions bool
	ignore_refs     bool
	ignore_dom      bool
}

fn rjnb_check_options(options []json2.Any) ! {
	rjnb_options(options)!
}

fn rjnb_options(options []json2.Any) !RjnbOptions {
	o := option_object(react_jsx_no_bind, options, ['allowArrowFunctions', 'allowBind', 'allowFunctions',
		'ignoreRefs', 'ignoreDOMComponents'])!
	return RjnbOptions{
		allow_arrows:    o.bool_value('allowArrowFunctions')!
		allow_bind:      o.bool_value('allowBind')!
		allow_functions: o.bool_value('allowFunctions')!
		ignore_refs:     o.bool_value('ignoreRefs')!
		ignore_dom:      o.bool_value('ignoreDOMComponents')!
	}
}

// rjnb_violation is getNodeViolationType, '' for none.
fn (o RjnbOptions) rjnb_violation(t &estree.EsTree, node int) string {
	match rea_typ(t, node) {
		.call_expression {
			callee := rh_child(t, node, .callee)
			property := rh_child(t, callee, .property)
			if !o.allow_bind && rea_typ(t, callee) == .member_expression
				&& rea_typ(t, property) == .identifier && rh_name(t, property) == 'bind' {
				return 'bindCall'
			}
		}
		.conditional_expression {
			for key in [estree.Key.test, .consequent, .alternate] {
				found := o.rjnb_violation(t, rh_child(t, node, key))
				if found != '' {
					return found
				}
			}
		}
		.arrow_function_expression {
			return if o.allow_arrows { '' } else { 'arrowFunc' }
		}
		.function_expression, .function_declaration {
			return if o.allow_functions { '' } else { 'func' }
		}
		else {}
	}

	return ''
}

// rjnb_block is the closest block around a node, -1 for none.
fn rjnb_block(t &estree.EsTree, node int) int {
	mut at := t.nodes[node].parent
	for at >= 0 && rea_typ(t, at) != .block_statement {
		at = t.nodes[at].parent
	}
	return at
}

fn (mut c Checker) lint_react_jsx_no_bind(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rjnb_options(c.rule_options(react_jsx_no_bind))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	// The names of the functions of each block: `block violation name`.
	mut function_names := map[string]bool{}
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		match rea_typ(t, node) {
			.function_declaration {
				block := rjnb_block(t, node)
				violation := options.rjnb_violation(t, node)
				if block >= 0 && violation != '' {
					function_names['${block} ${violation} ${rh_name(t, rh_child(t, node, .id))}'] = true
				}
			}
			.variable_declarator {
				block := rjnb_block(t, node)
				violation := options.rjnb_violation(t, rh_child(t, node, .init))
				if block >= 0 && violation != ''
					&& t.string_of(t.nodes[node].parent, .kind) or { '' } == 'const' {
					function_names['${block} ${violation} ${rh_name(t, rh_child(t, node, .id))}'] = true
				}
			}
			.jsx_attribute {
				stats.checked++
				value := rh_child(t, rh_child(t, node, .value), .expression)
				if value < 0 || (options.ignore_refs && jau_prop_name(t, node) == 'ref')
					|| (options.ignore_dom && rea_is_dom_component(t, t.nodes[node].parent)) {
					continue
				}
				mut violation := options.rjnb_violation(t, value)
				if rea_typ(t, value) == .identifier {
					mut block := rjnb_block(t, node)
					for block >= 0 && violation == '' {
						for kind in ['arrowFunc', 'bindCall', 'func'] {
							if function_names['${block} ${kind} ${rh_name(t, value)}'] {
								violation = kind
								break
							}
						}
						block = rjnb_block(t, block)
					}
				}
				if violation != '' {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: violation
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
