module rules

import time

// Port of the `no-dupe-class-members` rule of ESLint 10.17.0 (it has no options); typescript-eslint's
// rule of the same name, whose NdcmState this one uses, is in no_dupe_class_members.v.

const cendcm_messages = {
	'unexpected': "Duplicate name '{{name}}'."
}

fn (mut c Checker) lint_core_no_dupe_class_members(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for body in 0 .. t.nodes.len {
		if t.typ(body) != .class_body {
			continue
		}
		mut states := map[string]NdcmState{}
		for member in t.list(body, .body) or { []int{} } {
			if t.typ(member) !in [.method_definition, .property_definition]
				|| ceu_is_type(t, ceu_child(t, member, .value), .ts_empty_body_function_expression) {
				continue
			}
			stats.checked++
			// getStaticPropertyName: null for a private name and for a key only known at run time.
			name := es_tree_static_property_name(t, member) or { continue }
			kind := if t.typ(member) == .method_definition {
				ceu_text(t, member, .kind)
			} else {
				'field'
			}
			if kind == 'constructor' {
				continue
			}
			key := '${ceu_flag(t, member, .static_)} ${name}'
			mut state := states[key] or { NdcmState{} }
			mut is_duplicate := false
			match kind {
				'get' {
					is_duplicate = state.init || state.get
					state.get = true
				}
				'set' {
					is_duplicate = state.init || state.set
					state.set = true
				}
				else {
					is_duplicate = state.init || state.get || state.set
					state.init = true
				}
			}
			states[key] = state
			if is_duplicate {
				findings << Finding{
					stmt:       c.es_tree_position(t, ceu_child(t, member, .key))
					message_id: 'unexpected'
					data:       {
						'name': name
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
