module rules

import time

// Port of the `react/no-arrow-function-lifecycle` rule of eslint-plugin-react 7.37.5: the life cycle
// methods of a component are methods.

const rnaf_messages = {
	'lifecycle': '{{propertyName}} is a React lifecycle method, and should not be an arrow function or in a class field. Use an instance method instead.'
}

// rnaf_fix is the fix of a property: its value as the body of a method, or of a function.
fn (f &ReaFile) rnaf_fix(node int) Fix {
	t := f.t
	value := rh_child(t, node, .value)
	body := rh_child(t, value, .body)
	params := (t.list(value, .params) or { []int{} }).map(rh_name(t, it)).join(', ')
	head := match rea_typ(t, node) {
		.property { ': function(${params}) ' }
		.property_definition { '(${params}) ' }
		else { 'null' }
	}
	start := t.nodes[rh_child(t, node, .key)].end
	body_start := t.nodes[body].start
	body_end := t.nodes[body].end
	if rea_typ(t, body) == .block_statement {
		return Fix{
			start: start
			end:   body_start
			text:  head
		}
	}
	before := f.tokens.comments_before(body_start)
	after := f.tokens.comments_after(body_end)
	mut end := if after.len > 0 { after.last().end } else { body_end }
	if rea_typ(t, body) == .object_expression {
		// to account for a wrapped end paren
		end++
	}
	if t.src[t.nodes[value].end..t.nodes[node].end] == ';' {
		end++
	}
	comments_before := before.map(t.src[it.start..it.end]).join('')
	comments_after := after.map(t.src[it.start..it.end]).join('')
	return Fix{
		start: start
		end:   end
		text:  '${head}{ return ${comments_before}${f.text(body)}${comments_after}; }'
	}
}

fn (mut c Checker) lint_react_no_arrow_function_lifecycle(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for component in c.rea_components(root, abs_path, []) or { return [] } {
		stats.checked++
		for node in rea_component_properties(t, component.node) {
			name := rea_property_name(t, node)
			methods := if t.flag(node, .static_) or { false } {
				rea_static_methods
			} else {
				rea_instance_methods
			}
			if !rh_is(t, rh_child(t, node, .value), .arrow_function_expression) || name !in methods {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'lifecycle'
				data:       {
					'propertyName': name
				}
				has_fix:    true
				fix:        f.rnaf_fix(node)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
