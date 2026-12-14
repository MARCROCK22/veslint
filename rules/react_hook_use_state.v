module rules

import estree
import json2
import time

// Port of the `react/hook-use-state` rule of eslint-plugin-react 7.37.5: the call of `useState` is
// destructured into a value and its setter, named after it.

const rhus_messages = {
	'useStateErrorMessage':            'useState call is not destructured into value + setter pair'
	'useStateErrorMessageOrAddOption': 'useState call is not destructured into value + setter pair (you can allow destructuring by enabling "allowDestructuredState" option)'
	'suggestPair':                     'Destructure useState call into value + setter pair'
	'suggestMemo':                     'Replace useState call with useMemo'
}

fn rhus_check_options(options []json2.Any) ! {
	rhus_allow_destructured(options)!
}

fn rhus_allow_destructured(options []json2.Any) !bool {
	o := option_object(react_hook_use_state, options, ['allowDestructuredState'])!
	return o.bool_value('allowDestructuredState')
}

// rhus_setters are the names of the setter of a value: `setUrl` and `setURL` of `url`.
fn rhus_setters(name string) []string {
	mut end := 0
	for end < name.len && name[end] >= `a` && name[end] <= `z` {
		end++
	}
	if end == 0 {
		return []
	}
	return ['set' + name[..1].to_upper() + name[1..], 'set' + name[..end].to_upper() + name[end..]]
}

fn (mut c Checker) lint_react_hook_use_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow_destructured := rhus_allow_destructured(c.rule_options(react_hook_use_state))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		if step.leave || rea_typ(t, node) != .call_expression {
			continue
		}
		parent := t.nodes[node].parent
		if rh_is(t, parent, .return_statement) || !d.is_react_hook_call(node, ['useState']) {
			continue
		}
		stats.checked++
		id := rh_child(t, parent, .id)
		if !rh_is(t, parent, .variable_declarator) || !rh_is(t, id, .array_pattern) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'useStateErrorMessage'
			}
			continue
		}
		elements := t.list(id, .elements) or { []int{} }
		value := if elements.len > 0 { elements[0] } else { -1 }
		setter := if elements.len > 1 { elements[1] } else { -1 }
		only_value := rhus_is_pattern(t, value) && !rhus_is_pattern(t, setter)
		if allow_destructured && only_value {
			continue
		}
		name := rh_name(t, value)
		setters := rhus_setters(name)
		if elements.len == 2 && setter >= 0 && rh_name(t, setter) in setters {
			continue
		}
		if only_value {
			findings << Finding{
				stmt:       c.es_tree_position(t, id)
				message_id: 'useStateErrorMessageOrAddOption'
			}
			continue
		}
		mut suggestions := []Suggestion{}
		arguments := t.list(node, .arguments) or { []int{} }
		if value >= 0 && elements.len == 1 && arguments.len == 1 {
			state := rhus_specifier(t, d.named_imports, 'useState')
			memo := rhus_specifier(t, d.named_imports, 'useMemo')
			react := if d.default_imports.len > 0 {
				rh_name(t, rh_child(t, d.default_imports[0], .local))
			} else {
				''
			}
			code := if memo >= 0 {
				rh_name(t, rh_child(t, memo, .local))
			} else if react != '' {
				'${react}.useMemo'
			} else {
				'useMemo'
			}
			mut fixes := []Fix{}
			if state >= 0 && (memo < 0 || react != '') {
				fixes << Fix{
					start: t.nodes[state].end
					end:   t.nodes[state].end
					text:  ', useMemo'
				}
			}
			fixes << Fix{
				start: t.nodes[id].start
				end:   t.nodes[id].end
				text:  if name == '' { 'undefined' } else { name }
			}
			fixes << Fix{
				start: t.nodes[node].start
				end:   t.nodes[node].end
				text:  '${code}(() => ${f.text(arguments[0])}, [])'
			}
			_, fix := c.merge_fixes(fixes)!
			suggestions << Suggestion{
				message_id: 'suggestMemo'
				fix:        fix
			}
		}
		if setters.len > 0 {
			suggestions << Suggestion{
				message_id: 'suggestPair'
				fix:        Fix{
					start: t.nodes[id].start
					end:   t.nodes[id].end
					text:  '[${name}, ${setters[0]}]'
				}
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, id)
			message_id:  'useStateErrorMessage'
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if d.failed { []Finding{} } else { findings }
}

fn rhus_is_pattern(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .array_pattern) || rh_is(t, node, .object_pattern)
}

// rhus_specifier is the specifier that imports a name of React, -1 for none.
fn rhus_specifier(t &estree.EsTree, imports []int, name string) int {
	for specifier in imports {
		if rh_name(t, rh_child(t, specifier, .imported)) == name {
			return specifier
		}
	}
	return -1
}
